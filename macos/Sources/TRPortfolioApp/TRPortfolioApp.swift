import AppKit
import SwiftUI
import TRPortfolioCore

/// Alias al property wrapper `SwiftUI.State<Value>` para compilar sin requerir el plugin SwiftUIMacros fuera de Xcode.
typealias ViewState = SwiftUI.State

final class AppDelegate: NSObject, NSApplicationDelegate {
    var keepAliveWhenMenuBarActive: () -> Bool = { false }

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Necesario al lanzar con `swift run` (sin bundle .app) para que macOS le dé foco de teclado y barra de menús.
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
        DispatchQueue.main.async {
            NSApp.windows.first?.makeKeyAndOrderFront(nil)
        }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        !keepAliveWhenMenuBarActive()
    }
}

@main
struct TRPortfolioApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @ViewState private var coordinator = PortfolioCoordinator()

    var body: some Scene {
        @Bindable var bindableCoordinator = coordinator

        WindowGroup("TR Portfolio", id: "main") {
            MainWindowView()
                .environment(coordinator)
                .frame(minWidth: 1080, minHeight: 700)
                .onAppear {
                    let coord = coordinator
                    appDelegate.keepAliveWhenMenuBarActive = { [weak coord] in
                        coord?.showMenuBarExtra ?? false
                    }
                    NSApp.setActivationPolicy(.regular)
                    NSApp.activate(ignoringOtherApps: true)
                }
        }
        .windowStyle(.automatic)
        .windowToolbarStyle(.unified)
        .commands {
            CommandGroup(after: .appInfo) {
                Button("Buscar actualizaciones…") {
                    Task {
                        await coordinator.buscarActualizaciones(mostrarHoja: true)
                    }
                }
                .disabled(coordinator.isCheckingUpdates)
            }

            CommandGroup(after: .newItem) {
                Button("Importar CSV de Trade Republic…") {
                    coordinator.showImportCSVSheet = true
                }
                .keyboardShortcut("i", modifiers: [.command])
                .disabled(coordinator.activeProfile == nil || coordinator.isWorking)

                Divider()

                Button("Exportar backup (.json)…") {
                    coordinator.showExportBackupSheet = true
                }
                .keyboardShortcut("e", modifiers: [.command, .shift])

                Button("Restaurar backup (.json)…") {
                    coordinator.showRestoreBackupSheet = true
                }

                Divider()

                Button("Actualizar precios") {
                    Task {
                        await coordinator.actualizarPrecios(perfil: coordinator.activeProfile)
                    }
                }
                .keyboardShortcut("r", modifiers: [.command])
                .disabled(coordinator.isWorking)
            }

            CommandMenu("Navegación") {
                ForEach(SidebarSection.allCases) { section in
                    Button(section.rawValue) {
                        coordinator.selectedSection = section
                    }
                    .keyboardShortcut(section.shortcutKey, modifiers: [.command])
                }

                Divider()

                Button("Buscar en Posiciones") {
                    coordinator.enfocarBusquedaPosiciones()
                }
                .keyboardShortcut("f", modifiers: [.command])

                Divider()

                Button(coordinator.privacyMode ? "Desactivar Modo Privacidad" : "Activar Modo Privacidad") {
                    coordinator.privacyMode.toggle()
                }
                .keyboardShortcut("p", modifiers: [.command])
            }
        }

        MenuBarExtra(isInserted: $bindableCoordinator.showMenuBarExtra) {
            MenuBarPopoverView()
                .environment(coordinator)
        } label: {
            Image(systemName: "chart.line.uptrend.xyaxis")
        }
        .menuBarExtraStyle(.window)

        Settings {
            SettingsView()
                .environment(coordinator)
        }
    }
}
