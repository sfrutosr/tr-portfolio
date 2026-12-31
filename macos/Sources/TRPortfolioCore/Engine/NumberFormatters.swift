import Foundation

/// Formateadores numéricos en `es_ES` forzando siempre el separador de miles con punto (`.`)
/// incluso en cifras de 4 dígitos (ej. `1.234,56 €`) y coma decimal (`,`).
public enum TRFormatters {
    private static func makeBaseFormatter(minDecimals: Int, maxDecimals: Int) -> NumberFormatter {
        let nf = NumberFormatter()
        // en_US_POSIX evita la regla CLDR es_ES de omitir el separador de miles en cifras de 4 dígitos
        nf.locale = Locale(identifier: "en_US_POSIX")
        nf.numberStyle = .decimal
        nf.usesGroupingSeparator = true
        nf.groupingSeparator = "."
        nf.decimalSeparator = ","
        nf.groupingSize = 3
        nf.minimumFractionDigits = minDecimals
        nf.maximumFractionDigits = maxDecimals
        return nf
    }

    public static let maskedEUR = "••••\u{00A0}€"

    public static func formatEUR(_ value: Double, privacy: Bool = false) -> String {
        if privacy { return maskedEUR }
        let safe = value.isFinite ? value : 0
        let nf = makeBaseFormatter(minDecimals: 2, maxDecimals: 2)
        let num = nf.string(from: NSNumber(value: safe)) ?? "0,00"
        return "\(num)\u{00A0}€"
    }

    public static func formatSignedEUR(_ value: Double, privacy: Bool = false) -> String {
        if privacy { return maskedEUR }
        let safe = value.isFinite ? value : 0
        let prefix = safe > 0 ? "+" : ""
        return "\(prefix)\(formatEUR(safe))"
    }

    public static func formatPercent(_ value: Double, signed: Bool = false) -> String {
        let safe = value.isFinite ? value : 0
        let nf = makeBaseFormatter(minDecimals: 1, maxDecimals: 2)
        let num = nf.string(from: NSNumber(value: safe)) ?? "0,0"
        let prefix = signed && safe > 0 ? "+" : ""
        return "\(prefix)\(num) %"
    }

    public static func formatShares(_ value: Double) -> String {
        let safe = value.isFinite ? value : 0
        if abs(safe) < 1e-10 { return "0" }
        let nf = makeBaseFormatter(minDecimals: 0, maxDecimals: 6)
        return nf.string(from: NSNumber(value: safe)) ?? "0"
    }

    public static func formatISODateToES(_ isoDate: String?) -> String {
        guard let isoDate, isoDate.count == 10 else { return "—" }
        let parts = isoDate.split(separator: "-")
        guard parts.count == 3 else { return isoDate }
        return "\(parts[2])/\(parts[1])/\(parts[0])"
    }
}
