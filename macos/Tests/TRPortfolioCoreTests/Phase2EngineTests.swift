import Foundation
import Testing
@testable import TRPortfolioCore

@Suite("Fase 2 — XIRR (TIR anualizada) y series temporales sin escalones DCA")
struct Phase2EngineTests {

    private func date(_ iso: String) -> Date {
        let df = DateFormatter()
        df.locale = Locale(identifier: "en_US_POSIX")
        df.timeZone = TimeZone(identifier: "UTC")
        df.dateFormat = "yyyy-MM-dd"
        return df.date(from: iso)!
    }

    @Test("XIRR converge exactamente en inversión a 1 año (+10 %) y evita NaN en históricos cortos")
    func xirrConvergenceAndEdgeCases() {
        // Caso 1: -1.000 € hace 1 año -> +1.100 € hoy => TIR ≈ +10,0 %
        let oneYear = XIRRCalculator.compute(cashflows: [
            CashFlow(date: date("2025-01-01"), amount: -1000),
            CashFlow(date: date("2026-01-01"), amount: 1100)
        ])
        #expect(oneYear.reason == "ok")
        #expect(oneYear.ratePct != nil)
        #expect(abs((oneYear.ratePct ?? 0) - 10.0) < 0.15)
        #expect(oneYear.hasSixMonths == true)

        // Caso 2: Histórico < 30 días -> nil sin NaN
        let tooShort = XIRRCalculator.compute(cashflows: [
            CashFlow(date: date("2026-12-20"), amount: -500),
            CashFlow(date: date("2026-12-30"), amount: 520)
        ])
        #expect(tooShort.ratePct == nil)
        #expect(tooShort.reason == "short_history")

        // Caso 3: Flujos de un solo signo -> nil sin NaN
        let oneSided = XIRRCalculator.compute(cashflows: [
            CashFlow(date: date("2025-01-01"), amount: -500),
            CashFlow(date: date("2026-01-01"), amount: -500)
        ])
        #expect(oneSided.ratePct == nil)
        #expect(oneSided.reason == "one_sided_flows")
    }

    @Test("Serie temporal Todo coincide exactamente con la ganancia total y descuenta aportaciones DCA en 1M")
    func timeSeriesMatchesTotalPnLAndIgnoresDCADeposits() {
        let txs = [
            TxSnapshot(fechaISO: "2025-01-10", fecha: date("2025-01-10"), tipo: .buy, claseActivo: "FUND", simbolo: "IE00B5BMR087", nombre: "Core S&P 500", shares: 1, price: 500, amount: 500, fee: 0),
            TxSnapshot(fechaISO: "2026-01-10", fecha: date("2026-01-10"), tipo: .transferIn, claseActivo: "CRYPTO", simbolo: "BTC", nombre: "Bitcoin", shares: 0.006666, price: 55033.37, amount: 0, fee: 0),
            TxSnapshot(fechaISO: "2026-12-15", fecha: date("2026-12-15"), tipo: .buy, claseActivo: "FUND", simbolo: "IE00B5BMR087", nombre: "Core S&P 500", shares: 2, price: 750, amount: 1500, fee: 0),
            TxSnapshot(fechaISO: "2026-12-20", fecha: date("2026-12-20"), tipo: .benefitsSaveback, claseActivo: "FUND", simbolo: "IE00B5BMR087", nombre: "Core S&P 500", shares: 0.02, price: 750, amount: 15, fee: 0)
        ]

        let mapeos = [
            ActivoMapeo(
                simbolo: "IE00B5BMR087",
                tickerYahoo: "SXR8.DE",
                divisa: "EUR",
                ultimoPrecio: 760.0,
                fechaCierre: "2026-12-30",
                historicoDiario: [
                    "2025-01-10": 500.0,
                    "2026-11-30": 740.0,
                    "2026-12-15": 750.0,
                    "2026-12-30": 760.0
                ]
            ),
            ActivoMapeo(
                simbolo: "BTC",
                tickerYahoo: "BTC-EUR",
                divisa: "EUR",
                ultimoPrecio: 48_000.0,
                fechaCierre: "2026-12-30",
                historicoDiario: [
                    "2026-01-10": 55_000.0,
                    "2026-11-30": 47_000.0,
                    "2026-12-15": 47_500.0,
                    "2026-12-30": 48_000.0
                ]
            )
        ]

        let ajustes: [String: (modo: ModoAjusteCoste, importeEur: Double)] = [
            "BTC": (.soloTransferencia, 350.0)
        ]

        var mapeoDict: [String: PortfolioEngine.MapeoValoracion] = [:]
        for m in mapeos {
            mapeoDict[m.simbolo] = PortfolioEngine.MapeoValoracion(
                ticker: m.tickerYahoo,
                precio: m.precioEfectivo,
                fechaCierre: m.fechaCierre,
                splits: m.splits
            )
        }

        for includePerks in [false, true] {
            let resumen = PortfolioEngine.calcularResumen(
                transacciones: txs,
                mapeosPorSimbolo: mapeoDict,
                ajustesPorSimbolo: ajustes,
                incluirPerksComoInvertido: includePerks
            )

            let sAll = PortfolioTimeSeriesEngine.computeSeries(
                transacciones: txs,
                range: .all,
                mapeos: mapeos,
                ajustesPorSimbolo: ajustes,
                incluirPerksComoInvertido: includePerks
            )

            #expect(sAll.hasHistory)
            #expect(sAll.points.last?.gananciaPeriodo == sAll.deltaEur)
            #expect(abs((sAll.deltaEur ?? 0) - (resumen.rentabilidadNoRealizadaEur ?? 0)) < 0.02)
        }

        // En 1M, la compra de 1.500 € del 15/12 NO debe inflar la rentabilidad del periodo
        let s1M = PortfolioTimeSeriesEngine.computeSeries(
            transacciones: txs,
            range: .oneMonth,
            mapeos: mapeos,
            ajustesPorSimbolo: ajustes,
            incluirPerksComoInvertido: false
        )
        #expect(s1M.hasHistory)
        #expect(s1M.points.last?.gananciaPeriodo == s1M.deltaEur)
        #expect(abs(s1M.deltaEur ?? 9999) < 200) // muy lejos de los +1.500 € aportados

        // 1D sin velas intradía -> fallback limpio sin NaN
        let s1D = PortfolioTimeSeriesEngine.computeSeries(
            transacciones: txs,
            range: .oneDay,
            mapeos: mapeos,
            ajustesPorSimbolo: ajustes,
            incluirPerksComoInvertido: false
        )
        #expect(s1D.hasHistory)
        #expect(s1D.deltaEur?.isFinite == true)
        #expect(s1D.points.allSatisfy { $0.valorCartera.isFinite && $0.gananciaPeriodo.isFinite })
    }
}
