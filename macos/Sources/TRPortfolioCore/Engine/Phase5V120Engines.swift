import Foundation

// MARK: - 1. Rentabilidad Ponderada por Tiempo (TWR / Time-Weighted Return)

/// Resultado del cálculo de rentabilidad ponderada por tiempo (`TWR`).
public struct TWRResult: Sendable, Equatable {
    /// Rentabilidad acumulada ponderada por tiempo en porcentaje (ej. `+14.25`).
    public let cumulativePct: Double?
    /// Rentabilidad anualizada equivalente en porcentaje (solo si hay >= 30 días de histórico).
    public let annualizedPct: Double?
    /// Número de subperiodos válidos encadenados.
    public let subperiods: Int
    /// Días naturales entre la primera operación y la última valoración.
    public let spanDays: Int
    /// Motivo diagnóstico (`ok`, `no_market_value`, `no_transactions`, `insufficient_data`).
    public let reason: String

    public init(
        cumulativePct: Double?,
        annualizedPct: Double?,
        subperiods: Int,
        spanDays: Int,
        reason: String
    ) {
        self.cumulativePct = cumulativePct
        self.annualizedPct = annualizedPct
        self.subperiods = subperiods
        self.spanDays = spanDays
        self.reason = reason
    }
}

/// Calculadora de **TWR (Time-Weighted Return)** que encadena los subperiodos entre flujos externos
/// de caja (`BUY`, `SELL`, `transferIn`, `transferOut`, y opcionalmente `BENEFITS_SAVEBACK`/`STOCKPERK`),
/// eliminando la distorsión del calendario e importe de las aportaciones DCA.
public enum TWRCalculator {
    private static let eps = 1e-8

    private static func round2(_ v: Double) -> Double {
        guard v.isFinite else { return 0 }
        return (v * 100.0).rounded() / 100.0
    }

    private static func parseISODate(_ iso: String) -> Date? {
        let df = DateFormatter()
        df.locale = Locale(identifier: "en_US_POSIX")
        df.timeZone = TimeZone(identifier: "UTC")
        df.dateFormat = "yyyy-MM-dd"
        return df.date(from: iso)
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

    /// Calcula el TWR encadenando los subperiodos diarios entre flujos de caja externos.
    public static func computePortfolioTWR(
        transacciones: [TxSnapshot],
        mapeosPorSimbolo: [String: PortfolioEngine.MapeoValoracion],
        ajustesPorSimbolo: [String: (modo: ModoAjusteCoste, importeEur: Double)] = [:],
        incluirPerksComoInvertido: Bool = false
    ) -> TWRResult {
        let normalized = PortfolioEngine.normalizeTransactionsForCalculation(
            transacciones,
            splitsBySymbol: mapeosPorSimbolo.mapValues(\.splits)
        )
        let relevant = normalized
            .filter { $0.tipo.afectaParticipaciones || $0.tipo == .dividend }
            .sorted { lhs, rhs in
                if lhs.fechaISO != rhs.fechaISO { return lhs.fechaISO < rhs.fechaISO }
                if lhs.tipo.esEntradaParticipaciones != rhs.tipo.esEntradaParticipaciones {
                    return lhs.tipo.esEntradaParticipaciones
                }
                return lhs.fecha < rhs.fecha
            }

        guard !relevant.isEmpty else {
            return TWRResult(cumulativePct: nil, annualizedPct: nil, subperiods: 0, spanDays: 0, reason: "no_transactions")
        }

        // Precalcular transferencias sin importe para ajustes soloTransferencia
        var emptyTransferShares: [String: Double] = [:]
        var allSymbols = Set<String>()
        for tx in relevant where tx.tipo.afectaParticipaciones && tx.shares > eps {
            allSymbols.insert(tx.simbolo)
            if (tx.tipo == .buy || tx.tipo == .transferIn) && tx.amount == 0 {
                let splits = mapeosPorSimbolo[tx.simbolo]?.splits ?? []
                let f = PortfolioEngine.splitFactorAplicable(fechaOperacionISO: tx.fechaISO, tipo: tx.tipo, splits: splits)
                emptyTransferShares[tx.simbolo, default: 0] += tx.shares * f
            }
        }

        guard !allSymbols.isEmpty else {
            return TWRResult(cumulativePct: nil, annualizedPct: nil, subperiods: 0, spanDays: 0, reason: "no_transactions")
        }

        // Preparar históricos diarios ordenados y verificar que exista al menos un precio de mercado
        var dailySortedBySym: [String: [(String, Double)]] = [:]
        var hasAnyMarketPrice = false
        var latestDate = relevant.last!.fechaISO
        var dateSet = Set<String>(relevant.map(\.fechaISO))

        for sym in allSymbols {
            if let m = mapeosPorSimbolo[sym] {
                let sortedDaily = m.historicoDiario
                    .filter { $0.value.isFinite && $0.value > 0 }
                    .sorted { $0.key < $1.key }
                dailySortedBySym[sym] = sortedDaily
                if let p = m.precio, p.isFinite, p > 0 {
                    hasAnyMarketPrice = true
                }
                if !sortedDaily.isEmpty {
                    hasAnyMarketPrice = true
                }
                for (d, _) in sortedDaily {
                    dateSet.insert(d)
                    if d > latestDate { latestDate = d }
                }
                if let fc = m.fechaCierre, fc > latestDate {
                    latestDate = fc
                }
            }
        }

        guard hasAnyMarketPrice else {
            return TWRResult(cumulativePct: nil, annualizedPct: nil, subperiods: 0, spanDays: 0, reason: "no_market_value")
        }

        let firstDate = relevant.first!.fechaISO
        dateSet.insert(latestDate)
        let timeline = dateSet.filter { $0 >= firstDate && $0 <= latestDate }.sorted()
        guard !timeline.isEmpty else {
            return TWRResult(cumulativePct: nil, annualizedPct: nil, subperiods: 0, spanDays: 0, reason: "insufficient_data")
        }

        // Agrupar transacciones por fecha ISO
        var txByDate: [String: [TxSnapshot]] = [:]
        for tx in relevant {
            txByDate[tx.fechaISO, default: []].append(tx)
        }

        var sharesBySym: [String: Double] = [:]
        var lastExecPriceBySym: [String: Double] = [:]

        func valuation(of holdings: [String: Double], on isoDate: String, isLast: Bool) -> Double {
            var total = 0.0
            for (sym, sh) in holdings where sh > eps {
                let m = mapeosPorSimbolo[sym]
                let daily = dailySortedBySym[sym] ?? []
                let p: Double
                if isLast, let cur = m?.precio, cur.isFinite, cur > 0 {
                    p = cur
                } else if !daily.isEmpty {
                    p = priceAtOrBefore(daily, key: isoDate)
                        ?? (lastExecPriceBySym[sym] ?? daily.first!.1)
                } else if let cur = m?.precio, cur.isFinite, cur > 0 {
                    p = cur
                } else {
                    p = lastExecPriceBySym[sym] ?? 0
                }
                if p.isFinite && p > 0 {
                    total += sh * p
                }
            }
            return total
        }

        var cumulativeFactor = 1.0
        var prevEndValue = 0.0
        var subperiods = 0

        for (idx, d) in timeline.enumerated() {
            let isLast = (idx == timeline.count - 1)
            let dayTxs = txByDate[d] ?? []

            // 1. Valoración previa a los flujos externos del día (con las participaciones del día anterior)
            let preValue = valuation(of: sharesBySym, on: d, isLast: isLast)

            // 2. Separar dividendos y perks gratuitos (que cuentan como retorno interno del subperiodo)
            var dividendsOnDay = 0.0
            var freePerkValueOnDay = 0.0
            var initialEntryCost = 0.0

            // Guardar snapshot de precios de ejecución antes de actualizar
            for tx in dayTxs {
                let sym = tx.simbolo
                let splits = mapeosPorSimbolo[sym]?.splits ?? []
                let f = PortfolioEngine.splitFactorAplicable(fechaOperacionISO: tx.fechaISO, tipo: tx.tipo, splits: splits)
                let adjShares = tx.shares * f
                let unitPrice = tx.price > 0
                    ? tx.price / f
                    : (adjShares > eps ? tx.amount / adjShares : 0)

                switch tx.tipo {
                case .dividend:
                    dividendsOnDay += tx.amount

                case .buy, .transferIn:
                    guard adjShares > eps else { continue }
                    if unitPrice > 0 { lastExecPriceBySym[sym] = unitPrice }

                    let isEmptyTransfer = tx.amount == 0
                    let adj = ajustesPorSimbolo[sym]
                    let effCost: Double
                    if isEmptyTransfer, let adj, adj.modo == .soloTransferencia {
                        let totalTr = emptyTransferShares[sym] ?? adjShares
                        effCost = adj.importeEur * (totalTr > eps ? adjShares / totalTr : 1.0)
                    } else if isEmptyTransfer && unitPrice > 0 {
                        effCost = adjShares * unitPrice
                    } else {
                        effCost = tx.amount
                    }
                    initialEntryCost += max(0, effCost)
                    sharesBySym[sym, default: 0] += adjShares

                case .benefitsSaveback, .stockperk:
                    guard adjShares > eps else { continue }
                    if unitPrice > 0 { lastExecPriceBySym[sym] = unitPrice }
                    let daily = dailySortedBySym[sym] ?? []
                    let refPrice = isLast
                        ? (mapeosPorSimbolo[sym]?.precio ?? priceAtOrBefore(daily, key: d) ?? unitPrice)
                        : (priceAtOrBefore(daily, key: d) ?? unitPrice)
                    let perkMarketVal = refPrice > 0 ? adjShares * refPrice : (tx.amount > 0 ? tx.amount : 0)
                    if incluirPerksComoInvertido {
                        initialEntryCost += max(0, tx.amount > 0 ? tx.amount : perkMarketVal)
                    } else {
                        freePerkValueOnDay += max(0, perkMarketVal)
                    }
                    sharesBySym[sym, default: 0] += adjShares

                case .sell, .transferOut:
                    guard adjShares > eps else { continue }
                    if unitPrice > 0 { lastExecPriceBySym[sym] = unitPrice }
                    let current = sharesBySym[sym] ?? 0
                    let remaining = max(0, current - adjShares)
                    sharesBySym[sym] = remaining <= eps ? 0 : remaining

                case .interestPayment:
                    break
                }
            }

            // 3. Valoración posterior a los flujos del día
            let postValue = valuation(of: sharesBySym, on: d, isLast: isLast)

            // 4. Encadenar el retorno del subperiodo sin distorsión por flujos externos
            if prevEndValue > eps {
                let numerator = preValue + dividendsOnDay + freePerkValueOnDay
                let factor = numerator / prevEndValue
                if factor.isFinite && factor > 0 {
                    cumulativeFactor *= factor
                    subperiods += 1
                }
            } else if initialEntryCost > eps && postValue > eps {
                // Primera entrada (o re-entrada tras liquidación total): rendimiento intradía desde coste hasta cierre
                let factor = (postValue + dividendsOnDay) / initialEntryCost
                if factor.isFinite && factor > 0 {
                    cumulativeFactor *= factor
                    subperiods += 1
                }
            }

            prevEndValue = postValue > eps ? postValue : 0
        }

        guard subperiods > 0, cumulativeFactor.isFinite, cumulativeFactor > 0 else {
            return TWRResult(cumulativePct: nil, annualizedPct: nil, subperiods: 0, spanDays: 0, reason: "insufficient_data")
        }

        let spanDays: Int
        if let d0 = parseISODate(firstDate), let d1 = parseISODate(latestDate) {
            spanDays = max(0, Int((d1.timeIntervalSince(d0) / 86_400.0).rounded()))
        } else {
            spanDays = 0
        }

        let cumulativePct = round2((cumulativeFactor - 1.0) * 100.0)
        var annualizedPct: Double? = nil
        if spanDays >= 30 {
            let years = Double(spanDays) / 365.25
            let ann = (pow(cumulativeFactor, 1.0 / years) - 1.0) * 100.0
            if ann.isFinite && ann > -100.0 && ann < 10_000.0 {
                annualizedPct = round2(ann)
            }
        }

        return TWRResult(
            cumulativePct: cumulativePct,
            annualizedPct: annualizedPct,
            subperiods: subperiods,
            spanDays: spanDays,
            reason: "ok"
        )
    }
}

// MARK: - 2. Motor Squarified Treemap (Mapa de calor de la cartera)

/// Elemento de entrada para el layout del Treemap.
public struct TreemapInput: Identifiable, Sendable {
    public let id: String
    public let weight: Double

    public init(id: String, weight: Double) {
        self.id = id
        self.weight = weight
    }
}

/// Rectángulo calculado por el algoritmo Squarified Treemap.
public struct TreemapRect: Identifiable, Sendable, Equatable {
    public let id: String
    public let x: Double
    public let y: Double
    public let width: Double
    public let height: Double
    public let weight: Double
    public let weightPct: Double

    public init(id: String, x: Double, y: Double, width: Double, height: Double, weight: Double, weightPct: Double) {
        self.id = id
        self.x = x
        self.y = y
        self.width = width
        self.height = height
        self.weight = weight
        self.weightPct = weightPct
    }
}

/// Algoritmo Squarified Treemap (Bruls–Huizing–van Wijk) puro, sin NaN ni divisiones por cero.
public enum TreemapEngine {
    public static func layout(
        items: [TreemapInput],
        width: Double,
        height: Double
    ) -> [TreemapRect] {
        guard width.isFinite, height.isFinite, width > 0, height > 0 else { return [] }

        let valid = items
            .filter { $0.weight.isFinite && $0.weight > 1e-9 }
            .sorted { $0.weight > $1.weight }

        guard !valid.isEmpty else { return [] }

        let totalWeight = valid.reduce(0.0) { $0 + $1.weight }
        guard totalWeight.isFinite, totalWeight > 1e-9 else { return [] }

        let totalArea = width * height
        struct ScaledItem {
            let id: String
            let weight: Double
            let weightPct: Double
            let area: Double
        }

        var remaining: [ScaledItem] = valid.map { item in
            ScaledItem(
                id: item.id,
                weight: item.weight,
                weightPct: (item.weight / totalWeight) * 100.0,
                area: (item.weight / totalWeight) * totalArea
            )
        }

        var result: [TreemapRect] = []
        result.reserveCapacity(remaining.count)

        var rx = 0.0
        var ry = 0.0
        var rw = width
        var rh = height

        func worstAspectRatio(_ row: [ScaledItem], shortSide: Double) -> Double {
            guard !row.isEmpty, shortSide > 1e-9 else { return .infinity }
            let sumArea = row.reduce(0.0) { $0 + $1.area }
            guard sumArea > 1e-12 else { return .infinity }
            let maxArea = row.map(\.area).max() ?? sumArea
            let minArea = row.map(\.area).min() ?? sumArea
            guard minArea > 1e-12 else { return .infinity }
            let s2 = shortSide * shortSide
            let sum2 = sumArea * sumArea
            return max((s2 * maxArea) / sum2, sum2 / (s2 * minArea))
        }

        func commitRow(_ row: [ScaledItem]) {
            guard !row.isEmpty else { return }
            let rowArea = row.reduce(0.0) { $0 + $1.area }
            guard rowArea > 1e-12 else { return }

            if rw >= rh {
                // Apilar verticalmente en una columna a la izquierda
                let colW = min(rw, rh > 1e-9 ? rowArea / rh : rw)
                var cy = ry
                for (i, item) in row.enumerated() {
                    let itemH = (i == row.count - 1)
                        ? max(0, (ry + rh) - cy)
                        : (colW > 1e-9 ? min(max(0, (ry + rh) - cy), item.area / colW) : 0)
                    result.append(
                        TreemapRect(
                            id: item.id,
                            x: rx,
                            y: cy,
                            width: max(0, colW),
                            height: max(0, itemH),
                            weight: item.weight,
                            weightPct: item.weightPct
                        )
                    )
                    cy += itemH
                }
                rx += colW
                rw = max(0, rw - colW)
            } else {
                // Apilar horizontalmente en una fila arriba
                let rowH = min(rh, rw > 1e-9 ? rowArea / rw : rh)
                var cx = rx
                for (i, item) in row.enumerated() {
                    let itemW = (i == row.count - 1)
                        ? max(0, (rx + rw) - cx)
                        : (rowH > 1e-9 ? min(max(0, (rx + rw) - cx), item.area / rowH) : 0)
                    result.append(
                        TreemapRect(
                            id: item.id,
                            x: cx,
                            y: ry,
                            width: max(0, itemW),
                            height: max(0, rowH),
                            weight: item.weight,
                            weightPct: item.weightPct
                        )
                    )
                    cx += itemW
                }
                ry += rowH
                rh = max(0, rh - rowH)
            }
        }

        var row: [ScaledItem] = []
        while !remaining.isEmpty {
            let shortSide = min(rw, rh)
            let next = remaining[0]
            if row.isEmpty {
                row.append(next)
                remaining.removeFirst()
            } else {
                let currentWorst = worstAspectRatio(row, shortSide: shortSide)
                let candidateWorst = worstAspectRatio(row + [next], shortSide: shortSide)
                if candidateWorst <= currentWorst {
                    row.append(next)
                    remaining.removeFirst()
                } else {
                    commitRow(row)
                    row = []
                }
            }
        }
        commitRow(row)

        return result
    }
}

// MARK: - 3. Exportación CSV del Informe Fiscal (IRPF · FIFO)

public enum FiscalExportEngine {
    private static func escapeCSV(_ value: String) -> String {
        if value.contains(",") || value.contains("\"") || value.contains("\n") || value.contains("\r") {
            return "\"\(value.replacingOccurrences(of: "\"", with: "\"\""))\""
        }
        return value
    }

    private static func fmtDecimal(_ v: Double, decimals: Int = 2) -> String {
        let safe = v.isFinite ? v : 0
        return String(format: "%.\(decimals)f", safe)
    }

    private static func fmtShares(_ v: Double) -> String {
        let safe = v.isFinite ? v : 0
        if abs(safe) < 1e-10 { return "0" }
        let formatted = String(format: "%.6f", safe)
        var trimmed = formatted
        while trimmed.hasSuffix("0") { trimmed.removeLast() }
        if trimmed.hasSuffix(".") { trimmed.removeLast() }
        return trimmed
    }

    /// Genera un CSV estructurado y limpio con ventas cerradas FIFO y resumen anual de ingresos pasivos.
    public static func generateCSV(
        report: FiscalYearReport,
        profileName: String,
        generatedAt: Date = Date(),
        lang: ResolvedLanguage = .es
    ) -> String {
        let df = DateFormatter()
        df.locale = Locale(identifier: "en_US_POSIX")
        df.dateFormat = "yyyy-MM-dd HH:mm"

        let yearLabel = report.selectedYear.map(String.init) ?? L10n.tr(.fiscalAllYears, lang: lang)
        var lines: [String] = []

        lines.append(L10n.tr(.csvHeaderTitle, lang: lang))
        lines.append("\(L10n.tr(.csvLabelProfile, lang: lang)),\(escapeCSV(profileName))")
        lines.append("\(L10n.tr(.csvLabelYear, lang: lang)),\(escapeCSV(yearLabel))")
        lines.append("\(L10n.tr(.csvLabelGenerated, lang: lang)),\(escapeCSV(df.string(from: generatedAt)))")
        lines.append("")

        // Sección 1: Ventas cerradas FIFO
        lines.append(L10n.tr(.csvSectionSales, lang: lang))
        lines.append(L10n.tr(.csvSalesColumns, lang: lang))
        if report.closedSales.isEmpty {
            lines.append(L10n.tr(.csvNoSalesRow, lang: lang))
        } else {
            for row in report.closedSales {
                let cols = [
                    row.buyDateISO,
                    row.sellDateISO,
                    escapeCSV(row.nombre),
                    escapeCSV(row.simbolo),
                    fmtShares(row.participaciones),
                    fmtDecimal(row.valorAdquisicion),
                    fmtDecimal(row.valorTransmision),
                    fmtDecimal(row.comisionesIncluidas),
                    fmtDecimal(row.resultadoEur)
                ]
                lines.append(cols.joined(separator: ","))
            }
            let totalFees = report.closedSales.reduce(0.0) { $0 + $1.comisionesIncluidas }
            lines.append([
                L10n.tr(.pdfTotalFIFO, lang: lang),
                "",
                "",
                "",
                "",
                fmtDecimal(report.totalAcquisition),
                fmtDecimal(report.totalTransmission),
                fmtDecimal(totalFees),
                fmtDecimal(report.totalCapitalGain)
            ].joined(separator: ","))
        }

        lines.append("")

        // Sección 2: Ingresos pasivos del ejercicio
        lines.append(L10n.tr(.csvSectionPassive, lang: lang))
        lines.append(L10n.tr(.csvPassiveColumns, lang: lang))
        let divLabel = lang == .en ? "Dividends" : "Dividendos"
        let intLabel = L10n.tr(.pdfRowInterest, lang: lang)
        let totLabel = L10n.tr(.pdfRowPassiveTotal, lang: lang)
        lines.append("\(escapeCSV(divLabel)),\(report.dividendsCount),\(fmtDecimal(report.dividendsGross)),\(fmtDecimal(report.dividendsTax)),\(fmtDecimal(report.dividendsNet))")
        lines.append("\(escapeCSV(intLabel)),\(report.interestCount),\(fmtDecimal(report.interestGross)),\(fmtDecimal(report.interestTax)),\(fmtDecimal(report.interestNet))")
        lines.append("\(escapeCSV(totLabel)),\(report.dividendsCount + report.interestCount),\(fmtDecimal(report.passiveTotalGross)),\(fmtDecimal(report.passiveTotalTax)),\(fmtDecimal(report.passiveTotalNet))")

        return lines.joined(separator: "\n") + "\n"
    }
}
