import Foundation

// MARK: - 1. Motor Fiscal / IRPF (Ventas cerradas FIFO + Ingresos pasivos)

public struct FiscalClosedSale: Identifiable, Sendable {
    public let id: String
    public let buyDateISO: String
    public let sellDateISO: String
    public let sellYear: Int
    public let simbolo: String
    public let nombre: String
    public let participaciones: Double
    public let valorAdquisicion: Double
    public let valorTransmision: Double
    public let comisionesIncluidas: Double
    public let resultadoEur: Double
}

public struct FiscalYearReport: Sendable {
    public let selectedYear: Int? // nil = Todos
    public let availableYears: [Int]
    public let closedSales: [FiscalClosedSale]
    public let totalAcquisition: Double
    public let totalTransmission: Double
    public let totalCapitalGain: Double
    public let dividendsGross: Double
    public let dividendsTax: Double
    public let dividendsNet: Double
    public let dividendsCount: Int
    public let interestGross: Double
    public let interestTax: Double
    public let interestNet: Double
    public let interestCount: Int
    public let passiveTotalGross: Double
    public let passiveTotalTax: Double
    public let passiveTotalNet: Double
}

public enum FiscalReportEngine {
    private static let eps = 1e-8

    private static func round2(_ v: Double) -> Double {
        guard v.isFinite else { return 0 }
        return (v * 100.0).rounded() / 100.0
    }

    private static func yearFromISO(_ iso: String) -> Int? {
        guard iso.count >= 4 else { return nil }
        return Int(iso.prefix(4))
    }

    public static func computeReport(
        transacciones: [TxSnapshot],
        selectedYear: Int?, // nil = Todos
        mapeosPorSimbolo: [String: PortfolioEngine.MapeoValoracion],
        ajustesPorSimbolo: [String: (modo: ModoAjusteCoste, importeEur: Double)] = [:],
        incluirPerksComoInvertido: Bool = false
    ) -> FiscalYearReport {
        struct Lot {
            var buyDateISO: String
            var shares: Double
            var cost: Double
            var buyFee: Double
        }

        let normalizedTxs = PortfolioEngine.normalizeTransactionsForCalculation(
            transacciones,
            splitsBySymbol: mapeosPorSimbolo.mapValues(\.splits)
        )

        let sorted = normalizedTxs.sorted { lhs, rhs in
            if lhs.fechaISO != rhs.fechaISO { return lhs.fechaISO < rhs.fechaISO }
            if lhs.tipo.esEntradaParticipaciones != rhs.tipo.esEntradaParticipaciones {
                return lhs.tipo.esEntradaParticipaciones
            }
            return lhs.fecha < rhs.fecha
        }

        var yearsSet = Set<Int>()
        for tx in sorted {
            if let y = yearFromISO(tx.fechaISO) {
                if tx.tipo == .sell || tx.tipo == .dividend || tx.tipo == .interestPayment {
                    yearsSet.insert(y)
                }
            }
        }
        // Si todavía no hay ventas/dividendos, ofrecer los años con compras
        if yearsSet.isEmpty {
            for tx in sorted {
                if let y = yearFromISO(tx.fechaISO) { yearsSet.insert(y) }
            }
        }

        // Precalcular transferencias sin importe para transfer_only
        var emptyTransferShares: [String: Double] = [:]
        for tx in sorted where (tx.tipo == .buy || tx.tipo == .transferIn) && tx.amount == 0 && tx.shares > eps {
            let splits = mapeosPorSimbolo[tx.simbolo]?.splits ?? []
            let f = PortfolioEngine.splitFactorAplicable(fechaOperacionISO: tx.fechaISO, tipo: tx.tipo, splits: splits)
            emptyTransferShares[tx.simbolo, default: 0] += tx.shares * f
        }

        var lotsBySymbol: [String: [Lot]] = [:]
        var closedSales: [FiscalClosedSale] = []
        var dividendsGross = 0.0
        var dividendsTax = 0.0
        var dividendsCount = 0
        var interestGross = 0.0
        var interestTax = 0.0
        var interestCount = 0
        var saleCounter = 0

        for tx in sorted {
            let txYear = yearFromISO(tx.fechaISO)
            let inSelectedYear = (selectedYear == nil) || (txYear == selectedYear)

            switch tx.tipo {
            case .dividend:
                if inSelectedYear {
                    dividendsCount += 1
                    dividendsGross += tx.amount
                    dividendsTax += tx.tax
                }

            case .interestPayment:
                if inSelectedYear {
                    interestCount += 1
                    interestGross += tx.amount
                    interestTax += tx.tax
                }

            case .buy, .transferIn:
                let splits = mapeosPorSimbolo[tx.simbolo]?.splits ?? []
                let f = PortfolioEngine.splitFactorAplicable(fechaOperacionISO: tx.fechaISO, tipo: tx.tipo, splits: splits)
                let adjShares = tx.shares * f
                guard adjShares > eps else { continue }

                let unitPrice = tx.price > 0 ? tx.price / f : (tx.amount / adjShares)
                let isEmptyTransfer = tx.amount == 0
                let adj = ajustesPorSimbolo[tx.simbolo]

                let cost: Double
                if isEmptyTransfer, let adj, adj.modo == .soloTransferencia {
                    let totalTr = emptyTransferShares[tx.simbolo] ?? adjShares
                    cost = adj.importeEur * (totalTr > eps ? adjShares / totalTr : 1.0)
                } else if isEmptyTransfer && unitPrice > 0 {
                    cost = adjShares * unitPrice
                } else {
                    cost = tx.amount
                }

                lotsBySymbol[tx.simbolo, default: []].append(
                    Lot(buyDateISO: tx.fechaISO, shares: adjShares, cost: max(0, cost), buyFee: tx.fee)
                )

            case .benefitsSaveback, .stockperk:
                let splits = mapeosPorSimbolo[tx.simbolo]?.splits ?? []
                let f = PortfolioEngine.splitFactorAplicable(fechaOperacionISO: tx.fechaISO, tipo: tx.tipo, splits: splits)
                let adjShares = tx.shares * f
                guard adjShares > eps else { continue }
                let perkCost = incluirPerksComoInvertido
                    ? (tx.amount > 0 ? tx.amount : adjShares * (tx.price / f))
                    : 0
                lotsBySymbol[tx.simbolo, default: []].append(
                    Lot(buyDateISO: tx.fechaISO, shares: adjShares, cost: max(0, perkCost), buyFee: tx.fee)
                )

            case .sell, .transferOut:
                let splits = mapeosPorSimbolo[tx.simbolo]?.splits ?? []
                let f = PortfolioEngine.splitFactorAplicable(fechaOperacionISO: tx.fechaISO, tipo: tx.tipo, splits: splits)
                let adjSold = tx.shares * f
                guard adjSold > eps else { continue }

                var lots = lotsBySymbol[tx.simbolo] ?? []
                let available = lots.reduce(0.0) { $0 + $1.shares }
                let toConsume = min(adjSold, available)
                var remaining = toConsume

                while remaining > eps && !lots.isEmpty {
                    let lot = lots[0]
                    let consumedShares: Double
                    let consumedCost: Double
                    let consumedBuyFee: Double

                    if lot.shares <= remaining + eps {
                        consumedShares = lot.shares
                        consumedCost = lot.cost
                        consumedBuyFee = lot.buyFee
                        remaining = max(0, remaining - lot.shares)
                        lots.removeFirst()
                    } else {
                        let ratio = remaining / lot.shares
                        consumedShares = remaining
                        consumedCost = lot.cost * ratio
                        consumedBuyFee = lot.buyFee * ratio
                        lots[0].shares -= remaining
                        lots[0].cost -= consumedCost
                        lots[0].buyFee -= consumedBuyFee
                        remaining = 0
                    }

                    if tx.tipo == .sell && inSelectedYear {
                        let partRatio = adjSold > eps ? consumedShares / adjSold : 0
                        let grossProceeds = tx.amount * partRatio
                        let sellFeePart = tx.fee * partRatio
                        // IRPF España: Valor adquisición = compra + comisión compra; Valor transmisión = venta - comisión venta
                        let valAdq = round2(consumedCost + consumedBuyFee)
                        let valTrans = round2(max(0, grossProceeds - sellFeePart))
                        let resEur = round2(valTrans - valAdq)
                        saleCounter += 1
                        closedSales.append(
                            FiscalClosedSale(
                                id: "sale-\(saleCounter)-\(tx.simbolo)-\(tx.fechaISO)",
                                buyDateISO: lot.buyDateISO,
                                sellDateISO: tx.fechaISO,
                                sellYear: txYear ?? 0,
                                simbolo: tx.simbolo,
                                nombre: tx.nombre,
                                participaciones: consumedShares,
                                valorAdquisicion: valAdq,
                                valorTransmision: valTrans,
                                comisionesIncluidas: round2(consumedBuyFee + sellFeePart),
                                resultadoEur: resEur
                            )
                        )
                    }
                }
                lotsBySymbol[tx.simbolo] = lots
            }
        }

        closedSales.sort { a, b in
            if a.sellDateISO != b.sellDateISO { return a.sellDateISO > b.sellDateISO }
            return a.buyDateISO > b.buyDateISO
        }

        let totalAdq = round2(closedSales.reduce(0.0) { $0 + $1.valorAdquisicion })
        let totalTrans = round2(closedSales.reduce(0.0) { $0 + $1.valorTransmision })
        let totalGain = round2(closedSales.reduce(0.0) { $0 + $1.resultadoEur })

        let divG = round2(dividendsGross)
        let divT = round2(dividendsTax)
        let divN = round2(max(0, divG - divT))
        let intG = round2(interestGross)
        let intT = round2(interestTax)
        let intN = round2(max(0, intG - intT))

        return FiscalYearReport(
            selectedYear: selectedYear,
            availableYears: yearsSet.sorted(by: >),
            closedSales: closedSales,
            totalAcquisition: totalAdq,
            totalTransmission: totalTrans,
            totalCapitalGain: totalGain,
            dividendsGross: divG,
            dividendsTax: divT,
            dividendsNet: divN,
            dividendsCount: dividendsCount,
            interestGross: intG,
            interestTax: intT,
            interestNet: intN,
            interestCount: interestCount,
            passiveTotalGross: round2(divG + intG),
            passiveTotalTax: round2(divT + intT),
            passiveTotalNet: round2(divN + intN)
        )
    }
}

// MARK: - 2. Motor de Rebalanceo Objetivo (Target Allocation solo con nuevas compras)

public struct RebalanceRow: Identifiable, Sendable {
    public var id: String { simbolo }
    public let simbolo: String
    public let nombre: String
    public let tickerYahoo: String
    public let valorActual: Double
    public let pesoActualPct: Double
    public let pesoObjetivoPct: Double
    public let desviacionPct: Double
    public let desviacionEur: Double
    public let aportacionRecomendadaEur: Double
    public let pesoProyectadoPct: Double
}

public struct RebalancePlan: Sendable {
    public let rows: [RebalanceRow]
    public let totalValorActual: Double
    public let totalPesoObjetivoPct: Double
    public let isTargetSumValid: Bool
    public let nuevaAportacionEur: Double
}

public enum RebalanceEngine {
    private static let eps = 1e-8

    private static func round2(_ v: Double) -> Double {
        guard v.isFinite else { return 0 }
        return (v * 100.0).rounded() / 100.0
    }

    public static func computePlan(
        posiciones: [PosicionAgregada],
        objetivosPorSimbolo: [String: Double],
        nuevaAportacionEur: Double
    ) -> RebalancePlan {
        let contrib = max(0, nuevaAportacionEur.isFinite ? nuevaAportacionEur : 0)
        let valued = posiciones.map { pos -> (pos: PosicionAgregada, val: Double) in
            (pos, max(0, pos.valorActual ?? pos.capitalInvertido))
        }
        let totalCurrent = valued.reduce(0.0) { $0 + $1.val }
        let totalFuture = totalCurrent + contrib

        let targetSum = valued.reduce(0.0) { acc, item in
            let pct = max(0, min(100, objetivosPorSimbolo[item.pos.simbolo] ?? 0))
            return acc + pct
        }

        // Calcular déficit de cada activo respecto al tamaño futuro tras la nueva aportación
        var deficits: [(sym: String, deficit: Double)] = []
        var totalDeficit = 0.0
        for item in valued {
            let targetPct = max(0, min(100, objetivosPorSimbolo[item.pos.simbolo] ?? 0))
            let targetValFuture = totalFuture * (targetPct / 100.0)
            let deficit = max(0, targetValFuture - item.val)
            deficits.append((item.pos.simbolo, deficit))
            totalDeficit += deficit
        }

        let deficitMap = Dictionary(uniqueKeysWithValues: deficits)

        let rows: [RebalanceRow] = valued.map { item in
            let sym = item.pos.simbolo
            let currentPct = totalCurrent > eps ? (item.val / totalCurrent) * 100.0 : 0
            let targetPct = max(0, min(100, objetivosPorSimbolo[sym] ?? 0))
            let devPct = currentPct - targetPct
            let targetValNow = totalCurrent * (targetPct / 100.0)
            let devEur = item.val - targetValNow

            let recommended: Double
            if contrib > eps && totalDeficit > eps {
                recommended = round2(contrib * ((deficitMap[sym] ?? 0) / totalDeficit))
            } else if contrib > eps && targetSum > eps {
                recommended = round2(contrib * (targetPct / targetSum))
            } else {
                recommended = 0
            }

            let projectedVal = item.val + recommended
            let projectedPct = totalFuture > eps ? (projectedVal / totalFuture) * 100.0 : 0

            return RebalanceRow(
                simbolo: sym,
                nombre: item.pos.nombre,
                tickerYahoo: item.pos.tickerYahoo,
                valorActual: round2(item.val),
                pesoActualPct: round2(currentPct),
                pesoObjetivoPct: round2(targetPct),
                desviacionPct: round2(devPct),
                desviacionEur: round2(devEur),
                aportacionRecomendadaEur: recommended,
                pesoProyectadoPct: round2(projectedPct)
            )
        }

        return RebalancePlan(
            rows: rows,
            totalValorActual: round2(totalCurrent),
            totalPesoObjetivoPct: round2(targetSum),
            isTargetSumValid: abs(targetSum - 100.0) < 0.05,
            nuevaAportacionEur: round2(contrib)
        )
    }
}

// MARK: - 3. Simulador de Proyección de Cartera (1 a 60 años)

public struct SimulatorBaseline: Sendable {
    public let initialCapital: Double
    public let monthlyContribution: Double
    public let contributionSourceLabel: String
    public let defaultRatePct: Double
    public let realAnnualizedPct: Double?
    public let hasEnoughHistory: Bool
    public let realReturnNote: String
    public let defaultYears: Int
}

public struct SimulatorPoint: Identifiable, Sendable {
    public let yearIndex: Int
    public var id: Int { yearIndex }
    public let calendarYear: Int
    public let valorProyectado: Double
    public let valorNominal: Double
    public let capitalAportado: Double
    public let beneficioCompuesto: Double
}

public struct SimulatorProjection: Sendable {
    public let horizon: Int
    public let points: [SimulatorPoint]
    public let finalValue: Double
    public let finalNominalValue: Double
    public let finalContributed: Double
    public let compoundGain: Double
    public let compoundGainPct: Double
    public let wealthMultiplier: Double
    public let contributedSharePct: Double
    public let compoundSharePct: Double
    public let inflationAdjusted: Bool
    public let annualInflationPct: Double
}

public enum SimulatorEngine {
    private static func round2(_ v: Double) -> Double {
        guard v.isFinite else { return 0 }
        return (v * 100.0).rounded() / 100.0
    }

    private static func roundHalf(_ v: Double) -> Double {
        (v * 2.0).rounded() / 2.0
    }

    public static func computeBaseline(
        transacciones: [TxSnapshot],
        resumen: ResumenCartera,
        now: Date = Date(),
        lang: ResolvedLanguage = .es
    ) -> SimulatorBaseline {
        // 1. Capital inicial = patrimonio actual + coste de activos sin cotización
        let unpricedCost = resumen.posiciones
            .filter { $0.valorActual == nil }
            .reduce(0.0) { $0 + $1.capitalInvertido }
        let initialCapital = round2((resumen.valorActualTotal ?? 0) + unpricedCost)

        // 2. Aportación mensual media a partir de compras BUY de los últimos 12 meses (o último año con compras)
        let buys = transacciones.filter { $0.tipo == .buy && $0.amount > 0 }
        let oneYearAgo = now.addingTimeInterval(-365.25 * 86_400)
        var monthlyContrib = 0.0
        var contribLabel = L10n.tr(.simulatorNoBuysSource, lang: lang)

        if !buys.isEmpty {
            let last12m = buys
                .filter { $0.fecha >= oneYearAgo && $0.fecha <= now.addingTimeInterval(86_400) }
                .reduce(0.0) { $0 + $1.amount }
            if last12m > 0 {
                monthlyContrib = round2(last12m / 12.0)
                contribLabel = L10n.tr(.simulatorLast12MSource, lang: lang)
            } else if let latestYear = buys.compactMap({ Int($0.fechaISO.prefix(4)) }).max() {
                let yearSum = buys
                    .filter { Int($0.fechaISO.prefix(4)) == latestYear }
                    .reduce(0.0) { $0 + $1.amount }
                monthlyContrib = round2(yearSum / 12.0)
                contribLabel = L10n.format(.simulatorYearSourceFmt, arguments: [latestYear], lang: lang)
            }
        }

        // 3. Rentabilidad esperada: XIRR si >= 6 meses y rango razonable [0.5 %, 25 %], si no 7 %
        var defaultRate = 7.0
        var realPct: Double?
        var hasHistory = false
        var note = L10n.tr(.simulatorNoHistoryNote, lang: lang)

        if let rate = resumen.xirr.ratePct, rate.isFinite {
            let rounded = (rate * 10.0).rounded() / 10.0
            realPct = rounded
            let formatted = TRFormatters.formatPercent(rounded, signed: true, lang: lang)
            if resumen.xirr.hasSixMonths {
                hasHistory = true
                if rounded >= 0.5 && rounded <= 25.0 {
                    defaultRate = roundHalf(rounded)
                    note = L10n.format(.simulatorPreloadedXIRRNoteFmt, arguments: [formatted], lang: lang)
                } else {
                    defaultRate = 7.0
                    note = L10n.format(.simulatorOutOfRangeXIRRNoteFmt, arguments: [formatted], lang: lang)
                }
            } else {
                note = L10n.format(.simulatorShortXIRRNoteFmt, arguments: [formatted], lang: lang)
            }
        }

        return SimulatorBaseline(
            initialCapital: initialCapital,
            monthlyContribution: monthlyContrib,
            contributionSourceLabel: contribLabel,
            defaultRatePct: defaultRate,
            realAnnualizedPct: realPct,
            hasEnoughHistory: hasHistory,
            realReturnNote: note,
            defaultYears: 15
        )
    }

    public static func computeProjection(
        initialCapital: Double,
        monthlyContribution: Double,
        annualRatePct: Double,
        years: Int,
        annualInflationPct: Double = 0.0,
        startYear: Int = Calendar.current.component(.year, from: Date())
    ) -> SimulatorProjection {
        let startVal = max(0, initialCapital.isFinite ? initialCapital : 0)
        let monthly = max(0, monthlyContribution.isFinite ? monthlyContribution : 0)
        let ratePct = min(100, max(-50, annualRatePct.isFinite ? annualRatePct : 0))
        let inflPct = min(25, max(0, annualInflationPct.isFinite ? annualInflationPct : 0))
        let horizon = min(60, max(1, years))

        let nominalAnnual = ratePct / 100.0
        let inflationAnnual = inflPct / 100.0
        let effectiveAnnual = inflationAnnual > 0
            ? ((1.0 + nominalAnnual) / (1.0 + inflationAnnual) - 1.0)
            : nominalAnnual

        let nominalMonthlyRate = nominalAnnual <= -1.0 ? -1.0 : (pow(1.0 + nominalAnnual, 1.0 / 12.0) - 1.0)
        let effectiveMonthlyRate = effectiveAnnual <= -1.0 ? -1.0 : (pow(1.0 + effectiveAnnual, 1.0 / 12.0) - 1.0)

        var points: [SimulatorPoint] = [
            SimulatorPoint(
                yearIndex: 0,
                calendarYear: startYear,
                valorProyectado: round2(startVal),
                valorNominal: round2(startVal),
                capitalAportado: round2(startVal),
                beneficioCompuesto: 0
            )
        ]

        var balance = startVal
        var nominalBalance = startVal
        var contributed = startVal

        for y in 1...horizon {
            for _ in 0..<12 {
                balance = max(0, balance * (1.0 + effectiveMonthlyRate) + monthly)
                nominalBalance = max(0, nominalBalance * (1.0 + nominalMonthlyRate) + monthly)
                contributed += monthly
            }
            let v = round2(balance)
            let vNom = round2(nominalBalance)
            let c = round2(contributed)
            points.append(
                SimulatorPoint(
                    yearIndex: y,
                    calendarYear: startYear + y,
                    valorProyectado: v,
                    valorNominal: vNom,
                    capitalAportado: c,
                    beneficioCompuesto: round2(v - c)
                )
            )
        }

        let last = points.last!
        let gainPct = last.capitalAportado > 0 ? round2((last.beneficioCompuesto / last.capitalAportado) * 100.0) : 0
        let multiplier = last.capitalAportado > 0 ? round2(last.valorProyectado / last.capitalAportado) : 0

        let contributedShare: Double
        let compoundShare: Double
        if last.valorProyectado > 0 && last.beneficioCompuesto > 0 {
            let rawContrib = min(100.0, max(0.0, (last.capitalAportado / last.valorProyectado) * 100.0))
            contributedShare = round2(rawContrib)
            compoundShare = round2(max(0.0, 100.0 - contributedShare))
        } else {
            contributedShare = last.capitalAportado > 0 ? 100.0 : 0.0
            compoundShare = 0.0
        }

        return SimulatorProjection(
            horizon: horizon,
            points: points,
            finalValue: last.valorProyectado,
            finalNominalValue: last.valorNominal,
            finalContributed: last.capitalAportado,
            compoundGain: last.beneficioCompuesto,
            compoundGainPct: gainPct,
            wealthMultiplier: multiplier,
            contributedSharePct: contributedShare,
            compoundSharePct: compoundShare,
            inflationAdjusted: inflPct > 0,
            annualInflationPct: inflPct
        )
    }
}

// MARK: - 4. Comparativa Mensual de Dividendos e Intereses por Año

public enum PassiveIncomeFilter: String, CaseIterable, Identifiable, Sendable {
    case todos = "Todos"
    case dividendos = "Dividendos"
    case intereses = "Intereses"

    public var id: String { rawValue }

    public func titulo(lang: ResolvedLanguage) -> String {
        switch self {
        case .todos: return L10n.tr(.dividendsFilterAll, lang: lang)
        case .dividendos: return L10n.tr(.dividendsFilterDividends, lang: lang)
        case .intereses: return L10n.tr(.dividendsFilterInterest, lang: lang)
        }
    }
}

public struct PassiveMonthBar: Identifiable, Sendable {
    public var id: String { "\(year)-\(monthIndex)" }
    public let year: Int
    public let monthIndex: Int // 0...11
    public let monthLabel: String
    public let dividends: Double
    public let interest: Double
    public let total: Double

    public func value(for filter: PassiveIncomeFilter) -> Double {
        switch filter {
        case .todos: return total
        case .dividendos: return dividends
        case .intereses: return interest
        }
    }
}

public struct PassiveYearSummary: Identifiable, Sendable {
    public var id: Int { year }
    public let year: Int
    public let dividendsTotal: Double
    public let interestTotal: Double
    public let total: Double
    public let dividendsAvgMonthly: Double
    public let interestAvgMonthly: Double
    public let avgMonthly: Double
    public let monthsDivisor: Int

    public func totalValue(for filter: PassiveIncomeFilter) -> Double {
        switch filter {
        case .todos: return total
        case .dividendos: return dividendsTotal
        case .intereses: return interestTotal
        }
    }

    public func avgValue(for filter: PassiveIncomeFilter) -> Double {
        switch filter {
        case .todos: return avgMonthly
        case .dividendos: return dividendsAvgMonthly
        case .intereses: return interestAvgMonthly
        }
    }
}

public struct PassiveIncomeReport: Sendable {
    public let years: [PassiveYearSummary]
    public let bars: [PassiveMonthBar]
    public let hasData: Bool
}

public enum PassiveIncomeEngine {
    public static let monthLabelsES = ["Ene", "Feb", "Mar", "Abr", "May", "Jun", "Jul", "Ago", "Sep", "Oct", "Nov", "Dic"]

    private static func round2(_ v: Double) -> Double {
        guard v.isFinite else { return 0 }
        return (v * 100.0).rounded() / 100.0
    }

    public static func computeReport(
        transacciones: [TxSnapshot],
        referenceDate: Date = Date(),
        lang: ResolvedLanguage = .es
    ) -> PassiveIncomeReport {
        let monthLabels = L10n.monthLabels(lang: lang)
        struct YearBucket {
            var div = Array(repeating: 0.0, count: 12)
            var int = Array(repeating: 0.0, count: 12)
            var maxMonthIdx = -1
        }

        var buckets: [Int: YearBucket] = [:]

        for tx in transacciones where tx.tipo == .dividend || tx.tipo == .interestPayment {
            let parts = tx.fechaISO.split(separator: "-")
            guard parts.count == 3,
                  let year = Int(parts[0]),
                  let month = Int(parts[1]),
                  month >= 1, month <= 12 else { continue }
            let mIdx = month - 1
            var b = buckets[year] ?? YearBucket()
            if tx.tipo == .dividend {
                b.div[mIdx] += tx.amount
            } else {
                b.int[mIdx] += tx.amount
            }
            if mIdx > b.maxMonthIdx { b.maxMonthIdx = mIdx }
            buckets[year] = b
        }

        let currentYear = Calendar.current.component(.year, from: referenceDate)
        let currentMonth = Calendar.current.component(.month, from: referenceDate) // 1...12

        let sortedYears = buckets.keys.sorted()
        var summaries: [PassiveYearSummary] = []
        var bars: [PassiveMonthBar] = []

        for y in sortedYears {
            let b = buckets[y]!
            let divTot = round2(b.div.reduce(0, +))
            let intTot = round2(b.int.reduce(0, +))
            let allTot = round2(divTot + intTot)

            let divisor: Int
            if y == currentYear {
                divisor = max(1, max(currentMonth, b.maxMonthIdx + 1))
            } else {
                divisor = 12
            }

            summaries.append(
                PassiveYearSummary(
                    year: y,
                    dividendsTotal: divTot,
                    interestTotal: intTot,
                    total: allTot,
                    dividendsAvgMonthly: round2(divTot / Double(divisor)),
                    interestAvgMonthly: round2(intTot / Double(divisor)),
                    avgMonthly: round2(allTot / Double(divisor)),
                    monthsDivisor: divisor
                )
            )

            for m in 0..<12 {
                let d = round2(b.div[m])
                let i = round2(b.int[m])
                bars.append(
                    PassiveMonthBar(
                        year: y,
                        monthIndex: m,
                        monthLabel: monthLabels[m],
                        dividends: d,
                        interest: i,
                        total: round2(d + i)
                    )
                )
            }
        }

        return PassiveIncomeReport(
            years: summaries,
            bars: bars,
            hasData: !summaries.isEmpty
        )
    }
}
