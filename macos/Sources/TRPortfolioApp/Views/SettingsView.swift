import AppKit
import SwiftUI
import TRPortfolioCore
import UniformTypeIdentifiers

/// Vista nativa de Ajustes (`⌘,`) para configurar el widget de barra de menú y la sincronización opcional en iCloud Drive.
struct SettingsView: View {
    @Environment(PortfolioCoordinator.self) private var coordinator

    @ViewState private var showingFolderImporter = false
    @ViewState private var localFeedback: String?
    @ViewState private var isErrorFeedback = false

    var body: some View {
        @Bindable var bindableCoordinator = coordinator

        VStack(alignment: .leading, spacing: 18) {
            // Sección 1: General y barra de menú
            VStack(alignment: .leading, spacing: 10) {
                Label("General", systemImage: "gearshape")
                    .font(.headline)

                VStack(alignment: .leading, spacing: 10) {
                    Toggle(isOn: $bindableCoordinator.showMenuBarExtra) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Mostrar widget en la barra de menú")
                                .font(.body.weight(.medium))
                            Text("Permite consultar tu patrimonio, variación 1D y top 3 activos desde la barra superior de macOS.")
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

            // Sección 2: Almacenamiento y sincronización opcional (iCloud Drive / carpeta personalizada)
            VStack(alignment: .leading, spacing: 10) {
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

            Spacer(minLength: 0)
        }
        .padding(20)
        .frame(width: 540, height: 410)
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
}
