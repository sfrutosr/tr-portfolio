import AppKit
import Foundation
import Observation
import TRPortfolioCore

/// Estado en vivo del auto-actualizador nativo en un clic (`UpdaterService`).
enum UpdateInstallState: Equatable {
    case idle
    case downloading(progress: Double, receivedBytes: Int64, expectedBytes: Int64)
    case extracting
    case installing
    case manualInstallRequired(zipURL: URL)
    case failed(String)

    var isBusy: Bool {
        switch self {
        case .downloading, .extracting, .installing:
            return true
        case .idle, .manualInstallRequired, .failed:
            return false
        }
    }
}

/// Auto-actualizador nativo en un clic sin dependencias externas (sin Sparkle):
/// descarga el `.zip` oficial de GitHub Releases con progreso, descomprime con `/usr/bin/ditto -xk`,
/// comprueba permisos de escritura del `.app` actual y ejecuta un script desacoplado que sustituye
/// el bundle al cerrarse el PID actual, limpia cuarentena (`xattr -cr`) y relanza la aplicación.
@Observable
@MainActor
final class UpdaterService {
    var state: UpdateInstallState = .idle
    private var activeTask: Task<Void, Never>?

    func reset() {
        activeTask?.cancel()
        activeTask = nil
        state = .idle
    }

    func installUpdate(release: GitHubReleaseInfo, lang: ResolvedLanguage) {
        guard !state.isBusy else { return }

        guard let asset = release.zipAsset else {
            NSWorkspace.shared.open(release.htmlURL)
            return
        }

        activeTask?.cancel()
        activeTask = Task { [weak self] in
            guard let self else { return }
            await self.performUpdate(asset: asset, release: release, lang: lang)
        }
    }

    private static let expectedBundleIdentifier = "es.sergiofrutos.tr-portfolio"

    private func performUpdate(asset: GitHubReleaseAsset, release: GitHubReleaseInfo, lang: ResolvedLanguage) async {
        guard GitHubUpdateChecker.isTrustedDownloadURL(asset.browserDownloadURL),
              let safeFileName = GitHubUpdateChecker.sanitizeAssetFileName(asset.name) else {
            state = .failed(L10n.tr(.updaterUntrustedURL, lang: lang))
            return
        }

        let fm = FileManager.default
        let workDir = fm.temporaryDirectory
            .appendingPathComponent("TRPortfolio-Update-\(UUID().uuidString)", isDirectory: true)
        let zipURL = workDir.appendingPathComponent(safeFileName)
        let extractDir = workDir.appendingPathComponent("extracted", isDirectory: true)
        var keepWorkDir = false
        defer {
            if !keepWorkDir {
                try? fm.removeItem(at: workDir)
            }
        }

        do {
            try fm.createDirectory(at: extractDir, withIntermediateDirectories: true)

            // 1. Descargar el `.zip` mostrando progreso real
            state = .downloading(progress: 0, receivedBytes: 0, expectedBytes: asset.size)
            try await downloadFile(from: asset.browserDownloadURL, to: zipURL, expectedFallbackSize: asset.size)

            try Task.checkCancellation()

            // 2. Descomprimir con `/usr/bin/ditto -xk`
            state = .extracting
            let dittoExit = try await runDittoExtract(zipURL: zipURL, destinationDir: extractDir)
            guard dittoExit == 0 else {
                state = .failed(L10n.tr(.updaterExtractFailed, lang: lang))
                return
            }

            guard let newAppURL = findAppBundle(in: extractDir) else {
                state = .failed(L10n.tr(.updaterAppNotFound, lang: lang))
                return
            }

            // 3. Comprobar si la ruta actual del `.app` es escribible
            let currentBundleURL = Bundle.main.bundleURL
            let parentDirURL = currentBundleURL.deletingLastPathComponent()
            let decision = UpdaterPathPolicy.evaluateInstallTarget(
                bundleURL: currentBundleURL,
                isBundleWritable: fm.isWritableFile(atPath: currentBundleURL.path),
                isParentWritable: fm.isWritableFile(atPath: parentDirURL.path)
            )

            switch decision {
            case .manualInstallRequired:
                // Abrir el `.zip` descargado en Finder para instalación manual segura
                if let copiedToDownloads = copyZipToDownloadsIfPossible(zipURL: zipURL, fileName: safeFileName) {
                    NSWorkspace.shared.activateFileViewerSelecting([copiedToDownloads])
                    state = .manualInstallRequired(zipURL: copiedToDownloads)
                } else {
                    keepWorkDir = true
                    NSWorkspace.shared.activateFileViewerSelecting([zipURL])
                    state = .manualInstallRequired(zipURL: zipURL)
                }
                return

            case .replaceInPlace(let targetAppURL):
                // 4. Lanzar script desacoplado que espera al PID actual, reemplaza el .app, limpia xattr y relanza
                state = .installing
                try launchDetachedReplaceScript(
                    workDir: workDir,
                    newAppURL: newAppURL,
                    targetAppURL: targetAppURL,
                    currentPID: ProcessInfo.processInfo.processIdentifier
                )
                keepWorkDir = true // el propio apply_update.sh borra workDir tras sustituir y relanzar
                try? await Task.sleep(nanoseconds: 150_000_000)
                terminateCurrentAppReliably()
            }
        } catch is CancellationError {
            state = .idle
        } catch {
            state = .failed(L10n.format(.updaterDownloadFailedFmt, arguments: [error.localizedDescription], lang: lang))
        }
    }

    private func downloadFile(from url: URL, to destinationURL: URL, expectedFallbackSize: Int64) async throws {
        var req = URLRequest(url: url)
        req.httpMethod = "GET"
        req.timeoutInterval = 120
        req.setValue("TRPortfolio-macOS-Updater", forHTTPHeaderField: "User-Agent")

        let (asyncBytes, response) = try await URLSession.shared.bytes(for: req)
        guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
            let code = (response as? HTTPURLResponse)?.statusCode ?? -1
            throw NSError(domain: "TRUpdater", code: code, userInfo: [NSLocalizedDescriptionKey: "HTTP \(code)"])
        }

        let expected = response.expectedContentLength > 0 ? response.expectedContentLength : expectedFallbackSize
        FileManager.default.createFile(atPath: destinationURL.path, contents: nil)
        let handle = try FileHandle(forWritingTo: destinationURL)
        defer { try? handle.close() }

        var buffer = Data()
        buffer.reserveCapacity(65_536)
        var received: Int64 = 0
        var lastUIUpdateBytes: Int64 = 0

        for try await byte in asyncBytes {
            try Task.checkCancellation()
            buffer.append(byte)
            received += 1

            if buffer.count >= 65_536 {
                try handle.write(contentsOf: buffer)
                buffer.removeAll(keepingCapacity: true)
            }

            if received - lastUIUpdateBytes >= 65_536 {
                lastUIUpdateBytes = received
                let pct = expected > 0 ? min(1.0, max(0.0, Double(received) / Double(expected))) : 0.0
                state = .downloading(progress: pct, receivedBytes: received, expectedBytes: expected)
            }
        }

        if !buffer.isEmpty {
            try handle.write(contentsOf: buffer)
        }
        state = .downloading(progress: 1.0, receivedBytes: received, expectedBytes: max(expected, received))
    }

    private func runDittoExtract(zipURL: URL, destinationDir: URL) async throws -> Int32 {
        try await Task.detached(priority: .userInitiated) {
            let proc = Process()
            proc.executableURL = URL(fileURLWithPath: "/usr/bin/ditto")
            proc.arguments = ["-xk", zipURL.path, destinationDir.path]
            proc.standardOutput = FileHandle.nullDevice
            proc.standardError = FileHandle.nullDevice
            try proc.run()
            proc.waitUntilExit()
            return proc.terminationStatus
        }.value
    }

    private func findAppBundle(in directory: URL) -> URL? {
        guard let items = try? FileManager.default.contentsOfDirectory(
            at: directory,
            includingPropertiesForKeys: nil,
            options: [.skipsHiddenFiles]
        ) else {
            return nil
        }
        let candidates = items.filter { $0.pathExtension.lowercased() == "app" }
        let ordered = candidates.sorted { lhs, _ in lhs.lastPathComponent == "TR Portfolio.app" }
        return ordered.first { url in
            Bundle(url: url)?.bundleIdentifier == Self.expectedBundleIdentifier
        }
    }

    private func copyZipToDownloadsIfPossible(zipURL: URL, fileName: String) -> URL? {
        guard let downloadsDir = FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask).first else {
            return nil
        }
        let target = downloadsDir.appendingPathComponent(fileName)
        do {
            if FileManager.default.fileExists(atPath: target.path) {
                try FileManager.default.removeItem(at: target)
            }
            try FileManager.default.copyItem(at: zipURL, to: target)
            return target
        } catch {
            return nil
        }
    }

    private func launchDetachedReplaceScript(
        workDir: URL,
        newAppURL: URL,
        targetAppURL: URL,
        currentPID: Int32
    ) throws {
        let scriptURL = workDir.appendingPathComponent("apply_update.sh")
        let backupAppURL = workDir.appendingPathComponent("previous-backup.app")

        func shellQuote(_ raw: String) -> String {
            "'\(raw.replacingOccurrences(of: "'", with: "'\\''"))'"
        }

        let script = """
        #!/bin/sh
        OLD_PID=\(currentPID)
        TARGET_APP=\(shellQuote(targetAppURL.path))
        NEW_APP=\(shellQuote(newAppURL.path))
        BACKUP_APP=\(shellQuote(backupAppURL.path))
        WORK_DIR=\(shellQuote(workDir.path))

        # Esperar a que el proceso actual finalice (hasta 5 s) y cerrar limpiamente si quedara bloqueado
        WAITED=0
        while kill -0 "$OLD_PID" 2>/dev/null; do
          sleep 0.15
          WAITED=$((WAITED + 1))
          if [ "$WAITED" -eq 33 ]; then
            kill -TERM "$OLD_PID" 2>/dev/null || true
          elif [ "$WAITED" -ge 50 ]; then
            kill -KILL "$OLD_PID" 2>/dev/null || true
            sleep 0.2
            break
          fi
        done

        # Sustitución atómica con respaldo de seguridad si falla
        rm -rf "$BACKUP_APP"
        if mv "$TARGET_APP" "$BACKUP_APP"; then
          if mv "$NEW_APP" "$TARGET_APP"; then
            /usr/bin/xattr -cr "$TARGET_APP" 2>/dev/null || true
            /usr/bin/touch "$TARGET_APP" 2>/dev/null || true
            /usr/bin/open "$TARGET_APP"
            rm -rf "$WORK_DIR"
            exit 0
          else
            mv "$BACKUP_APP" "$TARGET_APP" 2>/dev/null || true
          fi
        fi

        # Respaldo: revelar el bundle descargado si algo impidió el reemplazo
        /usr/bin/open -R "$NEW_APP" 2>/dev/null || true
        exit 1
        """

        try script.write(to: scriptURL, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: scriptURL.path)

        // Desacoplar completamente del proceso padre para que sobreviva al cierre inmediato
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: "/usr/bin/nohup")
        proc.arguments = ["/bin/sh", scriptURL.path]
        proc.standardInput = FileHandle.nullDevice
        proc.standardOutput = FileHandle.nullDevice
        proc.standardError = FileHandle.nullDevice
        try proc.run()
    }

    /// Cierra cualquier hoja modal abierta (que en AppKit bloquea `NSApp.terminate`) y fuerza salida limpia.
    private func terminateCurrentAppReliably() {
        for window in NSApp.windows {
            for sheet in window.sheets {
                window.endSheet(sheet)
            }
            window.orderOut(nil)
        }
        NSApp.terminate(nil)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
            exit(0)
        }
    }
}
