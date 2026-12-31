import Foundation

/// Selectores de rango estilo Trade Republic para el gráfico principal.
public enum HeroChartRange: String, CaseIterable, Identifiable, Codable, Sendable {
    case oneDay = "1D"
    case oneWeek = "1S"
    case oneMonth = "1M"
    case ytd = "YTD"
    case oneYear = "1A"
    case all = "ALL"

    public var id: String { rawValue }

    public var pillLabel: String { pillLabel(lang: .es) }

    public func pillLabel(lang: ResolvedLanguage) -> String {
        self == .all ? L10n.tr(.rangeAllPill, lang: lang) : rawValue
    }

    public var descripcion: String { descripcion(lang: .es) }

    public func descripcion(lang: ResolvedLanguage) -> String {
        switch self {
        case .oneDay: return L10n.tr(.range1DDesc, lang: lang)
        case .oneWeek: return L10n.tr(.range1SDesc, lang: lang)
        case .oneMonth: return L10n.tr(.range1MDesc, lang: lang)
        case .ytd: return L10n.tr(.rangeYTDDesc, lang: lang)
        case .oneYear: return L10n.tr(.range1ADesc, lang: lang)
        case .all: return L10n.tr(.rangeAllDesc, lang: lang)
        }
    }

    public var isIntraday: Bool {
        self == .oneDay
    }
}

/// Modo visual del gráfico principal (estilo Trade Republic vs valor total + invertido).
public enum HeroChartMode: String, CaseIterable, Identifiable, Codable, Sendable {
    case rendimiento = "performance"
    case valorTotal = "value"

    public var id: String { rawValue }

    public var titulo: String { titulo(lang: .es) }

    public func titulo(lang: ResolvedLanguage) -> String {
        switch self {
        case .rendimiento: return L10n.tr(.chartModePerformance, lang: lang)
        case .valorTotal: return L10n.tr(.chartModeTotalValue, lang: lang)
        }
    }
}

/// Punto individual de la serie temporal de evolución de la cartera.
public struct PortfolioChartPoint: Identifiable, Sendable {
    public let index: Int
    public var id: Int { index }
    public let key: String
    public let label: String
    public let tooltipLabel: String
    public let valorCartera: Double
    public let capitalInvertido: Double
    public let gananciaAcumulada: Double
    public let gananciaPeriodo: Double
}

/// Serie temporal calculada para el gráfico principal y la métrica dinámica del rango.
public struct PortfolioEvolutionSeries: Sendable {
    public let range: HeroChartRange
    public let isIntraday: Bool
    public let points: [PortfolioChartPoint]
    public let startValue: Double?
    public let endValue: Double?
    public let startInvested: Double?
    public let endInvested: Double?
    /// Ganancia/pérdida real del periodo descontando aportaciones DCA (`beneficioFinal - beneficioInicial`).
    public let deltaEur: Double?
    /// Porcentaje del periodo (`deltaEur / capitalInvertidoFinal` en rangos diarios; `deltaEur / startValue` en `1D`).
    public let deltaPct: Double?
    public let note: String
    public let hasHistory: Bool
}

/// Motor de series temporales día a día (`1S`, `1M`, `YTD`, `1A`, `Todo`) e intradía (`1D`).
public enum PortfolioTimeSeriesEngine {
    private static let eps = 1e-8

    private static let monthsES = ["Ene", "Feb", "Mar", "Abr", "May", "Jun", "Jul", "Ago", "Sep", "Oct", "Nov", "Dic"]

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

    private static func shortDateLabel(_ isoDate: String, includeYear: Bool) -> String {
        let parts = isoDate.split(separator: "-")
        guard parts.count == 3, let m = Int(parts[1]), m >= 1, m <= 12, let d = Int(parts[2]) else {
            return isoDate
        }
        let mName = monthsES[m - 1]
        return includeYear ? "\(d) \(mName) \(parts[0].suffix(2))" : "\(d) \(mName)"
    }

    private static func priceAtOrBefore(_ sorted: [(String, Double)], key: String) -> Double? {
        guard !sorted.isEmpty else { return nil }
        var lo = 0
        var hi = sorted.count - 1
        var best = -1
        while lo <= hi {
            let mid = (lo + hi) >> 1
            if sorted[mid].0 <= key {
                best = mid
                lo = mid + 1
            } else {
                hi = mid - 1
            }
        }
        return best >= 0 ? sorted[best].1 : nil
    }

    private static func priceStrictlyBefore(_ sorted: [(String, Double)], key: String) -> Double? {
        guard !sorted.isEmpty else { return nil }
        var lo = 0
        var hi = sorted.count - 1
        var best = -1
        while lo <= hi {
            let mid = (lo + hi) >> 1
            if sorted[mid].0 < key {
                best = mid
                lo = mid + 1
            } else {
                hi = mid - 1
            }
        }
        return best >= 0 ? sorted[best].1 : nil
    }

    /// Calcula la serie temporal completa de valor de cartera, capital invertido y rendimiento neto del periodo.
    public static func computeSeries(
        transacciones: [TxSnapshot],
        range: HeroChartRange,
        mapeos: [ActivoMapeo],
        ajustesPorSimbolo: [String: (modo: ModoAjusteCoste, importeEur: Double)] = [:],
        incluirPerksComoInvertido: Bool = false,
        lang: ResolvedLanguage = .es
    ) -> PortfolioEvolutionSeries {
        let empty = PortfolioEvolutionSeries(
            range: range,
            isIntraday: range.isIntraday,
            points: [],
            startValue: nil,
            endValue: nil,
            startInvested: nil,
            endInvested: nil,
            deltaEur: nil,
            deltaPct: nil,
            note: L10n.tr(.seriesInsufficientHistory, lang: lang),
            hasHistory: false
        )

        let mapeoDict = Dictionary(uniqueKeysWithValues: mapeos.map { ($0.simbolo.uppercased(), $0) })
        let splitsBySym = mapeoDict.mapValues(\.splits)
        let normalizedTxs = PortfolioEngine.normalizeTransactionsForCalculation(transacciones, splitsBySymbol: splitsBySym)

        struct Event {
            let isoDate: String
            let date: Date
            let symbol: String
            let isIn: Bool
            let adjustedShares: Double
            let effectiveAmount: Double
            let execPrice: Double
        }

        // Precalcular transferencias con amount == 0
        var emptyTransferShares: [String: Double] = [:]
        var allSymbols = Set<String>()
        for tx in normalizedTxs where tx.tipo.afectaParticipaciones && tx.shares > eps {
            allSymbols.insert(tx.simbolo)
            if (tx.tipo == .buy || tx.tipo == .transferIn) && tx.amount == 0 {
                let splits = mapeoDict[tx.simbolo]?.splits ?? []
                let f = PortfolioEngine.splitFactorAplicable(fechaOperacionISO: tx.fechaISO, tipo: tx.tipo, splits: splits)
                emptyTransferShares[tx.simbolo, default: 0] += tx.shares * f
            }
        }

        var events: [Event] = []
        for tx in normalizedTxs where tx.tipo.afectaParticipaciones && tx.shares > eps {
            let sym = tx.simbolo
            let splits = mapeoDict[sym]?.splits ?? []
            let factor = PortfolioEngine.splitFactorAplicable(fechaOperacionISO: tx.fechaISO, tipo: tx.tipo, splits: splits)
            let adjShares = tx.shares * factor
            let baseUnitPrice = tx.price > 0
                ? tx.price / factor
                : (adjShares > eps ? tx.amount / adjShares : 0)

            var effAmount = 0.0
            if tx.tipo == .buy || tx.tipo == .transferIn {
                let isEmptyTransfer = tx.amount == 0 && adjShares > eps
                let adj = ajustesPorSimbolo[sym]
                if isEmptyTransfer, let adj, adj.modo == .soloTransferencia {
                    let totalTr = emptyTransferShares[sym] ?? adjShares
                    effAmount = adj.importeEur * (totalTr > eps ? adjShares / totalTr : 1.0)
                } else if isEmptyTransfer && baseUnitPrice > 0 {
                    effAmount = adjShares * baseUnitPrice
                } else {
                    effAmount = tx.amount
                }
            } else if tx.tipo == .benefitsSaveback || tx.tipo == .stockperk {
                let perkVal = tx.amount > 0 ? tx.amount : (baseUnitPrice > 0 ? adjShares * baseUnitPrice : 0)
                effAmount = incluirPerksComoInvertido ? perkVal : 0
            }

            events.append(
                Event(
                    isoDate: tx.fechaISO,
                    date: tx.fecha,
                    symbol: sym,
                    isIn: tx.tipo.esEntradaParticipaciones,
                    adjustedShares: adjShares,
                    effectiveAmount: effAmount,
                    execPrice: baseUnitPrice > 0 ? baseUnitPrice : (adjShares > eps ? effAmount / adjShares : 0)
                )
            )
        }

        guard !events.isEmpty else { return empty }

        events.sort { a, b in
            if a.isoDate != b.isoDate { return a.isoDate < b.isoDate }
            if a.isIn != b.isIn { return a.isIn }
            return a.date < b.date
        }

        // Ledger FIFO reutilizable
        struct Lot { var shares: Double; var cost: Double }
        struct SymState {
            var lots: [Lot] = []
            var shares: Double = 0
            var costBasis: Double = 0
            var lastExecPrice: Double = 0
        }

        func applyEvent(_ ev: Event, to ledger: inout [String: SymState]) {
            var st = ledger[ev.symbol] ?? SymState()
            if ev.execPrice > 0 { st.lastExecPrice = ev.execPrice }
            if ev.isIn {
                st.lots.append(Lot(shares: ev.adjustedShares, cost: max(0, ev.effectiveAmount)))
            } else {
                var rem = min(ev.adjustedShares, st.shares)
                while rem > eps && !st.lots.isEmpty {
                    if st.lots[0].shares <= rem + eps {
                        rem = max(0, rem - st.lots[0].shares)
                        st.lots.removeFirst()
                    } else {
                        let ratio = rem / st.lots[0].shares
                        st.lots[0].shares -= rem
                        st.lots[0].cost -= st.lots[0].cost * ratio
                        rem = 0
                    }
                }
            }
            let totalSh = st.lots.reduce(0.0) { $0 + $1.shares }
            let totalCost = st.lots.reduce(0.0) { $0 + $1.cost }
            if totalSh <= eps {
                st.lots = []
                st.shares = 0
                st.costBasis = 0
            } else {
                st.shares = totalSh
                st.costBasis = max(0, totalCost)
            }
            ledger[ev.symbol] = st
        }

        var finalLedger: [String: SymState] = [:]
        for ev in events { applyEvent(ev, to: &finalLedger) }

        func adjustedOpenCost(for sym: String, state st: SymState) -> Double {
            guard st.shares > eps else { return 0 }
            if let adj = ajustesPorSimbolo[sym], adj.modo == .capitalTotal {
                if let finalSt = finalLedger[sym], finalSt.shares > eps {
                    if abs(st.shares - finalSt.shares) <= eps { return adj.importeEur }
                    if finalSt.costBasis > eps {
                        return st.costBasis * (adj.importeEur / finalSt.costBasis)
                    }
                    return adj.importeEur * (st.shares / finalSt.shares)
                }
                return adj.importeEur
            }
            return st.costBasis
        }

        // Preparar series ordenadas de precios por símbolo
        var dailySortedBySym: [String: [(String, Double)]] = [:]
        var intraSortedBySym: [String: [(String, Double)]] = [:]
        for sym in allSymbols {
            if let m = mapeoDict[sym] {
                dailySortedBySym[sym] = m.historicoDiario
                    .filter { $0.value.isFinite && $0.value > 0 }
                    .sorted { $0.key < $1.key }
                intraSortedBySym[sym] = m.historicoIntradia
                    .filter { $0.value.isFinite && $0.value > 0 }
                    .sorted { $0.key < $1.key }
            }
        }

        // MARK: - Modo 1D (Intradía)
        if range == .oneDay {
            let openSymbols = finalLedger.compactMap { $0.value.shares > eps ? $0.key : nil }
            guard !openSymbols.isEmpty else {
                return PortfolioEvolutionSeries(
                    range: range, isIntraday: true, points: [],
                    startValue: nil, endValue: nil, startInvested: nil, endInvested: nil,
                    deltaEur: nil, deltaPct: nil,
                    note: L10n.tr(.seriesNoOpenPositions1D, lang: lang),
                    hasHistory: false
                )
            }

            let totalInvested = openSymbols.reduce(0.0) { acc, sym in
                acc + adjustedOpenCost(for: sym, state: finalLedger[sym]!)
            }

            var targetDay: String?
            for sym in openSymbols {
                if let m = mapeoDict[sym], let day = m.fechaIntradia, !(intraSortedBySym[sym]?.isEmpty ?? true) {
                    if targetDay == nil || day > targetDay! { targetDay = day }
                }
            }

            var timeSet = Set<String>()
            var activeIntradayCount = 0
            if let targetDay {
                for sym in openSymbols {
                    if mapeoDict[sym]?.fechaIntradia == targetDay, let entries = intraSortedBySym[sym], !entries.isEmpty {
                        activeIntradayCount += 1
                        entries.forEach { timeSet.insert($0.0) }
                    }
                }
            }

            let sortedTimes = timeSet.sorted()

            // Fallback seguro si no hay velas intradía (sin NaN)
            if sortedTimes.count < 2 {
                var totalNow = 0.0
                var totalPrev = 0.0
                var latestDay: String?
                for sym in openSymbols {
                    let st = finalLedger[sym]!
                    let m = mapeoDict[sym]
                    let daily = dailySortedBySym[sym] ?? []
                    let curP = m?.precioEfectivo ?? daily.last?.1 ?? st.lastExecPrice
                    let prevP = (m?.precioManual != nil) ? curP : (daily.count >= 2 ? daily[daily.count - 2].1 : curP)
                    if let dLast = daily.last?.0, (latestDay == nil || dLast > latestDay!) { latestDay = dLast }
                    totalNow += round2(st.shares * curP)
                    totalPrev += round2(st.shares * prevP)
                }
                let dayText = TRFormatters.formatISODate(latestDay, lang: lang)
                let inv = round2(totalInvested)
                let v0 = round2(totalPrev)
                let v1 = round2(totalNow)
                let delta = round2(v1 - v0)
                let pct: Double? = v0 > eps ? round2((delta / v0) * 100.0) : nil
                let pts = [
                    PortfolioChartPoint(index: 0, key: "open", label: L10n.tr(.seriesOpeningLabel, lang: lang), tooltipLabel: L10n.format(.seriesPrevCloseTooltipFmt, arguments: [dayText], lang: lang), valorCartera: v0, capitalInvertido: inv, gananciaAcumulada: round2(v0 - inv), gananciaPeriodo: 0),
                    PortfolioChartPoint(index: 1, key: "close", label: L10n.tr(.seriesCurrentLabel, lang: lang), tooltipLabel: L10n.format(.seriesLastCloseTooltipFmt, arguments: [dayText], lang: lang), valorCartera: v1, capitalInvertido: inv, gananciaAcumulada: round2(v1 - inv), gananciaPeriodo: delta)
                ]
                return PortfolioEvolutionSeries(
                    range: range, isIntraday: true, points: pts,
                    startValue: v0, endValue: v1, startInvested: inv, endInvested: inv,
                    deltaEur: delta, deltaPct: pct,
                    note: L10n.format(.seriesNoIntradayNoteFmt, arguments: [dayText], lang: lang),
                    hasHistory: true
                )
            }

            let dayFormatted = TRFormatters.formatISODate(targetDay, lang: lang)
            let inv = round2(totalInvested)
            var rawPoints: [(hhmm: String, val: Double)] = []
            for hhmm in sortedTimes {
                var sum = 0.0
                for sym in openSymbols {
                    let st = finalLedger[sym]!
                    let m = mapeoDict[sym]
                    let daily = dailySortedBySym[sym] ?? []
                    let intra = intraSortedBySym[sym] ?? []
                    let p: Double
                    if let manual = m?.precioManual, manual.isFinite, manual > 0 {
                        p = manual
                    } else if m?.fechaIntradia == targetDay && !intra.isEmpty {
                        p = priceAtOrBefore(intra, key: hhmm)
                            ?? priceStrictlyBefore(daily, key: targetDay!)
                            ?? intra.first!.1
                    } else {
                        p = m?.precioEfectivo ?? daily.last?.1 ?? st.lastExecPrice
                    }
                    if p.isFinite && p > 0 {
                        sum += st.shares * p
                    }
                }
                rawPoints.append((hhmm, round2(sum)))
            }

            let startVal = rawPoints.first!.val
            let pts: [PortfolioChartPoint] = rawPoints.enumerated().map { idx, item in
                PortfolioChartPoint(
                    index: idx,
                    key: item.hhmm,
                    label: item.hhmm,
                    tooltipLabel: "\(dayFormatted) · \(item.hhmm)",
                    valorCartera: item.val,
                    capitalInvertido: inv,
                    gananciaAcumulada: round2(item.val - inv),
                    gananciaPeriodo: round2(item.val - startVal)
                )
            }

            let endVal = pts.last!.valorCartera
            let delta = pts.last!.gananciaPeriodo
            let pct: Double? = startVal > eps ? round2((delta / startVal) * 100.0) : nil
            let closedCount = openSymbols.count - activeIntradayCount
            let note = closedCount > 0
                ? L10n.format(.seriesIntradayClosedNoteFmt, arguments: [dayFormatted, sortedTimes.first!, sortedTimes.last!, closedCount], lang: lang)
                : L10n.format(.seriesIntradayNoteFmt, arguments: [dayFormatted, sortedTimes.first!, sortedTimes.last!], lang: lang)

            return PortfolioEvolutionSeries(
                range: range, isIntraday: true, points: pts,
                startValue: startVal, endValue: endVal, startInvested: inv, endInvested: inv,
                deltaEur: delta, deltaPct: pct, note: note, hasHistory: true
            )
        }

        // MARK: - Modos Diarios (1S, 1M, YTD, 1A, ALL)
        let firstTxDate = events.first!.isoDate
        var latestDate = events.last!.isoDate
        var dateSet = Set<String>(events.map(\.isoDate))

        for sym in allSymbols {
            for (d, _) in dailySortedBySym[sym] ?? [] {
                dateSet.insert(d)
                if d > latestDate { latestDate = d }
            }
            if let fc = mapeoDict[sym]?.fechaCierre, fc > latestDate {
                latestDate = fc
            }
        }
        dateSet.insert(latestDate)

        let rangeStartDate: String
        switch range {
        case .oneWeek: rangeStartDate = shiftISODate(latestDate, days: -7)
        case .oneMonth: rangeStartDate = shiftISODate(latestDate, days: -30)
        case .ytd: rangeStartDate = "\(latestDate.prefix(4))-01-01"
        case .oneYear: rangeStartDate = shiftISODate(latestDate, days: -365)
        case .all, .oneDay: rangeStartDate = firstTxDate
        }

        let startsFromZero = (range == .all || rangeStartDate < firstTxDate)
        let effectiveStart = max(firstTxDate, rangeStartDate)
        let timeline = dateSet.filter { $0 >= effectiveStart && $0 <= latestDate }.sorted()
        guard !timeline.isEmpty else { return empty }

        var ledger: [String: SymState] = [:]
        var evIdx = 0
        while evIdx < events.count && events[evIdx].isoDate < effectiveStart {
            applyEvent(events[evIdx], to: &ledger)
            evIdx += 1
        }

        let includeYear = (range == .all || range == .oneYear)
        var rawDaily: [(date: String, val: Double, inv: Double)] = []
        rawDaily.reserveCapacity(timeline.count)

        for (i, d) in timeline.enumerated() {
            let isLast = (i == timeline.count - 1)
            while evIdx < events.count && events[evIdx].isoDate <= d {
                applyEvent(events[evIdx], to: &ledger)
                evIdx += 1
            }

            var totalVal = 0.0
            var totalInv = 0.0
            for (sym, st) in ledger where st.shares > eps {
                let m = mapeoDict[sym]
                let daily = dailySortedBySym[sym] ?? []
                let p: Double
                if isLast, let cur = m?.precioEfectivo {
                    p = cur
                } else if !daily.isEmpty {
                    p = priceAtOrBefore(daily, key: d) ?? (st.lastExecPrice > 0 ? st.lastExecPrice : daily.first!.1)
                } else if let cur = m?.precioEfectivo {
                    p = cur
                } else {
                    p = st.lastExecPrice
                }

                if p.isFinite && p > 0 {
                    totalVal += isLast ? round2(st.shares * p) : (st.shares * p)
                }
                totalInv += adjustedOpenCost(for: sym, state: st)
            }
            rawDaily.append((d, round2(totalVal), round2(totalInv)))
        }

        if rawDaily.count == 1 {
            rawDaily.append(rawDaily[0])
        }

        let startGain = startsFromZero ? 0.0 : round2(rawDaily[0].val - rawDaily[0].inv)
        let pts: [PortfolioChartPoint] = rawDaily.enumerated().map { idx, row in
            let accGain = round2(row.val - row.inv)
            let pGain = round2(accGain - startGain)
            return PortfolioChartPoint(
                index: idx,
                key: row.date,
                label: shortDateLabel(row.date, includeYear: includeYear),
                tooltipLabel: TRFormatters.formatISODate(row.date, lang: lang),
                valorCartera: row.val,
                capitalInvertido: row.inv,
                gananciaAcumulada: accGain,
                gananciaPeriodo: pGain
            )
        }

        let firstPt = pts.first!
        let lastPt = pts.last!
        let deltaEur = lastPt.gananciaPeriodo
        let deltaPct: Double? = lastPt.capitalInvertido > eps ? round2((deltaEur / lastPt.capitalInvertido) * 100.0) : nil

        return PortfolioEvolutionSeries(
            range: range,
            isIntraday: false,
            points: pts,
            startValue: firstPt.valorCartera,
            endValue: lastPt.valorCartera,
            startInvested: firstPt.capitalInvertido,
            endInvested: lastPt.capitalInvertido,
            deltaEur: deltaEur,
            deltaPct: deltaPct,
            note: "\(TRFormatters.formatISODate(timeline.first, lang: lang)) – \(TRFormatters.formatISODate(timeline.last, lang: lang))",
            hasHistory: true
        )
    }
}
