import AppKit
import SwiftUI
import TRPortfolioCore
import UniformTypeIdentifiers

struct SettingsView: View {
    @Environment(PortfolioCoordinator.self) private var coordinator
    @Environment(LocalizationManager.self) private var l10n
    @Environment(\.colorScheme) private var colorScheme

    @ViewState private var showingFolderImporter = false
    @ViewState private var showingCreateProfile = false
    @ViewState private var profilePendingDeletion: Perfil?
    @ViewState private var localFeedback: String?
    @ViewState private var isErrorFeedback = false

    @ViewState private var selectedAlertSymbol: String = ""
    @ViewState private var alertCondition: CondicionAlertaPrecio = .porDebajo
    @ViewState private var alertPriceText: String = ""
    @ViewState private var alertFormError: String?
    @ViewState private var goalAmountText: String = ""
    @ViewState private var goalInitialized: Bool = false

    var body: some View {
        TabView {
            generalTab
                .tabItem {
                    Label(l10n.t(.settingsTabGeneral), systemImage: "gearshape")
                }

            alertsTab
                .tabItem {
                    Label(l10n.t(.settingsTabAlerts), systemImage: "bell")
                }

            storageTab
                .tabItem {
                    Label(l10n.t(.settingsTabSync), systemImage: "icloud")
                }
        }
        .frame(width: 600, height: 560)
        .trDetailGlassBackdrop()
        .onAppear {
            if !goalInitialized {
                goalInitialized = true
                goalAmountText = coordinator.portfolioGoalAmount > 0
                    ? String(format: "%.0f", coordinator.portfolioGoalAmount)
                    : ""
            }
        }
        .fileImporter(
            isPresented: $showingFolderImporter,
            allowedContentTypes: [.folder],
            allowsMultipleSelection: false
        ) { result in
            switch result {
            case .success(let urls):
                if let folderURL = urls.first {
                    coordinator.cambiarCarpetaAlmacenamiento(a: folderURL)
                    localFeedback = coordinator.errorMessage ?? coordinator.statusMessage
                    isErrorFeedback = coordinator.errorMessage != nil
                }
            case .failure(let error):
                localFeedback = l10n.t(.settingsFolderOpenErrorFmt, error.localizedDescription)
                isErrorFeedback = true
            }
        }
        .sheet(isPresented: $showingCreateProfile) {
            CreateProfileSheet { nombre in
                _ = coordinator.crearPerfil(nombre: nombre)
            }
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
    }

    // MARK: - Pestaña 1: General, Idioma y Actualizaciones

    private var generalTab: some View {
        @Bindable var bindableCoordinator = coordinator
        @Bindable var bindableL10n = l10n

        return ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                // Selector de idioma (Automático / Español / English) con cambio en caliente
                VStack(alignment: .leading, spacing: 10) {
                    Label(l10n.t(.settingsLanguageSection), systemImage: "globe")
                        .font(.headline)

                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text(l10n.t(.settingsLanguagePicker))
                                .font(.body.weight(.medium))
                            Spacer()
                            Picker("", selection: $bindableL10n.selection) {
                                Text(l10n.t(.langSystem)).tag(AppLanguage.system)
                                Text(l10n.t(.langSpanish)).tag(AppLanguage.es)
                                Text(l10n.t(.langEnglish)).tag(AppLanguage.en)
                            }
                            .labelsHidden()
                            .pickerStyle(.segmented)
                            .frame(width: 310)
                        }

                        Text(l10n.t(.settingsLanguageHint))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .padding(14)
                    .trCard(cornerRadius: 12, thin: true)
                }

                // Gestión de perfiles (seleccionar, crear y eliminar de forma segura)
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Label(l10n.t(.settingsProfilesSection), systemImage: "person.2")
                            .font(.headline)
                        Spacer()
                        if !coordinator.isDemoMode {
                            Button {
                                showingCreateProfile = true
                            } label: {
                                Label(l10n.t(.toolbarNewProfile), systemImage: "plus")
                                    .font(.caption.weight(.medium))
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                        }
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        if coordinator.isDemoMode {
                            HStack(spacing: 10) {
                                Image(systemName: "sparkles.rectangle.stack")
                                    .foregroundStyle(TRTheme.emerald)
                                Text(l10n.t(.settingsProfilesDemoNotice))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                Spacer()
                                Button(l10n.t(.demoExitButton)) {
                                    coordinator.solicitarSalirModoDemo()
                                }
                                .buttonStyle(.bordered)
                                .controlSize(.small)
                            }
                        } else {
                            ForEach(Array(coordinator.perfiles.enumerated()), id: \.element.id) { idx, perfil in
                                if idx > 0 {
                                    Divider().opacity(TRTheme.subtleDividerOpacity)
                                }
                                let isSelected = perfil.id == coordinator.activeProfile?.id
                                let txCount = coordinator.numeroTransacciones(perfilID: perfil.id)
                                let isDemoProfile = ProfileManager.isDemoProfile(perfil)

                                HStack(spacing: 10) {
                                    Image(systemName: isDemoProfile ? "sparkles.rectangle.stack" : "person.crop.circle")
                                        .font(.title3)
                                        .foregroundStyle(isSelected ? TRTheme.emerald : .secondary)

                                    VStack(alignment: .leading, spacing: 2) {
                                        HStack(spacing: 6) {
                                            Text(perfil.nombre)
                                                .font(.body.weight(isSelected ? .semibold : .regular))
                                            if isSelected {
                                                TRBadgePill(text: l10n.t(.settingsProfilesActiveBadge), color: TRTheme.emerald)
                                            }
                                            if isDemoProfile {
                                                TRBadgePill(text: "Demo", color: .orange)
                                            }
                                        }
                                        Text(l10n.t(.settingsProfilesTxCountFmt, txCount))
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                            .monospacedDigit()
                                    }

                                    Spacer()

                                    if !isSelected {
                                        Button {
                                            coordinator.selectedProfileID = perfil.id
                                        } label: {
                                            Text(l10n.t(.settingsProfilesSwitchButton))
                                                .font(.caption)
                                        }
                                        .buttonStyle(.bordered)
                                        .controlSize(.small)
                                    }

                                    Button(role: .destructive) {
                                        profilePendingDeletion = perfil
                                    } label: {
                                        Image(systemName: "trash")
                                            .foregroundStyle(coordinator.canDeleteProfiles ? Color.red : Color.secondary.opacity(0.45))
                                    }
                                    .buttonStyle(.borderless)
                                    .disabled(!coordinator.canDeleteProfiles)
                                    .help(coordinator.canDeleteProfiles
                                          ? l10n.t(.toolbarDeleteProfileFmt, perfil.nombre)
                                          : l10n.t(.profileCannotDeleteLastHint))
                                }
                                .padding(.vertical, 2)
                            }

                            if !coordinator.canDeleteProfiles && !coordinator.perfiles.isEmpty {
                                Text(l10n.t(.profileCannotDeleteLastHint))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .padding(.top, 2)
                            }
                        }
                    }
                    .padding(14)
                    .trCard(cornerRadius: 12, thin: true)
                }

                VStack(alignment: .leading, spacing: 10) {
                    Label(l10n.t(.settingsInterfaceSection), systemImage: "menubar.rectangle")
                        .font(.headline)

                    VStack(alignment: .leading, spacing: 10) {
                        Toggle(isOn: $bindableCoordinator.showMarketTicker) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(l10n.t(.settingsShowMarketTickerTitle))
                                    .font(.body.weight(.medium))
                                Text(l10n.t(.settingsShowMarketTickerSub))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .toggleStyle(.switch)

                        Divider().opacity(TRTheme.subtleDividerOpacity)

                        Toggle(isOn: $bindableCoordinator.showMenuBarExtra) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(l10n.t(.settingsShowMenuBarTitle))
                                    .font(.body.weight(.medium))
                                Text(l10n.t(.settingsShowMenuBarSub))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .toggleStyle(.switch)

                        Divider().opacity(TRTheme.subtleDividerOpacity)

                        Toggle(isOn: $bindableCoordinator.privacyMode) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(l10n.t(.settingsPrivacyTitle))
                                    .font(.body.weight(.medium))
                                Text(l10n.t(.settingsPrivacySub))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .toggleStyle(.switch)
                    }
                    .padding(14)
                    .trCard(cornerRadius: 12, thin: true)
                }

                VStack(alignment: .leading, spacing: 10) {
                    Label(l10n.t(.settingsGoalSection), systemImage: "target")
                        .font(.headline)

                    VStack(alignment: .leading, spacing: 10) {
                        HStack(spacing: 12) {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(l10n.t(.settingsGoalNameLabel))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                TextField(l10n.t(.settingsGoalNamePlaceholder), text: $bindableCoordinator.portfolioGoalName)
                                    .textFieldStyle(.roundedBorder)
                            }

                            VStack(alignment: .leading, spacing: 4) {
                                Text(l10n.t(.settingsGoalAmountLabel))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                HStack(spacing: 6) {
                                    if coordinator.privacyMode {
                                        Text(l10n.eur(coordinator.portfolioGoalAmount, privacy: true))
                                            .font(.body.weight(.medium))
                                            .foregroundStyle(.secondary)
                                            .monospacedDigit()
                                            .frame(width: 130, alignment: .leading)
                                            .padding(.horizontal, 8)
                                            .padding(.vertical, 4)
                                            .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 6))
                                    } else {
                                        TextField("10000", text: $goalAmountText)
                                            .textFieldStyle(.roundedBorder)
                                            .monospacedDigit()
                                            .frame(width: 130)
                                            .onChange(of: goalAmountText) { _, newValue in
                                                let trimmed = newValue.trimmingCharacters(in: .whitespacesAndNewlines)
                                                if trimmed.isEmpty {
                                                    coordinator.portfolioGoalAmount = 0
                                                } else {
                                                    let parsed = CSVImporter.parseNumber(trimmed)
                                                    if parsed.isFinite && parsed >= 0 {
                                                        coordinator.portfolioGoalAmount = parsed
                                                    }
                                                }
                                            }
                                        Text("€")
                                            .font(.body.weight(.medium))
                                            .foregroundStyle(.secondary)
                                    }
                                }
                            }
                        }

                        Text(l10n.t(.settingsGoalHint))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .padding(14)
                    .trCard(cornerRadius: 12, thin: true)
                }

                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Label(l10n.t(.settingsUpdatesSection), systemImage: "arrow.down.circle")
                            .font(.headline)
                        Spacer()
                        TRBadgePill(text: "v\(coordinator.currentAppVersion)", color: .secondary)
                    }

                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("GitHub Releases (sfrutosr/tr-portfolio)")
                                    .font(.body.weight(.medium))
                                Text(l10n.t(.settingsUpdatesSubtitle))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            Button {
                                Task {
                                    await coordinator.buscarActualizaciones(mostrarHoja: false)
                                }
                            } label: {
                                if coordinator.isCheckingUpdates {
                                    HStack(spacing: 6) {
                                        ProgressView().controlSize(.small)
                                        Text(l10n.t(.settingsCheckingUpdates))
                                    }
                                } else {
                                    Label(l10n.t(.settingsCheckUpdatesButton), systemImage: "arrow.clockwise")
                                }
                            }
                            .buttonStyle(.borderedProminent)
                            .disabled(coordinator.isCheckingUpdates)
                        }

                        if let outcome = coordinator.updateCheckOutcome {
                            Divider().opacity(TRTheme.subtleDividerOpacity)
                            switch outcome {
                            case .upToDate(let cur, let latest):
                                HStack(spacing: 6) {
                                    Image(systemName: "checkmark.circle.fill")
                                        .foregroundStyle(TRTheme.positive(colorScheme))
                                    Text(l10n.t(.settingsUpToDateFmt, cur, latest))
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                            case .updateAvailable(_, let release):
                                VStack(alignment: .leading, spacing: 8) {
                                    HStack(spacing: 8) {
                                        Image(systemName: "sparkles")
                                            .foregroundStyle(TRTheme.positive(colorScheme))
                                        Text(l10n.t(.settingsNewVersionFmt, release.tagName))
                                            .font(.subheadline.weight(.semibold))
                                        Spacer()
                                        Button(l10n.t(.updateViewNotesGitHub)) {
                                            NSWorkspace.shared.open(release.htmlURL)
                                        }
                                        .buttonStyle(.bordered)
                                        .controlSize(.small)

                                        if release.zipAsset != nil {
                                            Button(l10n.t(.updateNowButton)) {
                                                coordinator.instalarActualizacion(release)
                                            }
                                            .buttonStyle(.borderedProminent)
                                            .tint(TRTheme.emerald)
                                            .controlSize(.small)
                                            .disabled(coordinator.updaterService.state.isBusy)
                                        }
                                    }

                                    switch coordinator.updaterService.state {
                                    case .downloading(let progress, _, _):
                                        ProgressView(value: progress)
                                            .tint(TRTheme.emerald)
                                    case .extracting:
                                        HStack(spacing: 6) {
                                            ProgressView().controlSize(.mini)
                                            Text(l10n.t(.updaterExtracting)).font(.caption2).foregroundStyle(.secondary)
                                        }
                                    case .installing:
                                        HStack(spacing: 6) {
                                            ProgressView().controlSize(.mini)
                                            Text(l10n.t(.updaterInstalling)).font(.caption2).foregroundStyle(TRTheme.positive(colorScheme))
                                        }
                                    case .manualInstallRequired(let zipURL):
                                        HStack(spacing: 6) {
                                            Text(l10n.t(.updaterManualRequiredTitle))
                                                .font(.caption2.weight(.semibold))
                                                .foregroundStyle(.orange)
                                            Button(l10n.t(.updaterRevealInFinder)) {
                                                NSWorkspace.shared.activateFileViewerSelecting([zipURL])
                                            }
                                            .buttonStyle(.link)
                                            .font(.caption2)
                                        }
                                    case .failed(let err):
                                        Text(err).font(.caption2).foregroundStyle(.red)
                                    case .idle:
                                        EmptyView()
                                    }

                                    if !release.body.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                                        Text(release.body)
                                            .font(.caption2)
                                            .foregroundStyle(.secondary)
                                            .lineLimit(4)
                                    }
                                }
                            case .failed(let msg):
                                HStack(spacing: 6) {
                                    Image(systemName: "exclamationmark.triangle.fill")
                                        .foregroundStyle(.orange)
                                    Text(msg)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                    .padding(14)
                    .trCard(cornerRadius: 12, thin: true)
                }
            }
            .padding(20)
        }
    }

    // MARK: - Pestaña 2: Alertas

    private var alertsTab: some View {
        let rebalanceCfg = coordinator.alertaRebalanceo
        let availableAssets: [(simbolo: String, nombre: String)] = {
            if let perfil = coordinator.activeProfile {
                return coordinator.calcularResumen(perfil: perfil).posiciones.map { ($0.simbolo, $0.nombre) }
            }
            return coordinator.mapeos
                .filter { !$0.simbolo.hasPrefix("__BENCH_") }
                .map { ($0.simbolo, $0.nombre.isEmpty ? $0.simbolo : $0.nombre) }
        }()

        return ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 10) {
                    Label(l10n.t(.settingsRebalanceAlertSection), systemImage: "slider.horizontal.3")
                        .font(.headline)

                    VStack(alignment: .leading, spacing: 10) {
                        Toggle(isOn: Binding(
                            get: { rebalanceCfg.activa },
                            set: { newVal in
                                Task {
                                    await coordinator.actualizarAlertaRebalanceo(
                                        activa: newVal,
                                        umbralPct: rebalanceCfg.umbralDesviacionPct
                                    )
                                }
                            }
                        )) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(l10n.t(.settingsRebalanceAlertToggle))
                                    .font(.body.weight(.medium))
                                Text(l10n.t(.settingsRebalanceAlertSub))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .toggleStyle(.switch)

                        HStack(spacing: 12) {
                            Text(l10n.t(.settingsRebalanceThreshold))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            Slider(
                                value: Binding(
                                    get: { rebalanceCfg.umbralDesviacionPct },
                                    set: { newVal in
                                        Task {
                                            await coordinator.actualizarAlertaRebalanceo(
                                                activa: rebalanceCfg.activa,
                                                umbralPct: (newVal * 2).rounded() / 2
                                            )
                                        }
                                    }
                                ),
                                in: 1.0...20.0,
                                step: 0.5
                            )
                            .disabled(!rebalanceCfg.activa)
                            Text("±\(l10n.pct(rebalanceCfg.umbralDesviacionPct))")
                                .font(.caption.weight(.semibold))
                                .monospacedDigit()
                                .frame(width: 58, alignment: .trailing)
                        }
                    }
                    .padding(14)
                    .trCard(cornerRadius: 12, thin: true)
                }

                VStack(alignment: .leading, spacing: 10) {
                    Label(l10n.t(.settingsPriceAlertsSection), systemImage: "bell.badge")
                        .font(.headline)

                    VStack(alignment: .leading, spacing: 10) {
                        if availableAssets.isEmpty {
                            Text(l10n.t(.settingsPriceAlertsNeedCSV))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        } else {
                            HStack(spacing: 8) {
                                Picker("", selection: $selectedAlertSymbol) {
                                    Text(l10n.t(.settingsSelectAsset)).tag("")
                                    ForEach(availableAssets, id: \.simbolo) { asset in
                                        Text(asset.nombre).tag(asset.simbolo)
                                    }
                                }
                                .labelsHidden()
                                .frame(maxWidth: .infinity)

                                Picker("", selection: $alertCondition) {
                                    ForEach(CondicionAlertaPrecio.allCases) { cond in
                                        Text(cond.etiqueta(lang: l10n.resolved)).tag(cond)
                                    }
                                }
                                .labelsHidden()
                                .frame(width: 155)

                                TextField("€", text: $alertPriceText)
                                    .textFieldStyle(.roundedBorder)
                                    .monospacedDigit()
                                    .frame(width: 82)

                                Button(l10n.t(.commonAdd)) {
                                    guard !selectedAlertSymbol.isEmpty,
                                          let chosen = availableAssets.first(where: { $0.simbolo == selectedAlertSymbol }) else {
                                        alertFormError = l10n.t(.settingsSelectAssetError)
                                        return
                                    }
                                    let parsed = CSVImporter.parseNumber(alertPriceText)
                                    guard parsed.isFinite, parsed > 0 else {
                                        alertFormError = l10n.t(.detailPriceAlertInvalid)
                                        return
                                    }
                                    alertFormError = nil
                                    alertPriceText = ""
                                    Task {
                                        await coordinator.agregarAlertaPrecio(
                                            simbolo: chosen.simbolo,
                                            nombreActivo: chosen.nombre,
                                            condicion: alertCondition,
                                            precioObjetivoEur: parsed
                                        )
                                    }
                                }
                                .buttonStyle(.borderedProminent)
                                .controlSize(.small)
                            }

                            if let alertFormError {
                                Text(alertFormError)
                                    .font(.caption2)
                                    .foregroundStyle(.red)
                            }
                        }

                        if !coordinator.alertasPrecio.isEmpty {
                            Divider().opacity(TRTheme.subtleDividerOpacity)

                            VStack(spacing: 6) {
                                ForEach(coordinator.alertasPrecio) { alert in
                                    HStack(spacing: 8) {
                                        VStack(alignment: .leading, spacing: 1) {
                                            Text(alert.nombreActivo)
                                                .font(.caption.weight(.semibold))
                                                .lineLimit(1)
                                            Text("\(alert.simbolo) · \(alert.condicion.etiqueta(lang: l10n.resolved)) \(l10n.eur(alert.precioObjetivoEur))")
                                                .font(.caption2)
                                                .foregroundStyle(.secondary)
                                                .monospacedDigit()
                                        }
                                        Spacer()
                                        if alert.disparada {
                                            TRBadgePill(text: l10n.t(.detailAlertTriggered), color: .orange)
                                            Button(l10n.t(.detailAlertRearm)) {
                                                coordinator.rearmarAlertaPrecio(id: alert.id)
                                            }
                                            .buttonStyle(.link)
                                            .font(.caption2)
                                        } else {
                                            Toggle("", isOn: Binding(
                                                get: { alert.activa },
                                                set: { _ in
                                                    Task { await coordinator.alternarAlertaPrecio(id: alert.id) }
                                                }
                                            ))
                                            .labelsHidden()
                                            .toggleStyle(.switch)
                                            .controlSize(.mini)
                                        }
                                        Button {
                                            coordinator.eliminarAlertaPrecio(id: alert.id)
                                        } label: {
                                            Image(systemName: "trash")
                                                .font(.caption)
                                                .foregroundStyle(.secondary)
                                        }
                                        .buttonStyle(.plain)
                                    }
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 6)
                                    .background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 8))
                                }
                            }
                        } else if !availableAssets.isEmpty {
                            Text(l10n.t(.settingsNoPriceAlertsHint))
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .padding(14)
                    .trCard(cornerRadius: 12, thin: true)
                }

                Text(l10n.t(.settingsNotificationsFootnote))
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            .padding(20)
        }
    }

    // MARK: - Pestaña 3: Sincronización

    private var storageTab: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Label(l10n.t(.settingsStorageSection), systemImage: "icloud")
                        .font(.headline)
                    Spacer()
                    TRBadgePill(
                        text: coordinator.isUsingCustomFolder ? l10n.t(.settingsBadgeCustomFolder) : l10n.t(.settingsBadgeLocalDefault),
                        color: coordinator.isUsingCustomFolder ? .blue : .secondary
                    )
                }

                VStack(alignment: .leading, spacing: 12) {
                    Text(l10n.t(.settingsStorageDescription))
                        .font(.caption)
                        .foregroundStyle(.secondary)

                    VStack(alignment: .leading, spacing: 4) {
                        Text(l10n.t(.settingsActiveLocation))
                            .font(.caption2.weight(.semibold))
                            .tracking(0.4)
                            .foregroundStyle(.secondary)

                        HStack(spacing: 8) {
                            Image(systemName: coordinator.isUsingCustomFolder ? "folder.badge.person.crop" : "internaldrive")
                                .foregroundStyle(.secondary)
                            Text(coordinator.activeStorageDirectoryPath)
                                .font(.caption.monospaced())
                                .lineLimit(2)
                                .truncationMode(.middle)
                                .textSelection(.enabled)
                            Spacer()
                            Button(l10n.t(.commonShow)) {
                                if let url = coordinator.activeStorageURL {
                                    NSWorkspace.shared.activateFileViewerSelecting([url])
                                } else {
                                    NSWorkspace.shared.open(URL(fileURLWithPath: coordinator.activeStorageDirectoryPath))
                                }
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                        }
                        .padding(10)
                        .background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 8))
                    }

                    HStack(spacing: 10) {
                        Button {
                            showingFolderImporter = true
                        } label: {
                            Label(l10n.t(.settingsChooseFolder), systemImage: "folder.badge.plus")
                        }
                        .buttonStyle(.borderedProminent)

                        Button(l10n.t(.settingsBackToLocal)) {
                            coordinator.volverAlmacenamientoLocal()
                            localFeedback = coordinator.errorMessage ?? coordinator.statusMessage
                            isErrorFeedback = coordinator.errorMessage != nil
                        }
                        .buttonStyle(.bordered)
                        .disabled(!coordinator.isUsingCustomFolder)
                    }

                    if let feedback = localFeedback {
                        HStack(spacing: 6) {
                            Image(systemName: isErrorFeedback ? "exclamationmark.triangle.fill" : "checkmark.circle.fill")
                                .foregroundStyle(isErrorFeedback ? Color.red : Color.green)
                            Text(feedback)
                                .font(.caption)
                                .foregroundStyle(isErrorFeedback ? Color.red : Color.secondary)
                        }
                    }
                }
                .padding(14)
                .trCard(cornerRadius: 12, thin: true)
            }
            .padding(20)
        }
    }
}
