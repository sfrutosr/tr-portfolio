import Foundation

// MARK: - 1. Comparativa contra Benchmark (S&P 500 / MSCI World)

public enum BenchmarkOption: String, CaseIterable, Identifiable, Codable, Sendable {
    case none = "NONE"
    case sp500 = "SP500"
    case msciWorld = "MSCI_WORLD"

    public var id: String { rawValue }

    public var titulo: String { titulo(lang: .es) }

    public func titulo(lang: ResolvedLanguage) -> String {
        switch self {
        case .none: return L10n.tr(.benchNone, lang: lang)
        case .sp500: return L10n.tr(.benchSP500, lang: lang)
        case .msciWorld: return L10n.tr(.benchMSCIWorld, lang: lang)
        }
    }

    /// Clave interna en caché `ActivoMapeo` (no colisiona con ISINs del usuario).
    public var cacheSymbol: String? {
        switch self {
        case .none: return nil
        case .sp500: return "__BENCH_SP500__"
        case .msciWorld: return "__BENCH_MSCI_WORLD__"
        }
    }

    /// Tickers candidatos ordenados por preferencia (EUR Xetra primero, respaldo internacional).
    public var candidateTickers: [String] {
        switch self {
        case .none: return []
        case .sp500: return ["SXR8.DE", "CSSPX.MI", "^GSPC"]
        case .msciWorld: return ["EUNL.DE", "IWDA.AS", "URTH"]
        }
    }
}

public struct BenchmarkOverlayPoint: Identifiable, Sendable {
    public let index: Int
    public var id: Int { index }
    /// Variación acumulada del benchmark (%) desde el inicio del rango (`0 %` en el punto 0).
    public let returnPct: Double
    /// Rendimiento equivalente en € sobre el capital base de la cartera (para modo Rendimiento).
    public let equivalentGainEur: Double
    /// Valor equivalente en € normalizado al valor inicial de la cartera (para modo Valor total).
    public let equivalentTotalEur: Double
}

public struct BenchmarkOverlaySeries: Sendable {
    public let option: BenchmarkOption
    public let tickerUsed: String
    public let points: [BenchmarkOverlayPoint]
    public let totalReturnPct: Double
}

public enum BenchmarkEngine {
    private static func round2(_ v: Double) -> Double {
        guard v.isFinite else { return 0 }
        return (v * 100.0).rounded() / 100.0
    }

    private static func priceAtOrBefore(_ sorted: [(String, Double)], dateISO: String) -> Double? {
        guard !sorted.isEmpty else { return nil }
        var lo = 0
        var hi = sorted.count - 1
        var best = -1
        while lo <= hi {
            let mid = (lo + hi) >> 1
            if sorted[mid].0 <= dateISO {
                best = mid
                lo = mid + 1
            } else {
                hi = mid - 1
            }
        }
        return best >= 0 ? sorted[best].1 : sorted.first?.1
    }

    /// Normaliza la serie del benchmark al inicio del rango de la serie principal de cartera (`1S`, `1M`, `YTD`, `1A`, `Todo`).
    /// Devuelve `nil` si el rango es intradía (`1D`), no hay benchmark o faltan datos válidos.
    public static func computeOverlay(
        option: BenchmarkOption,
        benchmarkMapeo: ActivoMapeo?,
        portfolioSeries: PortfolioEvolutionSeries
    ) -> BenchmarkOverlaySeries? {
        guard option != .none,
              !portfolioSeries.isIntraday,
              portfolioSeries.hasHistory,
              portfolioSeries.points.count >= 2,
              let mapeo = benchmarkMapeo else {
            return nil
        }

        let sortedDaily = mapeo.historicoDiario
            .filter { $0.value.isFinite && $0.value > 0 }
            .sorted { $0.key < $1.key }

        guard !sortedDaily.isEmpty,
              let firstDate = portfolioSeries.points.first?.key,
              let baseBenchPrice = priceAtOrBefore(sortedDaily, dateISO: firstDate),
              baseBenchPrice > 0 else {
            return nil
        }

        let capitalBaseForGain = max(portfolioSeries.endInvested ?? 0, portfolioSeries.startValue ?? 0)
        let startPortfolioVal = max(0, portfolioSeries.startValue ?? 0)

        var overlayPoints: [BenchmarkOverlayPoint] = []
        overlayPoints.reserveCapacity(portfolioSeries.points.count)

        for pt in portfolioSeries.points {
            let bPrice = priceAtOrBefore(sortedDaily, dateISO: pt.key) ?? baseBenchPrice
            let relReturn = (bPrice - baseBenchPrice) / baseBenchPrice
            let pct = round2(relReturn * 100.0)
            let eqGain = round2(capitalBaseForGain * relReturn)
            let eqTotal = round2(startPortfolioVal * (1.0 + relReturn))

            overlayPoints.append(
                BenchmarkOverlayPoint(
                    index: pt.index,
                    returnPct: pct,
                    equivalentGainEur: eqGain,
                    equivalentTotalEur: eqTotal
                )
            )
        }

        guard let lastPct = overlayPoints.last?.returnPct, lastPct.isFinite else { return nil }

        return BenchmarkOverlaySeries(
            option: option,
            tickerUsed: mapeo.tickerYahoo,
            points: overlayPoints,
            totalReturnPct: lastPct
        )
    }
}

// MARK: - 2. Detalle Individual por Activo (Gráfico + Historial de Movimientos)

public struct AssetPricePoint: Identifiable, Sendable {
    public let index: Int
    public var id: Int { index }
    public let key: String
    public let tooltipLabel: String
    public let priceEUR: Double
}

public struct AssetPriceSeries: Sendable {
    public let range: HeroChartRange
    public let isIntraday: Bool
    public let points: [AssetPricePoint]
    public let startPrice: Double?
    public let endPrice: Double?
    public let deltaEur: Double?
    public let deltaPct: Double?
    public let note: String
    public let hasHistory: Bool
}

public struct AssetMovementRow: Identifiable, Sendable {
    public let id: String
    public let fechaISO: String
    public let tipo: TipoTransaccion
    public let sharesOriginal: Double
    public let splitFactor: Double
    public let sharesAplicadas: Double
    public let precioUnitario: Double
    public let importeEur: Double
    public let comisionEur: Double
}

public enum AssetDetailEngine {
    private static func round2(_ v: Double) -> Double {
        guard v.isFinite else { return 0 }
        return (v * 100.0).rounded() / 100.0
    }

    private static func shiftISODate(_ isoDate: String, days: Int) -> String {
        let df = DateFormatter()
        df.locale = Locale(identifier: "en_US_POSIX")
        df.timeZone = TimeZone(identifier: "UTC")
        df.dateFormat = "yyyy-MM-dd"
        guard let dt = df.date(from: isoDate),
              let shifted = Calendar(identifier: .gregorian).date(byAdding: .day, value: days, to: dt) else {
            return isoDate
        }
        return df.string(from: shifted)
    }

    /// Construye la serie individual de precios en EUR de un activo para el rango seleccionado.
    public static func computePriceSeries(
        mapeo: ActivoMapeo?,
        range: HeroChartRange,
        lang: ResolvedLanguage = .es
    ) -> AssetPriceSeries {
        let empty = AssetPriceSeries(
            range: range,
            isIntraday: range.isIntraday,
            points: [],
            startPrice: nil,
            endPrice: nil,
            deltaEur: nil,
            deltaPct: nil,
            note: L10n.tr(.assetSeriesNoHistory, lang: lang),
            hasHistory: false
        )

        guard let mapeo else { return empty }

        let dailySorted = mapeo.historicoDiario
            .filter { $0.value.isFinite && $0.value > 0 }
            .sorted { $0.key < $1.key }

        if range == .oneDay {
            let intraSorted = mapeo.historicoIntradia
                .filter { $0.value.isFinite && $0.value > 0 }
                .sorted { $0.key < $1.key }

            if intraSorted.count >= 2 {
                let dayLabel = TRFormatters.formatISODate(mapeo.fechaIntradia ?? mapeo.fechaCierre, lang: lang)
                let pts: [AssetPricePoint] = intraSorted.enumerated().map { idx, item in
                    AssetPricePoint(
                        index: idx,
                        key: item.key,
                        tooltipLabel: "\(dayLabel) · \(item.key)",
                        priceEUR: item.value
                    )
                }
                let startP = pts.first!.priceEUR
                let endP = pts.last!.priceEUR
                let delta = round2(endP - startP)
                let pct = startP > 0 ? round2((delta / startP) * 100.0) : nil
                return AssetPriceSeries(
                    range: range, isIntraday: true, points: pts,
                    startPrice: startP, endPrice: endP, deltaEur: delta, deltaPct: pct,
                    note: L10n.format(.seriesIntradayNoteFmt, arguments: [dayLabel, intraSorted.first!.key, intraSorted.last!.key], lang: lang),
                    hasHistory: true
                )
            }

            // Fallback a últimos 2 cierres diarios si no hay intradía
            if dailySorted.count >= 2 {
                let prev = dailySorted[dailySorted.count - 2]
                let last = dailySorted[dailySorted.count - 1]
                let pts = [
                    AssetPricePoint(index: 0, key: prev.key, tooltipLabel: TRFormatters.formatISODate(prev.key, lang: lang), priceEUR: prev.value),
                    AssetPricePoint(index: 1, key: last.key, tooltipLabel: TRFormatters.formatISODate(last.key, lang: lang), priceEUR: last.value)
                ]
                let delta = round2(last.value - prev.value)
                let pct = prev.value > 0 ? round2((delta / prev.value) * 100.0) : nil
                return AssetPriceSeries(
                    range: range, isIntraday: true, points: pts,
                    startPrice: prev.value, endPrice: last.value, deltaEur: delta, deltaPct: pct,
                    note: L10n.format(.assetSeriesNoIntradayFmt, arguments: [TRFormatters.formatISODate(last.key, lang: lang)], lang: lang),
                    hasHistory: true
                )
            }
            return empty
        }

        guard !dailySorted.isEmpty else { return empty }

        let latestDate = dailySorted.last!.key
        let startCutoff: String
        switch range {
        case .oneWeek: startCutoff = shiftISODate(latestDate, days: -7)
        case .oneMonth: startCutoff = shiftISODate(latestDate, days: -30)
        case .ytd: startCutoff = "\(latestDate.prefix(4))-01-01"
        case .oneYear: startCutoff = shiftISODate(latestDate, days: -365)
        case .all, .oneDay: startCutoff = dailySorted.first!.key
        }

        var filtered = dailySorted.filter { $0.key >= startCutoff }
        if filtered.isEmpty { filtered = [dailySorted.last!] }
        if filtered.count == 1 { filtered.append(filtered[0]) }

        let pts: [AssetPricePoint] = filtered.enumerated().map { idx, item in
            AssetPricePoint(
                index: idx,
                key: item.key,
                tooltipLabel: TRFormatters.formatISODate(item.key, lang: lang),
                priceEUR: item.value
            )
        }

        let startP = pts.first!.priceEUR
        let endP = pts.last!.priceEUR
        let delta = round2(endP - startP)
        let pct = startP > 0 ? round2((delta / startP) * 100.0) : nil

        return AssetPriceSeries(
            range: range,
            isIntraday: false,
            points: pts,
            startPrice: startP,
            endPrice: endP,
            deltaEur: delta,
            deltaPct: pct,
            note: "\(TRFormatters.formatISODate(filtered.first?.key, lang: lang)) – \(TRFormatters.formatISODate(filtered.last?.key, lang: lang))",
            hasHistory: true
        )
    }

    /// Historial ordenado (más reciente primero) de movimientos de un activo con splits aplicados.
    public static func computeMovements(
        transacciones: [TxSnapshot],
        simbolo: String,
        splits: [SplitEvento]
    ) -> [AssetMovementRow] {
        let target = simbolo.uppercased()
        let normalized = PortfolioEngine.normalizeTransactionsForCalculation(
            transacciones,
            splitsBySymbol: [target: splits]
        )
        let matching = normalized
            .filter { $0.simbolo == target }
            .sorted { a, b in
                if a.fechaISO != b.fechaISO { return a.fechaISO > b.fechaISO }
                return a.fecha > b.fecha
            }

        return matching.enumerated().map { idx, tx in
            let factor = PortfolioEngine.splitFactorAplicable(
                fechaOperacionISO: tx.fechaISO,
                tipo: tx.tipo,
                splits: splits
            )
            let adjShares = tx.shares * factor
            let signedShares = tx.tipo.afectaParticipaciones
                ? (tx.tipo.esEntradaParticipaciones ? adjShares : -adjShares)
                : 0
            let unitPrice = tx.price > 0
                ? tx.price / factor
                : (adjShares > 1e-8 ? tx.amount / adjShares : 0)

            return AssetMovementRow(
                id: "mov-\(idx)-\(tx.fechaISO)-\(tx.tipo.rawValue)",
                fechaISO: tx.fechaISO,
                tipo: tx.tipo,
                sharesOriginal: tx.shares,
                splitFactor: factor,
                sharesAplicadas: signedShares,
                precioUnitario: unitPrice,
                importeEur: tx.amount,
                comisionEur: tx.fee
            )
        }
    }
}

// MARK: - 3. Política de Auto-Refresh al Abrir

public enum AutoRefreshPolicy {
    /// Determina si la app debe lanzar una actualización discreta en segundo plano al abrir:
    /// cierto si hay activos cacheados y la última actualización tiene más de `thresholdHours` horas
    /// o pertenece a un día natural anterior.
    public static func shouldAutoRefresh(
        lastUpdated: Date?,
        hasCachedAssets: Bool,
        now: Date = Date(),
        thresholdHours: Double = 4.0,
        calendar: Calendar = .current
    ) -> Bool {
        guard hasCachedAssets else { return false }
        guard let lastUpdated else { return true }
        if !calendar.isDate(lastUpdated, inSameDayAs: now) {
            return true
        }
        return now.timeIntervalSince(lastUpdated) >= (thresholdHours * 3600.0)
    }
}
