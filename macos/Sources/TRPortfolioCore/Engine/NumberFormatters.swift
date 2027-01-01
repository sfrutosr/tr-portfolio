import Foundation

/// Formateadores numéricos adaptados al idioma activo (`es` -> `1.234,56 €`, `en` -> `1,234.56 €`),
/// forzando siempre el separador de miles incluso en cifras de 4 dígitos.
public enum TRFormatters {
    private static func makeBaseFormatter(minDecimals: Int, maxDecimals: Int, lang: ResolvedLanguage) -> NumberFormatter {
        let nf = NumberFormatter()
        // en_US_POSIX evita la regla CLDR es_ES de omitir el separador de miles en cifras de 4 dígitos
        nf.locale = Locale(identifier: "en_US_POSIX")
        nf.numberStyle = .decimal
        nf.usesGroupingSeparator = true
        nf.groupingSeparator = (lang == .en) ? "," : "."
        nf.decimalSeparator = (lang == .en) ? "." : ","
        nf.groupingSize = 3
        nf.minimumFractionDigits = minDecimals
        nf.maximumFractionDigits = maxDecimals
        return nf
    }

    public static let maskedEUR = "••••\u{00A0}€"
    public static let maskedShares = "••••"

    public static func formatEUR(_ value: Double, privacy: Bool = false, lang: ResolvedLanguage = .es) -> String {
        if privacy { return maskedEUR }
        let safe = value.isFinite ? value : 0
        let nf = makeBaseFormatter(minDecimals: 2, maxDecimals: 2, lang: lang)
        let num = nf.string(from: NSNumber(value: safe)) ?? (lang == .en ? "0.00" : "0,00")
        return "\(num)\u{00A0}€"
    }

    public static func formatSignedEUR(_ value: Double, privacy: Bool = false, lang: ResolvedLanguage = .es) -> String {
        if privacy { return maskedEUR }
        let safe = value.isFinite ? value : 0
        let prefix = safe > 0 ? "+" : ""
        return "\(prefix)\(formatEUR(safe, lang: lang))"
    }

    public static func formatPercent(_ value: Double, signed: Bool = false, lang: ResolvedLanguage = .es) -> String {
        let safe = value.isFinite ? value : 0
        let nf = makeBaseFormatter(minDecimals: 1, maxDecimals: 2, lang: lang)
        let num = nf.string(from: NSNumber(value: safe)) ?? (lang == .en ? "0.0" : "0,0")
        let prefix = signed && safe > 0 ? "+" : ""
        return "\(prefix)\(num) %"
    }

    public static func formatShares(_ value: Double, privacy: Bool = false, lang: ResolvedLanguage = .es) -> String {
        if privacy { return maskedShares }
        let safe = value.isFinite ? value : 0
        if abs(safe) < 1e-10 { return "0" }
        let nf = makeBaseFormatter(minDecimals: 0, maxDecimals: 6, lang: lang)
        return nf.string(from: NSNumber(value: safe)) ?? "0"
    }

    public static func formatISODateToES(_ isoDate: String?) -> String {
        guard let isoDate, isoDate.count == 10 else { return "—" }
        let parts = isoDate.split(separator: "-")
        guard parts.count == 3 else { return isoDate }
        return "\(parts[2])/\(parts[1])/\(parts[0])"
    }

    public static func formatISODate(_ isoDate: String?, lang: ResolvedLanguage = .es) -> String {
        guard let isoDate, isoDate.count == 10 else { return "—" }
        let parts = isoDate.split(separator: "-")
        guard parts.count == 3 else { return isoDate }
        switch lang {
        case .es:
            return "\(parts[2])/\(parts[1])/\(parts[0])"
        case .en:
            return "\(parts[0])-\(parts[1])-\(parts[2])"
        }
    }
}
