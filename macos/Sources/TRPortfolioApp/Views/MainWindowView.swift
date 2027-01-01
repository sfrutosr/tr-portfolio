import SwiftUI
import TRPortfolioCore
import UniformTypeIdentifiers

struct MainWindowView: View {
    @Environment(PortfolioCoordinator.self) private var coordinator
    @Environment(LocalizationManager.self) private var l10n

    @ViewState private var showingCreateProfile = false
    @ViewState private var profilePendingDeletion: Perfil?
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
                Section(l10n.t(.sidebarSectionPortfolio)) {
                    sidebarRow(.resumen)
                    sidebarRow(.posiciones)
                    sidebarRow(.dividendos)
                }
                Section(l10n.t(.sidebarSectionPlanning)) {
                    sidebarRow(.rebalanceo)
                    sidebarRow(.simulador)
                    sidebarRow(.fiscalidad)
                }
            }
            .listStyle(.sidebar)
            .navigationSplitViewColumnWidth(min: 195, ideal: 220, max: 255)
        } detail: {
            ZStack {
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
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .trDetailGlassBackdrop()
            .safeAreaInset(edge: .top, spacing: 0) {
                if coordinator.isShowingDemoBanner {
                    demoModeBanner
                }
            }
            .safeAreaInset(edge: .bottom) {
                if coordinator.statusMessage != nil || coordinator.errorMessage != nil {
                    statusFooterBar
                }
            }
            .onDrop(of: [.fileURL], isTargeted: $isDropTargeted) { providers in
                guard !coordinator.isDemoMode else { return false }
                return handleFileDrop(providers: providers)
            }
        }
        .overlay {
            if coordinator.showCommandPalette {
                CommandPaletteView {
                    coordinator.showCommandPalette = false
                }
                .transition(.opacity)
                .zIndex(50)
            }
        }
        .animation(.easeOut(duration: 0.14), value: coordinator.showCommandPalette)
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
                      ? l10n.t(.toolbarPrivacyDisableHelp)
                      : l10n.t(.toolbarPrivacyEnableHelp))

                Button {
                    coordinator.showImportCSVSheet = true
                } label: {
                    Label(l10n.t(.toolbarImportCSV), systemImage: "square.and.arrow.down")
                        .labelStyle(.titleAndIcon)
                }
                .disabled(activeProfile == nil || coordinator.isWorking || coordinator.isDemoMode)
                .help(l10n.t(.toolbarImportCSVHelp))

                Button {
                    Task {
                        await coordinator.actualizarPrecios(perfil: activeProfile, forzarReResolucion: false)
                    }
                } label: {
                    if coordinator.isWorking {
                        HStack(spacing: 6) {
                            ProgressView()
                                .controlSize(.small)
                            Text(coordinator.isAutoRefreshing ? l10n.t(.toolbarSyncing) : l10n.t(.toolbarRefreshing))
                        }
                    } else {
                        Label(l10n.t(.toolbarRefreshPrices), systemImage: "arrow.clockwise")
                            .labelStyle(.titleAndIcon)
                    }
                }
                .disabled(coordinator.isWorking)
                .help(l10n.t(.toolbarRefreshHelp))

                Menu {
                    Button {
                        coordinator.showCommandPalette = true
                    } label: {
                        Label(l10n.t(.menuCommandPalette), systemImage: "command")
                    }

                    if coordinator.isShowingDemoBanner {
                        Button {
                            coordinator.solicitarSalirModoDemo()
                        } label: {
                            Label(l10n.t(.menuExitDemo), systemImage: "rectangle.portrait.and.arrow.right")
                        }
                    } else {
                        Button {
                            coordinator.solicitarModoDemo()
                        } label: {
                            Label(l10n.t(.menuLoadDemo), systemImage: "sparkles.rectangle.stack")
                        }
                    }

                    Divider()

                    Button {
                        Task {
                            await coordinator.actualizarPrecios(perfil: activeProfile, forzarReResolucion: true)
                        }
                    } label: {
                        Label(l10n.t(.toolbarReResolveTickers), systemImage: "arrow.triangle.2.circlepath.circle")
                    }
                    .disabled(coordinator.isWorking || coordinator.mapeos.isEmpty)

                    Divider()

                    Button {
                        prepareAndTriggerBackupExport()
                    } label: {
                        Label(l10n.t(.menuExportBackup), systemImage: "square.and.arrow.up")
                    }

                    Button {
                        coordinator.showRestoreBackupSheet = true
                    } label: {
                        Label(l10n.t(.menuRestoreBackup), systemImage: "arrow.counterclockwise")
                    }

                    Divider()

                    SettingsLink {
                        Label(l10n.t(.toolbarSettingsItem), systemImage: "gearshape")
                    }

                    Button {
                        Task {
                            await coordinator.buscarActualizaciones(mostrarHoja: true)
                        }
                    } label: {
                        Label(l10n.t(.menuCheckUpdates), systemImage: "arrow.down.circle")
                    }
                    .disabled(coordinator.isCheckingUpdates)
                } label: {
                    Label(l10n.t(.toolbarMore), systemImage: "ellipsis.circle")
                }
                .help(l10n.t(.toolbarMoreHelp))
            }
        }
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
        .fileExporter(
            isPresented: $bindableCoordinator.showExportBackupSheet,
            document: backupExportDoc,
            contentType: .json,
            defaultFilename: defaultBackupFilename
        ) { result in
            switch result {
            case .success(let url):
                coordinator.errorMessage = nil
                coordinator.statusMessage = l10n.t(.statusBackupExportedFmt, url.lastPathComponent)
            case .failure(let error):
                coordinator.errorMessage = error.localizedDescription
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
        .sheet(item: $bindableCoordinator.quickOpenDetailPosition) { pos in
            if let perfil = activeProfile {
                AssetDetailSheet(perfil: perfil, position: pos)
            }
        }
        .alert(
            l10n.t(.demoConfirmTitle),
            isPresented: $bindableCoordinator.showDemoConfirmationAlert
        ) {
            Button(l10n.t(.commonCancel), role: .cancel) {}
            Button(l10n.t(.demoConfirmProceed)) {
                coordinator.activarModoDemo()
            }
        } message: {
            Text(l10n.t(.demoConfirmMessage))
        }
        .alert(
            l10n.t(.demoExitConfirmTitle),
            isPresented: $bindableCoordinator.showExitDemoDialog
        ) {
            Button(l10n.t(.demoExitAndDeleteButton), role: .destructive) {
                coordinator.salirModoDemo(eliminarPerfilDemo: true)
            }
            Button(l10n.t(.demoExitKeepButton)) {
                coordinator.salirModoDemo(eliminarPerfilDemo: false)
            }
            Button(l10n.t(.commonCancel), role: .cancel) {}
        } message: {
            Text(l10n.t(.demoExitConfirmMessage))
        }
        .alert(
            profilePendingDeletion.map { l10n.t(.profileDeleteConfirmTitleFmt, $0.nombre) } ?? "",
            isPresented: Binding(
                get: { profilePendingDeletion != nil },
                set: { if !$0 { profilePendingDeletion = nil } }
            ),
            presenting: profilePendingDeletion
        ) { perfil in
            Button(l10n.t(.commonCancel), role: .cancel) {
                profilePendingDeletion = nil
            }
            Button(l10n.t(.profileDeleteButton), role: .destructive) {
                coordinator.eliminarPerfil(id: perfil.id)
                profilePendingDeletion = nil
            }
        } message: { perfil in
            Text(l10n.t(.profileDeleteConfirmMessageFmt, coordinator.numeroTransacciones(perfilID: perfil.id)))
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
            coordinator.errorMessage = error.localizedDescription
        }
    }

    // MARK: - Subvistas

    private func sidebarRow(_ section: SidebarSection) -> some View {
        Label {
            Text(section.title(lang: l10n.resolved))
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
                series: coordinator.calcularSerieTemporal(perfil: perfil, lang: l10n.resolved),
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
            if coordinator.isDemoMode {
                Button {
                    coordinator.solicitarSalirModoDemo()
                } label: {
                    Label(l10n.t(.menuExitDemo), systemImage: "rectangle.portrait.and.arrow.right")
                }
            } else {
                Button {
                    showingCreateProfile = true
                } label: {
                    Label(l10n.t(.toolbarNewProfile), systemImage: "plus")
                }

                if let active = activeProfile {
                    Divider()
                    Button(role: .destructive) {
                        profilePendingDeletion = active
                    } label: {
                        Label(l10n.t(.toolbarDeleteProfileFmt, active.nombre), systemImage: "trash")
                    }
                    .disabled(!coordinator.canDeleteProfiles)
                }
            }
        } label: {
            Label(activeProfile?.nombre ?? l10n.t(.toolbarCreateProfile), systemImage: "person.crop.circle")
        }
    }

    private var emptyProfilesView: some View {
        VStack(spacing: 16) {
            Image(systemName: "person.badge.plus")
                .font(.system(size: 44, weight: .light))
                .foregroundStyle(.secondary)
            Text(l10n.t(.welcomeTitle))
                .font(.title2.bold())
            Text(l10n.t(.welcomeSubtitle))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 440)
            HStack(spacing: 10) {
                Button(l10n.t(.welcomeCreateFirstProfile)) {
                    showingCreateProfile = true
                }
                .buttonStyle(.borderedProminent)

                Button(l10n.t(.welcomeRestoreBackup)) {
                    coordinator.showRestoreBackupSheet = true
                }
                .buttonStyle(.bordered)

                Button {
                    coordinator.activarModoDemo()
                } label: {
                    Label(l10n.t(.demoLoadButton), systemImage: "sparkles.rectangle.stack")
                }
                .buttonStyle(.bordered)
            }
        }
        .padding(32)
    }

    private var demoModeBanner: some View {
        HStack(spacing: 12) {
            HStack(spacing: 8) {
                Image(systemName: "sparkles.rectangle.stack")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(TRTheme.emerald)

                VStack(alignment: .leading, spacing: 1) {
                    Text(l10n.t(.demoBannerTitleFmt, activeProfile.map { coordinator.numeroTransacciones(perfilID: $0.id) } ?? coordinator.database.transacciones.count))
                        .font(.caption.weight(.semibold))
                    Text(l10n.t(.demoBannerSubtitle))
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }

            Spacer()

            Button {
                coordinator.solicitarSalirModoDemo()
            } label: {
                Text(l10n.t(.demoExitButton))
                    .font(.caption.weight(.semibold))
                    .padding(.horizontal, 11)
                    .padding(.vertical, 5)
                    .background(TRTheme.emerald, in: Capsule())
                    .foregroundStyle(Color.white)
            }
            .buttonStyle(.plain)
            .onHover { hovering in
                if hovering { NSCursor.pointingHand.push() } else { NSCursor.pop() }
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 8)
        .background(.thinMaterial)
        .overlay(alignment: .bottom) {
            Divider().opacity(TRTheme.subtleDividerOpacity)
        }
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
                Button(l10n.t(.commonClose)) {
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
                Text(l10n.t(.dropCSVTitle))
                    .font(.headline)
                if let perfil = activeProfile {
                    Text(l10n.t(.dropCSVSubtitleFmt, perfil.nombre))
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
