import AppKit
import SwiftUI
import TRPortfolioCore
import UniformTypeIdentifiers

/// Vista nativa de Ajustes (`⌘,`) organizada en pestañas: General y actualizaciones, Alertas locales y Sincronización iCloud Drive.
struct SettingsView: View {
    @Environment(PortfolioCoordinator.self) private var coordinator
    @Environment(\.colorScheme) private var colorScheme

    @ViewState private var showingFolderImporter = false
    @ViewState private var localFeedback: String?
    @ViewState private var isErrorFeedback = false

    // Controles para crear alerta de precio desde Ajustes
    @ViewState private var selectedAlertSymbol: String = ""
    @ViewState private var alertCondition: CondicionAlertaPrecio = .porDebajo
    @ViewState private var alertPriceText: String = ""
    @ViewState private var alertFormError: String?

    var body: some View {
        TabView {
            generalTab
                .tabItem {
                    Label("General", systemImage: "gearshape")
                }

            alertsTab
                .tabItem {
                    Label("Alertas", systemImage: "bell")
                }

            storageTab
                .tabItem {
                    Label("Sincronización", systemImage: "icloud")
                }
        }
        .frame(width: 580, height: 470)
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
                localFeedback = "No se pudo abrir la carpeta: \(error.localizedDescription)"
                isErrorFeedback = true
            }
        }
    }

    // MARK: - Pestaña 1: General y Actualizaciones

    private var generalTab: some View {
        @Bindable var bindableCoordinator = coordinator

        return ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 10) {
                    Label("Interfaz y barra de menú", systemImage: "menubar.rectangle")
                        .font(.headline)

                    VStack(alignment: .leading, spacing: 10) {
                        Toggle(isOn: $bindableCoordinator.showMenuBarExtra) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Mostrar widget en la barra de menú")
                                    .font(.body.weight(.medium))
                                Text("Consulta patrimonio, variación 1D y top 3 activos desde la barra superior de macOS.")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .toggleStyle(.switch)

                        Divider().opacity(TRTheme.subtleDividerOpacity)

                        Toggle(isOn: $bindableCoordinator.privacyMode) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Modo Privacidad activo (⌘P)")
                                    .font(.body.weight(.medium))
                                Text("Oculta todos los importes en euros (•••• €) manteniendo visibles porcentajes y gráficas.")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .toggleStyle(.switch)
                    }
                    .padding(14)
                    .trCard(cornerRadius: 12, thin: true)
                }

                // Comprobador de versiones en GitHub Releases
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Label("Actualizaciones", systemImage: "arrow.down.circle")
                            .font(.headline)
                        Spacer()
                        TRBadgePill(text: "v\(coordinator.currentAppVersion)", color: .secondary)
                    }

                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("GitHub Releases (sfrutosr/tr-portfolio)")
                                    .font(.body.weight(.medium))
                                Text("Comprueba manualmente si existe una versión más reciente para macOS.")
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
                                        Text("Buscando…")
                                    }
                                } else {
                                    Label("Buscar actualizaciones", systemImage: "arrow.clockwise")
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
                                    Text("Tienes la última versión disponible (v\(cur) · último release \(latest)).")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                            case .updateAvailable(_, let release):
                                VStack(alignment: .leading, spacing: 8) {
                                    HStack {
                                        Image(systemName: "sparkles")
                                            .foregroundStyle(TRTheme.positive(colorScheme))
                                        Text("Nueva versión disponible: \(release.tagName)")
                                            .font(.subheadline.weight(.semibold))
                                        Spacer()
                                        Button("Abrir en GitHub") {
                                            NSWorkspace.shared.open(release.htmlURL)
                                        }
                                        .buttonStyle(.borderedProminent)
                                        .controlSize(.small)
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

    // MARK: - Pestaña 2: Alertas Locales (Precio y Rebalanceo)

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
                // Alerta de rebalanceo
                VStack(alignment: .leading, spacing: 10) {
                    Label("Alerta de rebalanceo (Target Allocation)", systemImage: "slider.horizontal.3")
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
                                Text("Avisar si algún activo se desvía de su % objetivo")
                                    .font(.body.weight(.medium))
                                Text("Se evalúa localmente al actualizar precios (máximo un aviso cada 24 h por activo).")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .toggleStyle(.switch)

                        HStack(spacing: 12) {
                            Text("Umbral de desviación:")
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
                            Text("±\(TRFormatters.formatPercent(rebalanceCfg.umbralDesviacionPct))")
                                .font(.caption.weight(.semibold))
                                .monospacedDigit()
                                .frame(width: 58, alignment: .trailing)
                        }
                    }
                    .padding(14)
                    .trCard(cornerRadius: 12, thin: true)
                }

                // Alertas de precio
                VStack(alignment: .leading, spacing: 10) {
                    Label("Alertas de precio en EUR", systemImage: "bell.badge")
                        .font(.headline)

                    VStack(alignment: .leading, spacing: 10) {
                        if availableAssets.isEmpty {
                            Text("Importa un CSV primero para configurar alertas sobre tus activos.")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        } else {
                            HStack(spacing: 8) {
                                Picker("Activo", selection: $selectedAlertSymbol) {
                                    Text("Seleccionar activo…").tag("")
                                    ForEach(availableAssets, id: \.simbolo) { asset in
                                        Text(asset.nombre).tag(asset.simbolo)
                                    }
                                }
                                .labelsHidden()
                                .frame(maxWidth: .infinity)

                                Picker("Condición", selection: $alertCondition) {
                                    ForEach(CondicionAlertaPrecio.allCases) { cond in
                                        Text(cond.etiqueta).tag(cond)
                                    }
                                }
                                .labelsHidden()
                                .frame(width: 155)

                                TextField("€", text: $alertPriceText)
                                    .textFieldStyle(.roundedBorder)
                                    .monospacedDigit()
                                    .frame(width: 82)

                                Button("Añadir") {
                                    guard !selectedAlertSymbol.isEmpty,
                                          let chosen = availableAssets.first(where: { $0.simbolo == selectedAlertSymbol }) else {
                                        alertFormError = "Elige un activo."
                                        return
                                    }
                                    let parsed = CSVImporter.parseNumber(alertPriceText)
                                    guard parsed.isFinite, parsed > 0 else {
                                        alertFormError = "Introduce un precio objetivo válido (> 0 €)."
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
                                            Text("\(alert.simbolo) · \(alert.condicion.etiqueta) \(TRFormatters.formatEUR(alert.precioObjetivoEur))")
                                                .font(.caption2)
                                                .foregroundStyle(.secondary)
                                                .monospacedDigit()
                                        }
                                        Spacer()
                                        if alert.disparada {
                                            TRBadgePill(text: "Disparada", color: .orange)
                                            Button("Re-armar") {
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
                            Text("No tienes alertas de precio activas. También puedes añadirlas desde la vista de detalle de cualquier activo.")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .padding(14)
                    .trCard(cornerRadius: 12, thin: true)
                }

                Text("Las notificaciones son 100 % locales (UserNotifications) y solo solicitan permiso a macOS cuando activas alguna alerta.")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            .padding(20)
        }
    }

    // MARK: - Pestaña 3: Almacenamiento y Sincronización (iCloud Drive)

    private var storageTab: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Label("Almacenamiento y sincronización", systemImage: "icloud")
                        .font(.headline)
                    Spacer()
                    TRBadgePill(
                        text: coordinator.isUsingCustomFolder ? "Carpeta personalizada" : "Local por defecto",
                        color: coordinator.isUsingCustomFolder ? .blue : .secondary
                    )
                }

                VStack(alignment: .leading, spacing: 12) {
                    Text("Por defecto, tus datos se guardan localmente en Application Support. Si quieres sincronizar tu cartera entre varios Mac, selecciona una carpeta dentro de **iCloud Drive** (o cualquier carpeta sincronizada).")
                        .font(.caption)
                        .foregroundStyle(.secondary)

                    VStack(alignment: .leading, spacing: 4) {
                        Text("UBICACIÓN ACTIVA")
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
                            Button("Mostrar") {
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
                            Label("Elegir carpeta (iCloud Drive…)", systemImage: "folder.badge.plus")
                        }
                        .buttonStyle(.borderedProminent)

                        Button("Volver a almacenamiento local") {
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
