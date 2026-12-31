import Foundation

// MARK: - 1. Market Ticker (Tira superior de cotizaciones globales)

/// Instrumentos clave de referencia mostrados en la tira superior opcional del Dashboard.
public enum MarketTickerInstrument: String, CaseIterable, Identifiable, Codable, Sendable {
    case eurusd = "EURUSD"
    case btc = "BTC"
    case gold = "GOLD"
    case sp500 = "SP500"
    case oil = "OIL"

    public var id: String { rawValue }

    /// Tickers candidatos en Yahoo Finance en orden de preferencia.
    public var candidateTickers: [String] {
        switch self {
        case .eurusd: return ["EURUSD=X"]
        case .btc: return ["BTC-EUR", "BTC-USD"]
        case .gold: return ["GC=F", "PPFB.DE"]
        case .sp500: return ["^GSPC", "SXR8.DE"]
        case .oil: return ["CL=F", "BZ=F"]
        }
    }

    public func label(lang: ResolvedLanguage) -> String {
        switch self {
        case .eurusd: return "EUR/USD"
        case .btc: return "BTC"
        case .gold: return L10n.tr(.tickerGold, lang: lang)
        case .sp500: return "S&P 500"
        case .oil: return L10n.tr(.tickerOil, lang: lang)
        }
    }

    public var displayOrder: Int {
        switch self {
        case .eurusd: return 0
        case .btc: return 1
        case .gold: return 2
        case .sp500: return 3
        case .oil: return 4
        }
    }
}

/// Cotización compacta de un instrumento global para el Market Ticker.
public struct MarketTickerQuote: Identifiable, Codable, Sendable, Equatable {
    public var id: String { instrument.rawValue }
    public let instrument: MarketTickerInstrument
    public let tickerUsed: String
    public let price: Double
    public let changePct: Double?
    public let currency: String
    public let updatedAt: Date

    public init(
        instrument: MarketTickerInstrument,
        tickerUsed: String,
        price: Double,
        changePct: Double?,
        currency: String,
        updatedAt: Date = Date()
    ) {
        self.instrument = instrument
        self.tickerUsed = tickerUsed
        self.price = price
        self.changePct = changePct
        self.currency = currency
        self.updatedAt = updatedAt
    }

    /// Formatea el precio de forma compacta y adaptada al instrumento e idioma (agrupando miles desde 1.000).
    public func formattedPrice(lang: ResolvedLanguage) -> String {
        guard price.isFinite else { return "—" }
        let nf = NumberFormatter()
        nf.locale = Locale(identifier: "en_US_POSIX")
        nf.numberStyle = .decimal
        nf.usesGroupingSeparator = true
        nf.groupingSize = 3
        nf.groupingSeparator = lang == .es ? "." : ","
        nf.decimalSeparator = lang == .es ? "," : "."

        switch instrument {
        case .eurusd:
            nf.minimumFractionDigits = 4
            nf.maximumFractionDigits = 4
            return nf.string(from: NSNumber(value: price)) ?? String(format: "%.4f", price)
        case .btc:
            nf.minimumFractionDigits = 0
            nf.maximumFractionDigits = 0
            let num = nf.string(from: NSNumber(value: price)) ?? String(format: "%.0f", price)
            let sym = currency.uppercased() == "USD" ? "$" : "€"
            return sym == "€" ? "\(num)\u{00A0}€" : "$\(num)"
        case .gold:
            nf.minimumFractionDigits = 0
            nf.maximumFractionDigits = 0
            let num = nf.string(from: NSNumber(value: price)) ?? String(format: "%.0f", price)
            let sym = currency.uppercased() == "EUR" ? "€" : "$"
            return sym == "€" ? "\(num)\u{00A0}€" : "$\(num)"
        case .sp500:
            nf.minimumFractionDigits = 0
            nf.maximumFractionDigits = 0
            return nf.string(from: NSNumber(value: price)) ?? String(format: "%.0f", price)
        case .oil:
            nf.minimumFractionDigits = 2
            nf.maximumFractionDigits = 2
            let num = nf.string(from: NSNumber(value: price)) ?? String(format: "%.2f", price)
            let sym = currency.uppercased() == "EUR" ? "€" : "$"
            return sym == "€" ? "\(num)\u{00A0}€" : "$\(num)"
        }
    }
}

/// Motor puro para extraer precio válido y variación porcentual diaria del Market Ticker.
public enum MarketTickerEngine {
    public static func extractQuote(
        instrument: MarketTickerInstrument,
        tickerUsed: String,
        closes: [Double?],
        regularMarketPrice: Double?,
        previousClose: Double?,
        currency: String?,
        now: Date = Date()
    ) -> MarketTickerQuote? {
        let validCloses = closes.compactMap { v -> Double? in
            guard let v, v.isFinite, !v.isNaN, v > 0 else { return nil }
            return v
        }

        let currentPrice: Double
        if let rmp = regularMarketPrice, rmp.isFinite, !rmp.isNaN, rmp > 0 {
            currentPrice = rmp
        } else if let last = validCloses.last {
            currentPrice = last
        } else {
            return nil
        }

        let referenceClose: Double?
        if validCloses.count >= 2 {
            // Si el último cierre de la serie es prácticamente igual al precio actual, comparamos contra el día anterior.
            let last = validCloses[validCloses.count - 1]
            let prev = validCloses[validCloses.count - 2]
            if abs(currentPrice - last) / max(last, 1e-8) < 0.0001 {
                referenceClose = prev
            } else {
                referenceClose = last
            }
        } else if let pc = previousClose, pc.isFinite, !pc.isNaN, pc > 0 {
            referenceClose = pc
        } else {
            referenceClose = nil
        }

        let changePct: Double?
        if let ref = referenceClose, ref > 0 {
            let raw = ((currentPrice - ref) / ref) * 100.0
            changePct = raw.isFinite ? ((raw * 100.0).rounded() / 100.0) : nil
        } else {
            changePct = nil
        }

        let cleanCurr = (currency ?? "").trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        return MarketTickerQuote(
            instrument: instrument,
            tickerUsed: tickerUsed,
            price: currentPrice,
            changePct: changePct,
            currency: cleanCurr.isEmpty ? "USD" : cleanCurr,
            updatedAt: now
        )
    }
}

// MARK: - 2. Objetivo de Patrimonio (My Goal)

public struct PortfolioGoalProgress: Sendable, Equatable {
    public let currentValueEur: Double
    public let targetAmountEur: Double
    /// Porcentaje completado (puede superar `100` si se alcanza/supera la meta; `0` si no está configurada).
    public let progressPct: Double
    /// Ratio acotado `0...1` seguro para barras de progreso.
    public let clampedRatio: Double
    /// Importe restante hasta alcanzar el objetivo (`0` si ya se alcanzó o no está configurado).
    public let remainingEur: Double
    public let isConfigured: Bool
    public let isReached: Bool

    public init(
        currentValueEur: Double,
        targetAmountEur: Double,
        progressPct: Double,
        clampedRatio: Double,
        remainingEur: Double,
        isConfigured: Bool,
        isReached: Bool
    ) {
        self.currentValueEur = currentValueEur
        self.targetAmountEur = targetAmountEur
        self.progressPct = progressPct
        self.clampedRatio = clampedRatio
        self.remainingEur = remainingEur
        self.isConfigured = isConfigured
        self.isReached = isReached
    }
}

public enum PortfolioGoalEngine {
    private static func round2(_ v: Double) -> Double {
        guard v.isFinite else { return 0 }
        return (v * 100.0).rounded() / 100.0
    }

    /// Calcula el progreso hacia una meta patrimonial en EUR evitando siempre divisiones por cero o valores `NaN`.
    public static func computeProgress(
        currentValue: Double?,
        targetAmount: Double
    ) -> PortfolioGoalProgress {
        let safeCurrent: Double = {
            guard let v = currentValue, v.isFinite, !v.isNaN, v > 0 else { return 0 }
            return round2(v)
        }()

        let safeTarget: Double = {
            guard targetAmount.isFinite, !targetAmount.isNaN, targetAmount > 0 else { return 0 }
            return round2(targetAmount)
        }()

        guard safeTarget > 0 else {
            return PortfolioGoalProgress(
                currentValueEur: safeCurrent,
                targetAmountEur: 0,
                progressPct: 0,
                clampedRatio: 0,
                remainingEur: 0,
                isConfigured: false,
                isReached: false
            )
        }

        let rawRatio = safeCurrent / safeTarget
        let pct = round2(rawRatio * 100.0)
        let clamped = min(1.0, max(0.0, rawRatio))
        let remaining = round2(max(0, safeTarget - safeCurrent))

        return PortfolioGoalProgress(
            currentValueEur: safeCurrent,
            targetAmountEur: safeTarget,
            progressPct: pct,
            clampedRatio: clamped,
            remainingEur: remaining,
            isConfigured: true,
            isReached: safeCurrent >= safeTarget
        )
    }
}

// MARK: - 3. Ordenación compacta de Mini-Posiciones en Dashboard

public enum DashboardPositionsSortOption: String, CaseIterable, Identifiable, Sendable {
    case weight = "weight"
    case dailyMove = "dailyMove"
    case returnPct = "returnPct"

    public var id: String { rawValue }

    public func title(lang: ResolvedLanguage) -> String {
        switch self {
        case .weight: return L10n.tr(.dashboardSortWeight, lang: lang)
        case .dailyMove: return L10n.tr(.dashboardSortDaily, lang: lang)
        case .returnPct: return L10n.tr(.dashboardSortReturn, lang: lang)
        }
    }

    public static func sort(
        _ positions: [PosicionAgregada],
        by option: DashboardPositionsSortOption,
        dailyMovePct: (PosicionAgregada) -> Double?
    ) -> [PosicionAgregada] {
        positions.sorted { lhs, rhs in
            switch option {
            case .weight:
                let a = lhs.valorActual ?? lhs.capitalInvertido
                let b = rhs.valorActual ?? rhs.capitalInvertido
                if a == b { return lhs.nombre < rhs.nombre }
                return a > b
            case .dailyMove:
                switch (dailyMovePct(lhs), dailyMovePct(rhs)) {
                case (nil, nil): return lhs.pesoCarteraPct > rhs.pesoCarteraPct
                case (nil, _): return false
                case (_, nil): return true
                case let (a?, b?):
                    if a == b { return lhs.pesoCarteraPct > rhs.pesoCarteraPct }
                    return a > b
                }
            case .returnPct:
                switch (lhs.rentabilidadPct, rhs.rentabilidadPct) {
                case (nil, nil): return lhs.pesoCarteraPct > rhs.pesoCarteraPct
                case (nil, _): return false
                case (_, nil): return true
                case let (a?, b?):
                    if a == b { return lhs.pesoCarteraPct > rhs.pesoCarteraPct }
                    return a > b
                }
            }
        }
    }
}
