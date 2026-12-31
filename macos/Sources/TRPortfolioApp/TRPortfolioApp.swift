import AppKit
import SwiftUI
import TRPortfolioCore

/// Alias al property wrapper `SwiftUI.State<Value>` para compilar sin requerir el plugin SwiftUIMacros fuera de Xcode.
typealias ViewState = SwiftUI.State

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        // Necesario al lanzar con `swift run` (sin bundle .app) para que macOS le dé foco de teclado y barra de menús.
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
        DispatchQueue.main.async {
            NSApp.windows.first?.makeKeyAndOrderFront(nil)
        }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }
}

@main
struct TRPortfolioApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @ViewState private var coordinator = PortfolioCoordinator()

    var body: some Scene {
        WindowGroup("Portfolio TR") {
            MainWindowView()
                .environment(coordinator)
                .frame(minWidth: 1080, minHeight: 700)
                .onAppear {
                    NSApp.setActivationPolicy(.regular)
                    NSApp.activate(ignoringOtherApps: true)
                }
        }
        .windowStyle(.automatic)
        .windowToolbarStyle(.unified)
        .commands {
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
        }
    }
}
