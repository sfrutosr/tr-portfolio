import Foundation

/// Flujo de caja fechado para cálculo de TIR anualizada (`XIRR`).
public struct CashFlow: Sendable {
    public let date: Date
    public let amount: Double

    public init(date: Date, amount: Double) {
        self.date = date
        self.amount = amount
    }
}

/// Resultado del cálculo de rentabilidad anualizada real (`XIRR` / TIR).
public struct XIRRResult: Sendable, Equatable {
    public let ratePct: Double?
    public let spanDays: Int
    public let hasSixMonths: Bool
    public let reason: String

    public init(ratePct: Double?, spanDays: Int, hasSixMonths: Bool, reason: String) {
        self.ratePct = ratePct
        self.spanDays = spanDays
        self.hasSixMonths = hasSixMonths
        self.reason = reason
    }
}

/// Calculadora de TIR anualizada (`XIRR`) mediante Newton-Raphson con fallback robusto por bisección.
public enum XIRRCalculator {
    public static func compute(cashflows: [CashFlow]) -> XIRRResult {
        guard cashflows.count >= 2 else {
            return XIRRResult(ratePct: nil, spanDays: 0, hasSixMonths: false, reason: "insufficient_flows")
        }

        let valid = cashflows
            .filter { $0.amount.isFinite && abs($0.amount) > 1e-6 }
            .sorted { $0.date < $1.date }

        let hasNeg = valid.contains { $0.amount < 0 }
        let hasPos = valid.contains { $0.amount > 0 }
        guard hasNeg && hasPos, let first = valid.first, let last = valid.last else {
            return XIRRResult(ratePct: nil, spanDays: 0, hasSixMonths: false, reason: "one_sided_flows")
        }

        let t0 = first.date.timeIntervalSince1970
        let tLast = last.date.timeIntervalSince1970
        let spanDays = Int(((tLast - t0) / 86_400.0).rounded())
        let hasSixMonths = spanDays >= 180

        if spanDays < 30 {
            return XIRRResult(ratePct: nil, spanDays: max(0, spanDays), hasSixMonths: false, reason: "short_history")
        }

        let yearSeconds = 365.25 * 86_400.0
        let flows: [(amount: Double, years: Double)] = valid.map { cf in
            (cf.amount, (cf.date.timeIntervalSince1970 - t0) / yearSeconds)
        }

        func npv(_ r: Double) -> Double {
            let base = 1.0 + r
            guard base > 0 else { return .nan }
            var sum = 0.0
            for f in flows {
                sum += f.amount / pow(base, f.years)
            }
            return sum
        }

        func dnpv(_ r: Double) -> Double {
            let base = 1.0 + r
            guard base > 0 else { return .nan }
            var sum = 0.0
            for f in flows where f.years != 0 {
                sum += (-f.years * f.amount) / pow(base, f.years + 1.0)
            }
            return sum
        }

        // 1. Intento principal: Newton-Raphson
        var rate = 0.1
        var converged = false
        for _ in 0..<60 {
            let val = npv(rate)
            let deriv = dnpv(rate)
            if !val.isFinite || !deriv.isFinite || abs(deriv) < 1e-12 {
                break
            }
            let next = rate - val / deriv
            if !next.isFinite || next <= -0.9999 || next > 50.0 {
                break
            }
            if abs(next - rate) < 1e-7 && abs(npv(next)) < 1e-4 {
                rate = next
                converged = true
                break
            }
            rate = next
        }

        // 2. Fallback robusto: búsqueda de intervalo con cambio de signo + bisección
        if !converged {
            let grid: [Double] = [-0.99, -0.9, -0.75, -0.5, -0.25, -0.1, 0, 0.05, 0.15, 0.3, 0.6, 1.0, 2.0, 5.0, 10.0, 25.0]
            var low: Double?
            var high: Double?

            for i in 0..<(grid.count - 1) {
                let a = grid[i]
                let b = grid[i + 1]
                let fa = npv(a)
                let fb = npv(b)
                guard fa.isFinite && fb.isFinite else { continue }
                if abs(fa) < 1e-6 {
                    rate = a
                    converged = true
                    break
                }
                if fa * fb <= 0 {
                    low = a
                    high = b
                    break
                }
            }

            if !converged, var lo = low, var hi = high {
                var fLo = npv(lo)
                for _ in 0..<80 {
                    let mid = (lo + hi) / 2.0
                    let fMid = npv(mid)
                    guard fMid.isFinite else { break }
                    if abs(fMid) < 1e-6 || (hi - lo) < 1e-7 {
                        rate = mid
                        converged = true
                        break
                    }
                    if fLo * fMid <= 0 {
                        hi = mid
                    } else {
                        lo = mid
                        fLo = fMid
                    }
                }
            }
        }

        guard converged, rate.isFinite else {
            return XIRRResult(ratePct: nil, spanDays: spanDays, hasSixMonths: hasSixMonths, reason: "no_convergence")
        }

        let roundedPct = (rate * 100.0 * 100.0).rounded() / 100.0
        return XIRRResult(ratePct: roundedPct, spanDays: spanDays, hasSixMonths: hasSixMonths, reason: "ok")
    }

    /// Construye los flujos reales de caja de la cartera y calcula la `XIRR` anualizada.
    public static func computePortfolioXIRR(
        transacciones: [TxSnapshot],
        posiciones: [PosicionAgregada],
        valorActualTotal: Double?,
        mapeosPorSimbolo: [String: PortfolioEngine.MapeoValoracion],
        ajustesPorSimbolo: [String: (modo: ModoAjusteCoste, importeEur: Double)],
        incluirPerksComoInvertido: Bool,
        now: Date = Date()
    ) -> XIRRResult {
        guard let terminalValue = valorActualTotal, terminalValue.isFinite, terminalValue > 0 else {
            return XIRRResult(ratePct: nil, spanDays: 0, hasSixMonths: false, reason: "no_market_value")
        }

        let eps = 1e-8
        var emptyTransferShares: [String: Double] = [:]
        for tx in transacciones where (tx.tipo == .buy || tx.tipo == .transferIn) && tx.amount == 0 && tx.shares > eps {
            let splits = mapeosPorSimbolo[tx.simbolo]?.splits ?? []
            let f = PortfolioEngine.splitFactorAplicable(fechaOperacionISO: tx.fechaISO, tipo: tx.tipo, splits: splits)
            emptyTransferShares[tx.simbolo, default: 0] += tx.shares * f
        }

        var totalAdjScaleBySymbol: [String: Double] = [:]
        for pos in posiciones where pos.costeAjustadoManual && pos.costeOriginalSinAjuste > eps {
            if let adj = ajustesPorSimbolo[pos.simbolo], adj.modo == .capitalTotal {
                totalAdjScaleBySymbol[pos.simbolo] = pos.capitalInvertido / pos.costeOriginalSinAjuste
            }
        }

        var flows: [CashFlow] = []
        for tx in transacciones {
            switch tx.tipo {
            case .buy, .transferIn:
                let splits = mapeosPorSimbolo[tx.simbolo]?.splits ?? []
                let f = PortfolioEngine.splitFactorAplicable(fechaOperacionISO: tx.fechaISO, tipo: tx.tipo, splits: splits)
                let adjShares = tx.shares * f
                let basePrice = tx.price > 0 ? tx.price / f : 0
                let isEmptyTransfer = tx.amount == 0 && adjShares > eps
                let adj = ajustesPorSimbolo[tx.simbolo]

                var outflow = tx.amount
                if isEmptyTransfer, let adj, adj.modo == .soloTransferencia {
                    let totalTr = emptyTransferShares[tx.simbolo] ?? adjShares
                    outflow = adj.importeEur * (totalTr > eps ? adjShares / totalTr : 1.0)
                } else if isEmptyTransfer && basePrice > 0 {
                    outflow = adjShares * basePrice
                }

                if let scale = totalAdjScaleBySymbol[tx.simbolo] {
                    outflow *= scale
                }

                if outflow > 0 {
                    flows.append(CashFlow(date: tx.fecha, amount: -outflow))
                }

            case .benefitsSaveback, .stockperk:
                if incluirPerksComoInvertido {
                    let amt = tx.amount > 0 ? tx.amount : (tx.shares > 0 && tx.price > 0 ? tx.shares * tx.price : 0)
                    if amt > 0 {
                        flows.append(CashFlow(date: tx.fecha, amount: -amt))
                    }
                }

            case .sell:
                if tx.amount > 0 {
                    flows.append(CashFlow(date: tx.fecha, amount: tx.amount))
                }

            case .dividend:
                if tx.amount > 0 {
                    flows.append(CashFlow(date: tx.fecha, amount: tx.amount))
                }

            case .transferOut, .interestPayment:
                break
            }
        }

        let lastFlowDate = flows.map(\.date).max() ?? now
        flows.append(CashFlow(date: max(now, lastFlowDate), amount: terminalValue))

        return compute(cashflows: flows)
    }
}
