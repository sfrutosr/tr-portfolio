import Foundation
import Testing
@testable import TRPortfolioCore

@Suite("Fase 3 — Fiscalidad FIFO, Rebalanceo, Simulador 60 años e Ingresos pasivos")
struct Phase3EngineTests {

    private func date(_ iso: String) -> Date {
        let df = DateFormatter()
        df.locale = Locale(identifier: "en_US_POSIX")
        df.timeZone = TimeZone(identifier: "UTC")
        df.dateFormat = "yyyy-MM-dd"
        return df.date(from: iso)!
    }

    @Test("Fiscalidad FIFO calcula correctamente lotes, splits, comisiones y evita NaN sin ventas")
    func fiscalFIFOCalculation() {
        // Caso 1: Perfil sin ventas ni dividendos -> 0 sin NaN
        let emptyReport = FiscalReportEngine.computeReport(
            transacciones: [],
            selectedYear: nil,
            mapeosPorSimbolo: [:]
        )
        #expect(emptyReport.closedSales.isEmpty)
        #expect(emptyReport.totalCapitalGain == 0)
        #expect(emptyReport.passiveTotalGross == 0)

        // Caso 2: 2 lotes FIFO + comisiones + dividendo + interés
        // Lote 1: 10 @ 100 € (com 1 €), Lote 2: 10 @ 120 € (com 1 €)
        // Venta: 15 @ 150 € = 2.250 € (com venta 1 €)
        // Lote 1 vendido completo: adq = 1001, transm = 1500 - 0.6667 = 1499.33 -> res = +498.33
        // Lote 2 vendido 5 de 10: adq = 600.50, transm = 750 - 0.3333 = 749.67 -> res = +149.17
        // Total ganancia neta de comisiones = 650 - 2.50 = 647.50 €
        let txs = [
            TxSnapshot(fechaISO: "2024-03-01", fecha: date("2024-03-01"), tipo: .buy, claseActivo: "STOCK", simbolo: "US0378331005", nombre: "Apple", shares: 10, price: 100, amount: 1000, fee: 1),
            TxSnapshot(fechaISO: "2024-06-01", fecha: date("2024-06-01"), tipo: .buy, claseActivo: "STOCK", simbolo: "US0378331005", nombre: "Apple", shares: 10, price: 120, amount: 1200, fee: 1),
            TxSnapshot(fechaISO: "2025-05-10", fecha: date("2025-05-10"), tipo: .sell, claseActivo: "STOCK", simbolo: "US0378331005", nombre: "Apple", shares: 15, price: 150, amount: 2250, fee: 1),
            TxSnapshot(fechaISO: "2025-08-15", fecha: date("2025-08-15"), tipo: .dividend, claseActivo: "STOCK", simbolo: "US0378331005", nombre: "Apple", shares: 0, price: 0, amount: 12.50, fee: 0, tax: 1.88),
            TxSnapshot(fechaISO: "2025-09-30", fecha: date("2025-09-30"), tipo: .interestPayment, claseActivo: "CASH", simbolo: "", nombre: "Intereses", shares: 0, price: 0, amount: 8.00, fee: 0, tax: 1.52)
        ]

        let report2025 = FiscalReportEngine.computeReport(
            transacciones: txs,
            selectedYear: 2025,
            mapeosPorSimbolo: [:]
        )

        #expect(report2025.closedSales.count == 2)
        #expect(abs(report2025.totalCapitalGain - 647.50) < 0.02)
        #expect(report2025.dividendsGross == 12.50)
        #expect(report2025.dividendsTax == 1.88)
        #expect(report2025.interestGross == 8.00)
        #expect(report2025.passiveTotalGross == 20.50)
    }

    @Test("Rebalanceo sugiere aportaciones solo mediante nuevas compras y valida suma 100 %")
    func rebalanceBuyOnlyPlan() {
        let posA = PosicionAgregada(
            simbolo: "ETF_A", nombre: "S&P 500", tickerYahoo: "SXR8.DE", claseActivo: "FUND",
            participaciones: 1, precioMedioCompra: 800, capitalInvertido: 800, comisiones: 0,
            precioActual: 800, fechaCierre: "2026-12-30", divisaOriginal: "EUR", tasaCambioAplicada: nil,
            valorActual: 800, rentabilidadEur: 0, rentabilidadPct: 0, pesoCarteraPct: 80,
            factorSplitCombinado: 1, costeAjustadoManual: false, costeOriginalSinAjuste: 800, tieneTransferenciaSinImporte: false
        )
        let posB = PosicionAgregada(
            simbolo: "ETF_B", nombre: "Oro", tickerYahoo: "PPFB.DE", claseActivo: "FUND",
            participaciones: 1, precioMedioCompra: 200, capitalInvertido: 200, comisiones: 0,
            precioActual: 200, fechaCierre: "2026-12-30", divisaOriginal: "EUR", tasaCambioAplicada: nil,
            valorActual: 200, rentabilidadEur: 0, rentabilidadPct: 0, pesoCarteraPct: 20,
            factorSplitCombinado: 1, costeAjustadoManual: false, costeOriginalSinAjuste: 200, tieneTransferenciaSinImporte: false
        )

        // Queremos 50/50 con 500 € nuevos -> total futuro 1.500 € (750 cada uno).
        // A ya tiene 800 (déficit 0), B tiene 200 (déficit 550) => los 500 € deben ir 100 % a B!
        let plan = RebalanceEngine.computePlan(
            posiciones: [posA, posB],
            objetivosPorSimbolo: ["ETF_A": 50, "ETF_B": 50],
            nuevaAportacionEur: 500
        )

        #expect(plan.isTargetSumValid)
        #expect(plan.totalPesoObjetivoPct == 100)
        let rowA = plan.rows.first { $0.simbolo == "ETF_A" }
        let rowB = plan.rows.first { $0.simbolo == "ETF_B" }
        #expect(rowA?.aportacionRecomendadaEur == 0)
        #expect(rowB?.aportacionRecomendadaEur == 500)
    }

    @Test("Simulador soporta hasta 60 años sin NaN y respeta límites")
    func simulator60Years() {
        let p60 = SimulatorEngine.computeProjection(
            initialCapital: 3500,
            monthlyContribution: 200,
            annualRatePct: 7.0,
            years: 60,
            startYear: 2026
        )
        #expect(p60.horizon == 60)
        #expect(p60.points.count == 61)
        #expect(p60.points.last?.calendarYear == 2086)
        #expect(p60.finalValue > p60.finalContributed)
        #expect(p60.finalValue.isFinite)

        let clamped = SimulatorEngine.computeProjection(
            initialCapital: 0,
            monthlyContribution: 0,
            annualRatePct: 0,
            years: 90
        )
        #expect(clamped.horizon == 60)
        #expect(clamped.finalValue == 0)
        #expect(clamped.compoundGainPct == 0)
    }

    @Test("Ingresos pasivos agrupa por mes y año con media mensual correcta")
    func passiveIncomeGrouping() {
        let empty = PassiveIncomeEngine.computeReport(transacciones: [])
        #expect(!empty.hasData)
        #expect(empty.years.isEmpty)

        let txs = [
            TxSnapshot(fechaISO: "2024-03-15", fecha: date("2024-03-15"), tipo: .dividend, claseActivo: "STOCK", simbolo: "US0378331005", nombre: "Apple", shares: 0, price: 0, amount: 12.0, fee: 0),
            TxSnapshot(fechaISO: "2024-06-30", fecha: date("2024-06-30"), tipo: .interestPayment, claseActivo: "CASH", simbolo: "", nombre: "Intereses", shares: 0, price: 0, amount: 24.0, fee: 0),
            TxSnapshot(fechaISO: "2025-03-15", fecha: date("2025-03-15"), tipo: .dividend, claseActivo: "STOCK", simbolo: "US0378331005", nombre: "Apple", shares: 0, price: 0, amount: 18.0, fee: 0)
        ]

        let report = PassiveIncomeEngine.computeReport(transacciones: txs, referenceDate: date("2026-06-15"))
        #expect(report.hasData)
        #expect(report.years.count == 2)
        let y2024 = report.years.first { $0.year == 2024 }
        #expect(y2024?.dividendsTotal == 12.0)
        #expect(y2024?.interestTotal == 24.0)
        #expect(y2024?.total == 36.0)
        #expect(y2024?.avgMonthly == 3.0) // 36 / 12
    }

    @Test("Ordenación de posiciones soporta todas las columnas, inversión asc/desc y deja nils al final")
    func positionsSortingAllColumns() {
        func makePos(_ sym: String, _ name: String, sh: Double, price: Double?, inv: Double, mv: Double?, pnl: Double?) -> PosicionAgregada {
            PosicionAgregada(
                simbolo: sym, nombre: name, tickerYahoo: sym, claseActivo: "STOCK",
                participaciones: sh, precioMedioCompra: inv / max(sh, 1), capitalInvertido: inv, comisiones: 0,
                precioActual: price, fechaCierre: nil, divisaOriginal: "EUR", tasaCambioAplicada: nil,
                valorActual: mv, rentabilidadEur: pnl, rentabilidadPct: nil, pesoCarteraPct: 0,
                factorSplitCombinado: 1, costeAjustadoManual: false, costeOriginalSinAjuste: inv, tieneTransferenciaSinImporte: false
            )
        }

        let items = [
            makePos("B", "Microsoft", sh: 5, price: 400, inv: 1800, mv: 2000, pnl: 200),
            makePos("A", "Apple", sh: 10, price: 200, inv: 1500, mv: 2500, pnl: 1000),
            makePos("C", "SinPrecio", sh: 2, price: nil, inv: 300, mv: nil, pnl: nil)
        ]

        // Activo A->Z y Z->A
        #expect(PositionSortColumn.activo.defaultAscending == true)
        #expect(PositionSortColumn.valorActual.defaultAscending == false)
        let byNameAsc = PortfolioEngine.ordenarPosiciones(items, por: .activo, ascendente: true)
        #expect(byNameAsc.map(\.nombre) == ["Apple", "Microsoft", "SinPrecio"])
        let byNameDesc = PortfolioEngine.ordenarPosiciones(items, por: .activo, ascendente: false)
        #expect(byNameDesc.map(\.nombre) == ["SinPrecio", "Microsoft", "Apple"])

        // Valor actual descendente (por defecto) -> nil siempre al final
        let byValDesc = PortfolioEngine.ordenarPosiciones(items, por: .valorActual, ascendente: false)
        #expect(byValDesc.map(\.simbolo) == ["A", "B", "C"])
        // Valor actual ascendente -> nil sigue al final
        let byValAsc = PortfolioEngine.ordenarPosiciones(items, por: .valorActual, ascendente: true)
        #expect(byValAsc.map(\.simbolo) == ["B", "A", "C"])

        // Títulos descendente
        let byShares = PortfolioEngine.ordenarPosiciones(items, por: .participaciones, ascendente: false)
        #expect(byShares.map(\.simbolo) == ["A", "B", "C"])

        // Precio actual descendente
        let byPrice = PortfolioEngine.ordenarPosiciones(items, por: .precioActual, ascendente: false)
        #expect(byPrice.map(\.simbolo) == ["B", "A", "C"])

        // Capital invertido descendente
        let byInv = PortfolioEngine.ordenarPosiciones(items, por: .capitalInvertido, ascendente: false)
        #expect(byInv.map(\.simbolo) == ["B", "A", "C"])

        // Rentabilidad descendente
        let byPnL = PortfolioEngine.ordenarPosiciones(items, por: .rentabilidad, ascendente: false)
        #expect(byPnL.map(\.simbolo) == ["A", "B", "C"])
    }
}
