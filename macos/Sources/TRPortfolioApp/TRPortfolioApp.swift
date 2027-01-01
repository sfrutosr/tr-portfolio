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
    @AppStorage(LocalizationManager.storageKey) private var storedAppLanguage: String = AppLanguage.system.rawValue
    @ViewState private var coordinator = PortfolioCoordinator()
    @ViewState private var localization = LocalizationManager()

    private var activeLocale: Locale {
        (AppLanguage(rawValue: storedAppLanguage) ?? localization.selection).resolve().locale
    }

    var body: some Scene {
        @Bindable var bindableCoordinator = coordinator

        WindowGroup("TR Portfolio", id: "main") {
            MainWindowView()
                .environment(coordinator)
                .environment(localization)
                .environment(\.locale, localization.locale)
                .frame(minWidth: 1080, minHeight: 700)
                .trGlassWindow()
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
                Button(localization.t(.menuCheckUpdates)) {
                    Task {
                        await coordinator.buscarActualizaciones(mostrarHoja: true)
                    }
                }
                .disabled(coordinator.isCheckingUpdates)
            }

            CommandGroup(after: .newItem) {
                Button(localization.t(.menuImportCSV)) {
                    coordinator.showImportCSVSheet = true
                }
                .keyboardShortcut("i", modifiers: [.command])
                .disabled(coordinator.activeProfile == nil || coordinator.isWorking || coordinator.isDemoMode)

                if coordinator.isShowingDemoBanner {
                    Button(localization.t(.menuExitDemo)) {
                        coordinator.solicitarSalirModoDemo()
                    }
                } else {
                    Button(localization.t(.menuLoadDemo)) {
                        coordinator.solicitarModoDemo()
                    }
                }

                Divider()

                Button(localization.t(.menuExportBackup)) {
                    coordinator.showExportBackupSheet = true
                }
                .keyboardShortcut("e", modifiers: [.command, .shift])

                Button(localization.t(.menuRestoreBackup)) {
                    coordinator.showRestoreBackupSheet = true
                }

                Divider()

                Button(localization.t(.menuRefreshPrices)) {
                    Task {
                        await coordinator.actualizarPrecios(perfil: coordinator.activeProfile)
                    }
                }
                .keyboardShortcut("r", modifiers: [.command])
                .disabled(coordinator.isWorking)
            }

            CommandMenu(localization.t(.menuNavigation)) {
                ForEach(SidebarSection.allCases) { section in
                    Button(section.title(lang: localization.resolved)) {
                        coordinator.selectedSection = section
                    }
                    .keyboardShortcut(section.shortcutKey, modifiers: [.command])
                }

                Divider()

                Button(localization.t(.menuCommandPalette)) {
                    coordinator.showCommandPalette.toggle()
                }
                .keyboardShortcut("k", modifiers: [.command])

                Divider()

                Button(localization.t(.menuSearchPositions)) {
                    coordinator.enfocarBusquedaPosiciones()
                }
                .keyboardShortcut("f", modifiers: [.command])

                Divider()

                Button(coordinator.privacyMode ? localization.t(.menuDisablePrivacy) : localization.t(.menuEnablePrivacy)) {
                    coordinator.privacyMode.toggle()
                }
                .keyboardShortcut("p", modifiers: [.command])
            }
        }

        MenuBarExtra(isInserted: $bindableCoordinator.showMenuBarExtra) {
            MenuBarPopoverView()
                .environment(coordinator)
                .environment(localization)
                .environment(\.locale, localization.locale)
        } label: {
            Image(systemName: "chart.line.uptrend.xyaxis")
        }
        .menuBarExtraStyle(.window)

        Settings {
            SettingsView()
                .environment(coordinator)
                .environment(localization)
                .environment(\.locale, activeLocale)
                .trGlassWindow()
        }
    }
}
