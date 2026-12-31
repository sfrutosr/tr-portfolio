import Foundation
import Testing
@testable import TRPortfolioCore

@Suite("v1.2.0 — TWR, Treemap Squarified y Exportación Fiscal CSV")
struct Phase5V120Tests {

    private func date(_ iso: String) -> Date {
        let df = DateFormatter()
        df.locale = Locale(identifier: "en_US_POSIX")
        df.timeZone = TimeZone(identifier: "UTC")
        df.dateFormat = "yyyy-MM-dd"
        return df.date(from: iso)!
    }

    // MARK: - TWR (Time-Weighted Return)

    @Test("TWR es independiente del tamaño de las aportaciones DCA entre subperiodos")
    func twrIndependentOfCashFlowSize() {
        // Día 1: compra 10 títulos a 100 € (1.000 €)
        // Día 2: precio sube +10 % a 110 €
        // Día 3: gran aportación DCA de 100 títulos a 110 € (11.000 €)
        // Día 4: precio sube otro +10 % a 121 €
        // TWR exacto esperado: (1.10 * 1.10 - 1) = +21,00 %
        let txs = [
            TxSnapshot(fechaISO: "2026-01-01", fecha: date("2026-01-01"), tipo: .buy, claseActivo: "FUND", simbolo: "IE00B5BMR087", nombre: "S&P 500", shares: 10, price: 100, amount: 1000, fee: 0),
            TxSnapshot(fechaISO: "2026-01-15", fecha: date("2026-01-15"), tipo: .buy, claseActivo: "FUND", simbolo: "IE00B5BMR087", nombre: "S&P 500", shares: 100, price: 110, amount: 11000, fee: 0)
        ]

        let mapeos: [String: PortfolioEngine.MapeoValoracion] = [
            "IE00B5BMR087": PortfolioEngine.MapeoValoracion(
                ticker: "SXR8.DE",
                precio: 121.0,
                fechaCierre: "2026-02-01",
                historicoDiario: [
                    "2026-01-01": 100.0,
                    "2026-01-10": 110.0,
                    "2026-01-15": 110.0,
                    "2026-02-01": 121.0
                ]
            )
        ]

        let twr = TWRCalculator.computePortfolioTWR(transacciones: txs, mapeosPorSimbolo: mapeos)
        #expect(twr.reason == "ok")
        #expect(twr.cumulativePct != nil)
        #expect(abs((twr.cumulativePct ?? 0) - 21.0) < 0.05)
        #expect(twr.annualizedPct?.isFinite == true)
    }

    @Test("TWR aplica splits correctamente y respeta Saveback/Stockperk sin NaN")
    func twrWithSplitsAndSaveback() {
        // Compra 1 acción a 30 € antes de split 3:1 (equivale a 3 acciones a 10 €)
        // Tras el split, cotiza a 12 € (+20 %)
        let txs = [
            TxSnapshot(fechaISO: "2025-03-01", fecha: date("2025-03-01"), tipo: .buy, claseActivo: "STOCK", simbolo: "CNE100000296", nombre: "BYD", shares: 1, price: 30, amount: 30, fee: 0),
            TxSnapshot(fechaISO: "2025-07-01", fecha: date("2025-07-01"), tipo: .benefitsSaveback, claseActivo: "STOCK", simbolo: "CNE100000296", nombre: "BYD", shares: 0.5, price: 12, amount: 6, fee: 0)
        ]
        let splits = [SplitEvento(fecha: "2025-06-10", factor: 3.0, origen: "auto")]
        let mapeos: [String: PortfolioEngine.MapeoValoracion] = [
            "CNE100000296": PortfolioEngine.MapeoValoracion(
                ticker: "BY6.F",
                precio: 12.0,
                fechaCierre: "2025-08-01",
                splits: splits,
                historicoDiario: [
                    "2025-03-01": 10.0,
                    "2025-07-01": 12.0,
                    "2025-08-01": 12.0
                ]
            )
        ]

        // Con Saveback como capital invertido (flujo externo): TWR puro del activo = +20,00 %
        let twrPure = TWRCalculator.computePortfolioTWR(
            transacciones: txs,
            mapeosPorSimbolo: mapeos,
            incluirPerksComoInvertido: true
        )
        #expect(twrPure.reason == "ok")
        #expect(abs((twrPure.cumulativePct ?? 0) - 20.0) < 0.05)

        // Sin Saveback como capital invertido (dinero gratis cuenta como retorno): TWR > 20 %
        let twrWithBonus = TWRCalculator.computePortfolioTWR(
            transacciones: txs,
            mapeosPorSimbolo: mapeos,
            incluirPerksComoInvertido: false
        )
        #expect(twrWithBonus.reason == "ok")
        #expect((twrWithBonus.cumulativePct ?? 0) > 35.0)
    }

    @Test("TWR maneja carteras vacías o sin precios sin NaN ni divisiones por cero")
    func twrEdgeCases() {
        let empty = TWRCalculator.computePortfolioTWR(transacciones: [], mapeosPorSimbolo: [:])
        #expect(empty.cumulativePct == nil)
        #expect(empty.annualizedPct == nil)

        let txs = [
            TxSnapshot(fechaISO: "2026-01-01", fecha: date("2026-01-01"), tipo: .buy, claseActivo: "STOCK", simbolo: "TEST", nombre: "Test", shares: 1, price: 100, amount: 100, fee: 0)
        ]
        let noPrice = TWRCalculator.computePortfolioTWR(transacciones: txs, mapeosPorSimbolo: [:])
        #expect(noPrice.cumulativePct == nil)
        #expect(noPrice.reason == "no_market_value")
    }

    // MARK: - Treemap Squarified

    @Test("Treemap squarified cubre exactamente el área del contenedor sin NaN ni solapamientos negativos")
    func treemapLayoutAreaAndBounds() {
        let items = [
            TreemapInput(id: "SP500", weight: 1500),
            TreemapInput(id: "AAPL", weight: 500),
            TreemapInput(id: "GOLD", weight: 300),
            TreemapInput(id: "MSFT", weight: 150),
            TreemapInput(id: "BTC", weight: 50)
        ]

        let width = 800.0
        let height = 400.0
        let rects = TreemapEngine.layout(items: items, width: width, height: height)

        #expect(rects.count == 5)
        var areaSum = 0.0
        var weightPctSum = 0.0
        for r in rects {
            #expect(r.x.isFinite && r.y.isFinite && r.width.isFinite && r.height.isFinite)
            #expect(r.x >= -1e-6 && r.y >= -1e-6)
            #expect(r.width > 0 && r.height > 0)
            #expect(r.x + r.width <= width + 1e-4)
            #expect(r.y + r.height <= height + 1e-4)
            areaSum += r.width * r.height
            weightPctSum += r.weightPct
        }

        #expect(abs(areaSum - (width * height)) < 1.0)
        #expect(abs(weightPctSum - 100.0) < 0.01)

        // El activo más grande ocupa el mayor área (60 % del total)
        let sp = rects.first { $0.id == "SP500" }
        #expect(sp != nil)
        #expect(abs((sp!.width * sp!.height) / (width * height) - 0.60) < 0.01)
    }

    @Test("Treemap descarta pesos cero/negativos/NaN y contenedores nulos sin división por cero")
    func treemapInvalidInputs() {
        let badItems = [
            TreemapInput(id: "ZERO", weight: 0),
            TreemapInput(id: "NEG", weight: -100),
            TreemapInput(id: "NAN", weight: .nan),
            TreemapInput(id: "INF", weight: .infinity)
        ]
        #expect(TreemapEngine.layout(items: badItems, width: 600, height: 300).isEmpty)
        #expect(TreemapEngine.layout(items: [TreemapInput(id: "OK", weight: 100)], width: 0, height: 300).isEmpty)
        #expect(TreemapEngine.layout(items: [TreemapInput(id: "OK", weight: 100)], width: 600, height: .nan).isEmpty)
    }

    // MARK: - Exportación Fiscal CSV

    @Test("Exportación fiscal CSV genera ventas FIFO y resumen de dividendos e intereses")
    func fiscalCSVExport() {
        let txs = [
            TxSnapshot(fechaISO: "2025-01-10", fecha: date("2025-01-10"), tipo: .buy, claseActivo: "STOCK", simbolo: "US0378331005", nombre: "Apple, Inc.", shares: 10, price: 100, amount: 1000, fee: 1),
            TxSnapshot(fechaISO: "2026-04-20", fecha: date("2026-04-20"), tipo: .sell, claseActivo: "STOCK", simbolo: "US0378331005", nombre: "Apple, Inc.", shares: 4, price: 150, amount: 600, fee: 1),
            TxSnapshot(fechaISO: "2026-05-15", fecha: date("2026-05-15"), tipo: .dividend, claseActivo: "STOCK", simbolo: "US0378331005", nombre: "Apple, Inc.", shares: 0, price: 0, amount: 25, fee: 0, tax: 3.75),
            TxSnapshot(fechaISO: "2026-06-01", fecha: date("2026-06-01"), tipo: .interestPayment, claseActivo: "CASH", simbolo: "EUR", nombre: "Intereses", shares: 0, price: 0, amount: 12.50, fee: 0, tax: 2.38)
        ]

        let report = FiscalReportEngine.computeReport(transacciones: txs, selectedYear: 2026, mapeosPorSimbolo: [:])
        let csv = FiscalExportEngine.generateCSV(report: report, profileName: "Cartera Familiar")

        #expect(csv.contains("VENTAS CERRADAS (FIFO)"))
        #expect(csv.contains("\"Apple, Inc.\""))
        #expect(csv.contains("US0378331005"))
        #expect(csv.contains("TOTAL FIFO"))
        #expect(csv.contains("RESUMEN DE INGRESOS PASIVOS"))
        #expect(csv.contains("Dividendos,1,25.00,3.75,21.25"))
        #expect(csv.contains("Intereses de liquidez,1,12.50,2.38,10.12"))
    }
}
