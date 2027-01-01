import Foundation
import Observation
import SwiftUI
import TRPortfolioCore

/// Gestor reactivo (`@Observable`) del idioma de la aplicación respaldado por `UserDefaults` (`"appLanguage"`).
/// Cambiar `selection` actualiza al instante toda la interfaz, gráficos, menús y `MenuBarExtra` sin reiniciar.
@Observable
@MainActor
final class LocalizationManager {
    static let storageKey = L10n.languageDefaultsKey

    var selection: AppLanguage {
        didSet {
            UserDefaults.standard.set(selection.rawValue, forKey: Self.storageKey)
        }
    }

    var resolved: ResolvedLanguage {
        selection.resolve()
    }

    var locale: Locale {
        resolved.locale
    }

    init() {
        let raw = UserDefaults.standard.string(forKey: Self.storageKey) ?? AppLanguage.system.rawValue
        self.selection = AppLanguage(rawValue: raw) ?? .system
    }

    func t(_ key: L10nKey) -> String {
        L10n.tr(key, lang: resolved)
    }

    func t(_ key: L10nKey, _ args: CVarArg...) -> String {
        L10n.format(key, arguments: args, lang: resolved)
    }

    func eur(_ value: Double, privacy: Bool = false) -> String {
        TRFormatters.formatEUR(value, privacy: privacy, lang: resolved)
    }

    func signedEur(_ value: Double, privacy: Bool = false) -> String {
        TRFormatters.formatSignedEUR(value, privacy: privacy, lang: resolved)
    }

    func pct(_ value: Double, signed: Bool = false) -> String {
        TRFormatters.formatPercent(value, signed: signed, lang: resolved)
    }

    func shares(_ value: Double, privacy: Bool = false) -> String {
        TRFormatters.formatShares(value, privacy: privacy, lang: resolved)
    }

    func date(_ isoDate: String?) -> String {
        TRFormatters.formatISODate(isoDate, lang: resolved)
    }
}
