import Foundation
import Testing
@testable import TRPortfolioCore

@Suite("v1.5.0 — Dashboard unificado (Objetivo, Market Ticker, Mini-Posiciones y Dividendos YTD)")
struct Phase8V150DashboardTests {

    @Test("PortfolioGoalEngine calcula progreso correctamente y evita divisiones por cero o NaN")
    func goalProgressCalculationsAndEdgeCases() {
        // 1. Progreso normal
        let normal = PortfolioGoalEngine.computeProgress(currentValue: 3_500.0, targetAmount: 10_000.0)
        #expect(normal.isConfigured == true)
        #expect(normal.isReached == false)
        #expect(normal.progressPct == 35.0)
        #expect(abs(normal.clampedRatio - 0.35) < 1e-6)
        #expect(normal.remainingEur == 6_500.0)

        // 2. Objetivo en 0 (sin división por cero)
        let zeroTarget = PortfolioGoalEngine.computeProgress(currentValue: 5_000.0, targetAmount: 0.0)
        #expect(zeroTarget.isConfigured == false)
        #expect(zeroTarget.isReached == false)
        #expect(zeroTarget.progressPct == 0.0)
        #expect(zeroTarget.clampedRatio == 0.0)
        #expect(zeroTarget.remainingEur == 0.0)
        #expect(zeroTarget.progressPct.isFinite)

        // 3. Objetivo negativo o NaN / infinito
        let negTarget = PortfolioGoalEngine.computeProgress(currentValue: 2_000.0, targetAmount: -500.0)
        #expect(negTarget.isConfigured == false)
        #expect(negTarget.progressPct == 0.0)

        let nanInputs = PortfolioGoalEngine.computeProgress(currentValue: .nan, targetAmount: .infinity)
        #expect(nanInputs.isConfigured == false)
        #expect(nanInputs.currentValueEur == 0.0)
        #expect(nanInputs.progressPct == 0.0)

        // 4. Patrimonio nil o 0 con meta válida
        let emptyWealth = PortfolioGoalEngine.computeProgress(currentValue: nil, targetAmount: 25_000.0)
        #expect(emptyWealth.isConfigured == true)
        #expect(emptyWealth.isReached == false)
        #expect(emptyWealth.progressPct == 0.0)
        #expect(emptyWealth.clampedRatio == 0.0)
        #expect(emptyWealth.remainingEur == 25_000.0)

        // 5. Objetivo superado (> 100 %): barra acotada a 1.0 y restante = 0
        let exceeded = PortfolioGoalEngine.computeProgress(currentValue: 12_500.0, targetAmount: 10_000.0)
        #expect(exceeded.isConfigured == true)
        #expect(exceeded.isReached == true)
        #expect(exceeded.progressPct == 125.0)
        #expect(exceeded.clampedRatio == 1.0)
        #expect(exceeded.remainingEur == 0.0)
    }

    @Test("MarketTickerEngine filtra NaN/nil y calcula variación porcentual diaria")
    func marketTickerExtractionAndFormatting() {
        let quote = MarketTickerEngine.extractQuote(
            instrument: .sp500,
            tickerUsed: "^GSPC",
            closes: [5_800.0, nil, .nan, 5_916.0],
            regularMarketPrice: 5_916.0,
            previousClose: 5_800.0,
            currency: "USD"
        )
        #expect(quote != nil)
        #expect(quote?.price == 5_916.0)
        #expect(quote?.changePct == 2.0)
        #expect(quote?.formattedPrice(lang: .es) == "5.916")
        #expect(quote?.formattedPrice(lang: .en) == "5,916")

        let fx = MarketTickerEngine.extractQuote(
            instrument: .eurusd,
            tickerUsed: "EURUSD=X",
            closes: [1.0800, 1.0854],
            regularMarketPrice: nil,
            previousClose: nil,
            currency: "USD"
        )
        #expect(fx != nil)
        #expect(fx?.changePct == 0.5)
        #expect(fx?.formattedPrice(lang: .es) == "1,0854")
        #expect(fx?.formattedPrice(lang: .en) == "1.0854")

        let invalid = MarketTickerEngine.extractQuote(
            instrument: .oil,
            tickerUsed: "CL=F",
            closes: [nil, .nan, -10.0],
            regularMarketPrice: .nan,
            previousClose: nil,
            currency: "USD"
        )
        #expect(invalid == nil)
    }

    @Test("ResumenCartera calcula Dividendos YTD separándolos del total histórico")
    func dividendsYTDCalculation() {
        let df = DateFormatter()
        df.locale = Locale(identifier: "en_US_POSIX")
        df.timeZone = TimeZone(identifier: "UTC")
        df.dateFormat = "yyyy-MM-dd"

        let d2025 = df.date(from: "2025-06-15")!
        let d2026a = df.date(from: "2026-03-10")!
        let d2026b = df.date(from: "2026-09-12")!
        let ref2026 = df.date(from: "2026-12-31")!

        let txs: [TxSnapshot] = [
            TxSnapshot(fechaISO: "2025-06-15", fecha: d2025, tipo: .dividend, simbolo: "US0378331005", nombre: "Apple", shares: 0, price: 0, amount: 42.50, fee: 0),
            TxSnapshot(fechaISO: "2026-03-10", fecha: d2026a, tipo: .dividend, simbolo: "US0378331005", nombre: "Apple", shares: 0, price: 0, amount: 18.25, fee: 0),
            TxSnapshot(fechaISO: "2026-09-12", fecha: d2026b, tipo: .dividend, simbolo: "US5949181045", nombre: "Microsoft", shares: 0, price: 0, amount: 31.75, fee: 0)
        ]

        let resumen = PortfolioEngine.calcularResumen(
            transacciones: txs,
            mapeosPorSimbolo: [:],
            referenceDate: ref2026
        )

        #expect(resumen.dividendosTotales == 92.50)
        #expect(resumen.dividendosYTD == 50.00)
    }

    @Test("DashboardPositionsSortOption ordena correctamente por peso, movimiento diario y rentabilidad")
    func dashboardMiniPositionsSorting() {
        let p1 = PosicionAgregada(
            simbolo: "A", nombre: "Alpha", tickerYahoo: "ALP.DE", claseActivo: "STOCK",
            participaciones: 10, precioMedioCompra: 100, capitalInvertido: 1000, comisiones: 0,
            precioActual: 110, fechaCierre: nil, divisaOriginal: "EUR", tasaCambioAplicada: nil,
            valorActual: 1100, rentabilidadEur: 100, rentabilidadPct: 10.0, pesoCarteraPct: 55.0,
            factorSplitCombinado: 1, costeAjustadoManual: false, costeOriginalSinAjuste: 1000, tieneTransferenciaSinImporte: false
        )
        let p2 = PosicionAgregada(
            simbolo: "B", nombre: "Beta", tickerYahoo: "BET.DE", claseActivo: "STOCK",
            participaciones: 5, precioMedioCompra: 100, capitalInvertido: 500, comisiones: 0,
            precioActual: 150, fechaCierre: nil, divisaOriginal: "EUR", tasaCambioAplicada: nil,
            valorActual: 750, rentabilidadEur: 250, rentabilidadPct: 50.0, pesoCarteraPct: 45.0,
            factorSplitCombinado: 1, costeAjustadoManual: false, costeOriginalSinAjuste: 500, tieneTransferenciaSinImporte: false
        )

        let byWeight = DashboardPositionsSortOption.sort([p2, p1], by: .weight) { _ in nil }
        #expect(byWeight.map(\.simbolo) == ["A", "B"])

        let byReturn = DashboardPositionsSortOption.sort([p1, p2], by: .returnPct) { _ in nil }
        #expect(byReturn.map(\.simbolo) == ["B", "A"])

        let dailyMap: [String: Double] = ["A": -0.5, "B": 3.2]
        let byDaily = DashboardPositionsSortOption.sort([p1, p2], by: .dailyMove) { dailyMap[$0.simbolo] }
        #expect(byDaily.map(\.simbolo) == ["B", "A"])
    }

    @Test("Simulador calcula ajuste por inflación (2,5 %), multiplicador y barra de proporción sin NaN")
    func simulatorInflationMultiplierAndProportions() {
        let nominal = SimulatorEngine.computeProjection(
            initialCapital: 10_000,
            monthlyContribution: 200,
            annualRatePct: 7.0,
            years: 20,
            annualInflationPct: 0.0,
            startYear: 2027
        )
        let real = SimulatorEngine.computeProjection(
            initialCapital: 10_000,
            monthlyContribution: 200,
            annualRatePct: 7.0,
            years: 20,
            annualInflationPct: 2.5,
            startYear: 2027
        )

        #expect(nominal.inflationAdjusted == false)
        #expect(real.inflationAdjusted == true)
        #expect(real.finalValue < nominal.finalValue)
        #expect(abs(real.finalNominalValue - nominal.finalValue) < 0.05)
        #expect(nominal.wealthMultiplier > 2.0)
        #expect(real.wealthMultiplier > 1.0 && real.wealthMultiplier < nominal.wealthMultiplier)
        #expect(abs((real.contributedSharePct + real.compoundSharePct) - 100.0) < 0.05)

        // Sin capital inicial ni aportaciones (evitar división por cero)
        let empty = SimulatorEngine.computeProjection(
            initialCapital: 0,
            monthlyContribution: 0,
            annualRatePct: 7.0,
            years: 10,
            annualInflationPct: 2.5,
            startYear: 2027
        )
        #expect(empty.wealthMultiplier == 0)
        #expect(empty.contributedSharePct == 0)
        #expect(empty.compoundSharePct == 0)
        #expect(empty.finalValue.isFinite)
    }
}
