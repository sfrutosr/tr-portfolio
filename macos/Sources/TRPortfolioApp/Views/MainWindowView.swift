import SwiftUI
import TRPortfolioCore
import UniformTypeIdentifiers

struct MainWindowView: View {
    @Environment(PortfolioCoordinator.self) private var coordinator

    @ViewState private var showingCreateProfile = false
    @ViewState private var isDropTargeted = false
    @ViewState private var backupExportDoc: PortfolioBackupDocument?

    private var activeProfile: Perfil? {
        coordinator.activeProfile
    }

    private var defaultBackupFilename: String {
        let df = DateFormatter()
        df.dateFormat = "yyyy-MM-dd"
        return "tr-portfolio-backup-\(df.string(from: Date())).json"
    }

    var body: some View {
        @Bindable var bindableCoordinator = coordinator

        NavigationSplitView {
            List(selection: $bindableCoordinator.selectedSection) {
                Section("Cartera") {
                    sidebarRow(.resumen)
                    sidebarRow(.posiciones)
                    sidebarRow(.dividendos)
                }
                Section("Planificación e IRPF") {
                    sidebarRow(.rebalanceo)
                    sidebarRow(.simulador)
                    sidebarRow(.fiscalidad)
                }
            }
            .listStyle(.sidebar)
            .navigationSplitViewColumnWidth(min: 195, ideal: 220, max: 255)
        } detail: {
            ZStack {
                Rectangle()
                    .fill(.ultraThinMaterial)
                    .opacity(0.35)
                    .ignoresSafeArea()

                if let perfil = activeProfile {
                    let resumen = coordinator.calcularResumen(perfil: perfil)
                    detailContent(for: coordinator.selectedSection ?? .resumen, perfil: perfil, resumen: resumen)
                } else {
                    emptyProfilesView
                }

                if isDropTargeted {
                    dropOverlay
                }
            }
            .safeAreaInset(edge: .bottom) {
                if coordinator.statusMessage != nil || coordinator.errorMessage != nil {
                    statusFooterBar
                }
            }
            .onDrop(of: [.fileURL], isTargeted: $isDropTargeted) { providers in
                handleFileDrop(providers: providers)
            }
        }
        .toolbar {
            ToolbarItemGroup(placement: .navigation) {
                profileSelectorMenu
            }

            ToolbarItemGroup(placement: .primaryAction) {
                Button {
                    coordinator.privacyMode.toggle()
                } label: {
                    Image(systemName: coordinator.privacyMode ? "eye.slash" : "eye")
                        .foregroundStyle(coordinator.privacyMode ? Color.accentColor : Color.primary)
                }
                .help(coordinator.privacyMode
                      ? "Desactivar Modo Privacidad (⌘P)"
                      : "Activar Modo Privacidad para ocultar importes en € (⌘P)")

                Button {
                    coordinator.showImportCSVSheet = true
                } label: {
                    Label("Importar CSV", systemImage: "square.and.arrow.down")
                        .labelStyle(.titleAndIcon)
                }
                .disabled(activeProfile == nil || coordinator.isWorking)
                .help("Importar uno o varios archivos CSV exportados de Trade Republic (⌘I)")

                Button {
                    Task {
                        await coordinator.actualizarPrecios(perfil: activeProfile, forzarReResolucion: false)
                    }
                } label: {
                    if coordinator.isWorking {
                        HStack(spacing: 6) {
                            ProgressView()
                                .controlSize(.small)
                            Text(coordinator.isAutoRefreshing ? "Sincronizando…" : "Actualizando…")
                        }
                    } else {
                        Label("Actualizar precios", systemImage: "arrow.clockwise")
                            .labelStyle(.titleAndIcon)
                    }
                }
                .disabled(coordinator.isWorking)
                .help("Actualizar cotizaciones en EUR, históricos y splits desde Yahoo Finance (⌘R)")

                Menu {
                    Button {
                        Task {
                            await coordinator.actualizarPrecios(perfil: activeProfile, forzarReResolucion: true)
                        }
                    } label: {
                        Label("Re-resolver tickers y divisas", systemImage: "arrow.triangle.2.circlepath.circle")
                    }
                    .disabled(coordinator.isWorking || coordinator.mapeos.isEmpty)

                    Divider()

                    Button {
                        prepareAndTriggerBackupExport()
                    } label: {
                        Label("Exportar backup (.json)…", systemImage: "square.and.arrow.up")
                    }

                    Button {
                        coordinator.showRestoreBackupSheet = true
                    } label: {
                        Label("Restaurar backup (.json)…", systemImage: "arrow.counterclockwise")
                    }

                    Divider()

                    SettingsLink {
                        Label("Ajustes (iCloud, alertas y barra de menú)…", systemImage: "gearshape")
                    }

                    Button {
                        Task {
                            await coordinator.buscarActualizaciones(mostrarHoja: true)
                        }
                    } label: {
                        Label("Buscar actualizaciones…", systemImage: "arrow.down.circle")
                    }
                    .disabled(coordinator.isCheckingUpdates)
                } label: {
                    Label("Más", systemImage: "ellipsis.circle")
                }
                .help("Re-resolver tickers y copias de seguridad JSON")
            }
        }
        // Importación de CSVs
        .fileImporter(
            isPresented: $bindableCoordinator.showImportCSVSheet,
            allowedContentTypes: [.commaSeparatedText],
            allowsMultipleSelection: true
        ) { result in
            guard let perfil = activeProfile else { return }
            switch result {
            case .success(let urls):
                coordinator.prepararPrevisualizacionCSVs(urls: urls, perfil: perfil)
            case .failure(let error):
                coordinator.errorMessage = error.localizedDescription
            }
        }
        // Restauración de backup JSON en vista auxiliar para evitar colisión de doble .fileImporter en SwiftUI
        .background(
            Color.clear
                .fileImporter(
                    isPresented: $bindableCoordinator.showRestoreBackupSheet,
                    allowedContentTypes: [.json],
                    allowsMultipleSelection: false
                ) { result in
                    switch result {
                    case .success(let urls):
                        if let url = urls.first {
                            coordinator.restaurarBackup(desde: url)
                        }
                    case .failure(let error):
                        coordinator.errorMessage = error.localizedDescription
                    }
                }
        )
        // Exportación de backup JSON
        .fileExporter(
            isPresented: $bindableCoordinator.showExportBackupSheet,
            document: backupExportDoc,
            contentType: .json,
            defaultFilename: defaultBackupFilename
        ) { result in
            switch result {
            case .success(let url):
                coordinator.errorMessage = nil
                coordinator.statusMessage = "Backup exportado en \(url.lastPathComponent)"
            case .failure(let error):
                coordinator.errorMessage = "Error al exportar backup: \(error.localizedDescription)"
            }
        }
        .onChange(of: coordinator.showExportBackupSheet) { _, isPresented in
            if isPresented && backupExportDoc == nil {
                prepareAndTriggerBackupExport()
            }
        }
        .sheet(isPresented: $showingCreateProfile) {
            CreateProfileSheet { nombre in
                _ = coordinator.crearPerfil(nombre: nombre)
            }
        }
        .sheet(item: $bindableCoordinator.pendingCSVPreview) { preview in
            if let perfil = activeProfile {
                CSVImportPreviewSheet(
                    perfilNombre: perfil.nombre,
                    preview: preview,
                    onConfirm: {
                        Task {
                            await coordinator.confirmarImportacionCSV(perfil: perfil)
                        }
                    },
                    onCancel: {
                        coordinator.cancelarImportacionCSV()
                    }
                )
            }
        }
        .sheet(isPresented: $bindableCoordinator.showUpdateResultSheet) {
            UpdateCheckSheet(
                currentVersion: coordinator.currentAppVersion,
                outcome: coordinator.updateCheckOutcome,
                isChecking: coordinator.isCheckingUpdates,
                onRetry: {
                    Task {
                        await coordinator.buscarActualizaciones(mostrarHoja: true)
                    }
                }
            )
        }
        .task {
            await coordinator.triggerAutoRefreshIfNeeded()
        }
    }

    private func prepareAndTriggerBackupExport() {
        do {
            backupExportDoc = try coordinator.crearDocumentoBackup()
            coordinator.showExportBackupSheet = true
        } catch {
            coordinator.errorMessage = "No se pudo preparar el backup JSON: \(error.localizedDescription)"
        }
    }

    // MARK: - Subvistas

    private func sidebarRow(_ section: SidebarSection) -> some View {
        Label {
            Text(section.rawValue)
                .font(.body.weight(coordinator.selectedSection == section ? .semibold : .regular))
        } icon: {
            Image(systemName: section.systemImage)
                .symbolRenderingMode(.hierarchical)
        }
        .tag(section)
    }

    @ViewBuilder
    private func detailContent(for section: SidebarSection, perfil: Perfil, resumen: ResumenCartera) -> some View {
        switch section {
        case .resumen:
            OverviewView(
                perfil: perfil,
                resumen: resumen,
                series: coordinator.calcularSerieTemporal(perfil: perfil),
                onImportTap: { coordinator.showImportCSVSheet = true }
            )
        case .posiciones:
            PositionsView(perfil: perfil, resumen: resumen)
        case .fiscalidad:
            FiscalidadView(perfil: perfil)
        case .rebalanceo:
            RebalanceoView(perfil: perfil, resumen: resumen)
        case .simulador:
            SimuladorView(perfil: perfil, resumen: resumen)
        case .dividendos:
            DividendosView(perfil: perfil)
        }
    }

    private var profileSelectorMenu: some View {
        Menu {
            ForEach(coordinator.perfiles) { perfil in
                Button {
                    coordinator.selectedProfileID = perfil.id
                } label: {
                    if perfil.id == activeProfile?.id {
                        Label(perfil.nombre, systemImage: "checkmark")
                    } else {
                        Text(perfil.nombre)
                    }
                }
            }
            if !coordinator.perfiles.isEmpty {
                Divider()
            }
            Button {
                showingCreateProfile = true
            } label: {
                Label("Nuevo perfil...", systemImage: "plus")
            }
        } label: {
            Label(activeProfile?.nombre ?? "Crear perfil", systemImage: "person.crop.circle")
        }
    }

    private var emptyProfilesView: some View {
        VStack(spacing: 16) {
            Image(systemName: "person.badge.plus")
                .font(.system(size: 44, weight: .light))
                .foregroundStyle(.secondary)
            Text("Bienvenido a Portfolio TR")
                .font(.title2.bold())
            Text("Crea un perfil local para comenzar a importar tus CSV de Trade Republic de forma 100 % privada, o restaura un backup JSON existente.")
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 440)
            HStack(spacing: 10) {
                Button("Crear primer perfil") {
                    showingCreateProfile = true
                }
                .buttonStyle(.borderedProminent)

                Button("Restaurar backup (.json)") {
                    coordinator.showRestoreBackupSheet = true
                }
                .buttonStyle(.bordered)
            }
        }
        .padding(32)
    }

    private var statusFooterBar: some View {
        HStack(spacing: 10) {
            if coordinator.isWorking {
                ProgressView()
                    .controlSize(.small)
            }
            if let error = coordinator.errorMessage {
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundStyle(.red)
                Text(error)
                    .font(.caption)
                    .foregroundStyle(.red)
            } else if let msg = coordinator.statusMessage {
                Text(msg)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            if !coordinator.isWorking {
                Button("Cerrar") {
                    coordinator.statusMessage = nil
                    coordinator.errorMessage = nil
                }
                .buttonStyle(.plain)
                .font(.caption)
                .foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .background(.bar)
        .overlay(alignment: .top) { Divider() }
    }

    private var dropOverlay: some View {
        ZStack {
            Color.black.opacity(0.45)
            VStack(spacing: 10) {
                Image(systemName: "arrow.down.doc")
                    .font(.system(size: 36))
                Text("Suelta tus archivos CSV de Trade Republic")
                    .font(.headline)
                if let perfil = activeProfile {
                    Text("Se importarán en el perfil «\(perfil.nombre)»")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(28)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16))
        }
        .ignoresSafeArea()
    }

    private func handleFileDrop(providers: [NSItemProvider]) -> Bool {
        guard let perfil = activeProfile else { return false }
        let fileProviders = providers.filter { $0.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) }
        guard !fileProviders.isEmpty else { return false }

        Task {
            var urls: [URL] = []
            for provider in fileProviders {
                if let url = await loadDroppedURL(from: provider), url.pathExtension.lowercased() == "csv" {
                    urls.append(url)
                }
            }
            if !urls.isEmpty {
                await MainActor.run {
                    coordinator.prepararPrevisualizacionCSVs(urls: urls, perfil: perfil)
                }
            }
        }
        return true
    }

    private func loadDroppedURL(from provider: NSItemProvider) async -> URL? {
        await withCheckedContinuation { continuation in
            provider.loadItem(forTypeIdentifier: UTType.fileURL.identifier, options: nil) { item, _ in
                if let data = item as? Data, let url = URL(dataRepresentation: data, relativeTo: nil) {
                    continuation.resume(returning: url)
                } else if let url = item as? URL {
                    continuation.resume(returning: url)
                } else {
                    continuation.resume(returning: nil)
                }
            }
        }
    }
}
