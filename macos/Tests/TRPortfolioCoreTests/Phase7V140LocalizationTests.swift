import Foundation
import Testing
@testable import TRPortfolioCore

@Suite("v1.4.0 — Integridad de localización bilingüe (ES / EN)")
struct Phase7V140LocalizationTests {

    private func placeholderSequence(in template: String) -> [String] {
        // Extrae especificadores de formato (%@, %d, %f) en orden
        var tokens: [String] = []
        let chars = Array(template)
        var i = 0
        while i < chars.count {
            if chars[i] == "%", i + 1 < chars.count {
                let next = chars[i + 1]
                if next == "%" {
                    i += 2
                    continue
                }
                if next == "@" || next == "d" || next == "f" {
                    tokens.append("%\(next)")
                    i += 2
                    continue
                }
            }
            i += 1
        }
        return tokens
    }

    @Test("Todas las claves L10nKey existen en ES y EN, sin cadenas vacías y con los mismos placeholders")
    func localizationCompletenessESAndEN() {
        #expect(L10n.tableES.count == L10nKey.allCases.count)
        #expect(L10n.tableEN.count == L10nKey.allCases.count)

        for key in L10nKey.allCases {
            let esVal = L10n.tableES[key]
            let enVal = L10n.tableEN[key]

            #expect(esVal != nil, "Falta clave ES: \(key.rawValue)")
            #expect(enVal != nil, "Falta clave EN: \(key.rawValue)")

            let esTrim = (esVal ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            let enTrim = (enVal ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            #expect(!esTrim.isEmpty, "Cadena ES vacía para clave: \(key.rawValue)")
            #expect(!enTrim.isEmpty, "Cadena EN vacía para clave: \(key.rawValue)")

            let esPlaceholders = placeholderSequence(in: esTrim)
            let enPlaceholders = placeholderSequence(in: enTrim)
            #expect(
                esPlaceholders == enPlaceholders,
                "Placeholders distintos en \(key.rawValue): ES=\(esPlaceholders) vs EN=\(enPlaceholders)"
            )
        }
    }

    @Test("AppLanguage resuelve correctamente modo sistema, español e inglés y formatea números y CSV")
    func languageResolutionAndFormatting() {
        #expect(AppLanguage.es.resolve(preferredLanguages: ["en-US"]) == .es)
        #expect(AppLanguage.en.resolve(preferredLanguages: ["es-ES"]) == .en)
        #expect(AppLanguage.system.resolve(preferredLanguages: ["es-ES", "en-US"]) == .es)
        #expect(AppLanguage.system.resolve(preferredLanguages: ["en-US", "es-ES"]) == .en)
        #expect(AppLanguage.system.resolve(preferredLanguages: ["de-DE"]) == .en)

        #expect(TRFormatters.formatEUR(1234.56, lang: .es) == "1.234,56\u{00A0}€")
        #expect(TRFormatters.formatEUR(1234.56, lang: .en) == "1,234.56\u{00A0}€")
        #expect(TRFormatters.formatISODate("2026-12-31", lang: .es) == "31/12/2026")
        #expect(TRFormatters.formatISODate("2026-12-31", lang: .en) == "2026-12-31")

        #expect(L10n.monthLabels(lang: .es).count == 12)
        #expect(L10n.monthLabels(lang: .en).first == "Jan")

        let emptyReport = FiscalReportEngine.computeReport(transacciones: [], selectedYear: 2026, mapeosPorSimbolo: [:])
        let csvEN = FiscalExportEngine.generateCSV(report: emptyReport, profileName: "Family", lang: .en)
        #expect(csvEN.contains("CLOSED SALES (FIFO)"))
        #expect(csvEN.contains("PASSIVE INCOME SUMMARY"))
        #expect(csvEN.contains("Dividends,0,0.00,0.00,0.00"))
    }
}
