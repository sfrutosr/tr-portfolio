import Foundation
import Testing
@testable import TRPortfolioCore

@Suite("v1.3.0 — Drawdown, Exposición Divisa/Tipo, Previsualización CSV y SemVer")
struct Phase6V130Tests {

    private func date(_ iso: String) -> Date {
        let df = DateFormatter()
        df.locale = Locale(identifier: "en_US_POSIX")
        df.timeZone = TimeZone(identifier: "UTC")
        df.dateFormat = "yyyy-MM-dd"
        return df.date(from: iso)!
    }

    // MARK: - 1. Drawdown máximo y recuperación actual (ATH)

    @Test("Drawdown máximo detecta pico-valle exacto y distancia actual al ATH")
    func drawdownPeakTroughAndRecovery() {
        let curve: [(dateISO: String, value: Double)] = [
            ("2026-01-01", 100.0),
            ("2026-02-01", 120.0), // pico
            ("2026-03-01", 90.0),  // valle (-25,00 %)
            ("2026-04-01", 114.0)  // recuperación parcial (-5,00 % desde ATH)
        ]

        let dd = DrawdownEngine.compute(fromWealthCurve: curve)
        #expect(dd.hasData)
        #expect(dd.maxDrawdownPct == -25.0)
        #expect(dd.currentDrawdownPct == -5.0)
        #expect(dd.peakDateISO == "2026-02-01")
        #expect(dd.troughDateISO == "2026-03-01")
        #expect(!dd.isAtAllTimeHigh)

        // Tras superar el máximo previo -> mantiene maxDrawdown=-25 % pero marca ATH (0 %)
        let recovered = DrawdownEngine.compute(fromWealthCurve: curve + [("2026-05-01", 130.0)])
        #expect(recovered.maxDrawdownPct == -25.0)
        #expect(recovered.currentDrawdownPct == 0.0)
        #expect(recovered.isAtAllTimeHigh)
    }

    @Test("Drawdown en cartera con aportaciones DCA ignora escalones de compra y evita NaN")
    func portfolioDrawdownDCAProof() {
        let txs = [
            TxSnapshot(fechaISO: "2026-01-01", fecha: date("2026-01-01"), tipo: .buy, claseActivo: "FUND", simbolo: "IE00B5BMR087", nombre: "S&P 500", shares: 10, price: 100, amount: 1000, fee: 0),
            TxSnapshot(fechaISO: "2026-02-15", fecha: date("2026-02-15"), tipo: .buy, claseActivo: "FUND", simbolo: "IE00B5BMR087", nombre: "S&P 500", shares: 50, price: 80, amount: 4000, fee: 0)
        ]
        let mapeos: [String: PortfolioEngine.MapeoValoracion] = [
            "IE00B5BMR087": PortfolioEngine.MapeoValoracion(
                ticker: "SXR8.DE",
                precio: 90.0,
                fechaCierre: "2026-03-01",
                historicoDiario: [
                    "2026-01-01": 100.0,
                    "2026-02-15": 80.0, // caída del -20 % del activo
                    "2026-03-01": 90.0  // recuperación a -10 % desde el pico
                ]
            )
        ]

        let dd = DrawdownEngine.computePortfolioDrawdown(transacciones: txs, mapeosPorSimbolo: mapeos)
        #expect(dd.hasData)
        #expect(abs((dd.maxDrawdownPct ?? 0) - (-20.0)) < 0.05)
        #expect(abs((dd.currentDrawdownPct ?? 0) - (-10.0)) < 0.05)

        // Cartera vacía -> sin NaN
        let empty = DrawdownEngine.computePortfolioDrawdown(transacciones: [], mapeosPorSimbolo: [:])
        #expect(!empty.hasData)
        #expect(empty.maxDrawdownPct == nil)
    }

    // MARK: - 2. Exposición por Divisa y Tipo de Activo

    @Test("Clasifica automáticamente ETF, Acciones, Cripto y Materias primas / Oro respetando overrides")
    func exposureClassificationAndBreakdown() {
        #expect(ExposureEngine.classifyAssetType(simbolo: "IE00B5BMR087", nombre: "Core S&P 500 USD (Acc)", claseActivo: "FUND") == .etf)
        #expect(ExposureEngine.classifyAssetType(simbolo: "IE00B4ND3602", nombre: "Physical Gold USD (Acc)", claseActivo: "FUND") == .materiasPrimas)
        #expect(ExposureEngine.classifyAssetType(simbolo: "BTC", nombre: "Bitcoin", claseActivo: "CRYPTO") == .cripto)
        #expect(ExposureEngine.classifyAssetType(simbolo: "US0378331005", nombre: "Apple", claseActivo: "STOCK") == .acciones)

        // Override manual prevalece
        #expect(ExposureEngine.classifyAssetType(simbolo: "IE00B4ND3602", nombre: "Physical Gold USD (Acc)", claseActivo: "FUND", override: .etf) == .etf)

        let pos = [
            PosicionAgregada(simbolo: "IE00B5BMR087", nombre: "Core S&P 500 USD (Acc)", tickerYahoo: "SXR8.DE", claseActivo: "FUND", participaciones: 1, precioMedioCompra: 500, capitalInvertido: 500, comisiones: 0, precioActual: 500, fechaCierre: "2026-12-30", divisaOriginal: "EUR", tasaCambioAplicada: nil, valorActual: 500, rentabilidadEur: 0, rentabilidadPct: 0, pesoCarteraPct: 50, factorSplitCombinado: 1, costeAjustadoManual: false, costeOriginalSinAjuste: 500, tieneTransferenciaSinImporte: false),
            PosicionAgregada(simbolo: "IE00B4ND3602", nombre: "Physical Gold USD (Acc)", tickerYahoo: "PPFB.DE", claseActivo: "FUND", participaciones: 1, precioMedioCompra: 200, capitalInvertido: 200, comisiones: 0, precioActual: 200, fechaCierre: "2026-12-30", divisaOriginal: "EUR", tasaCambioAplicada: nil, valorActual: 200, rentabilidadEur: 0, rentabilidadPct: 0, pesoCarteraPct: 20, factorSplitCombinado: 1, costeAjustadoManual: false, costeOriginalSinAjuste: 200, tieneTransferenciaSinImporte: false),
            PosicionAgregada(simbolo: "US0378331005", nombre: "Apple", tickerYahoo: "AAPL", claseActivo: "STOCK", participaciones: 1, precioMedioCompra: 200, capitalInvertido: 200, comisiones: 0, precioActual: 200, fechaCierre: "2026-12-30", divisaOriginal: "USD", tasaCambioAplicada: 0.94, valorActual: 200, rentabilidadEur: 0, rentabilidadPct: 0, pesoCarteraPct: 20, factorSplitCombinado: 1, costeAjustadoManual: false, costeOriginalSinAjuste: 200, tieneTransferenciaSinImporte: false),
            PosicionAgregada(simbolo: "BTC", nombre: "Bitcoin", tickerYahoo: "BTC-EUR", claseActivo: "CRYPTO", participaciones: 0.01, precioMedioCompra: 10000, capitalInvertido: 100, comisiones: 0, precioActual: 10000, fechaCierre: "2026-12-30", divisaOriginal: "EUR", tasaCambioAplicada: nil, valorActual: 100, rentabilidadEur: 0, rentabilidadPct: 0, pesoCarteraPct: 10, factorSplitCombinado: 1, costeAjustadoManual: false, costeOriginalSinAjuste: 100, tieneTransferenciaSinImporte: false)
        ]

        let exp = ExposureEngine.computeExposure(posiciones: pos)
        #expect(exp.totalValueEur == 1000.0)
        #expect(exp.byCurrency.first?.id == "EUR")
        #expect(exp.byCurrency.first?.percentage == 80.0)
        #expect(exp.byCurrency.last?.id == "USD")
        #expect(exp.byCurrency.last?.percentage == 20.0)
        #expect(exp.byAssetType.count == 4)
        #expect(abs(exp.byAssetType.reduce(0) { $0 + $1.percentage } - 100.0) < 0.01)

        // Cartera vacía -> sin NaN
        let empty = ExposureEngine.computeExposure(posiciones: [])
        #expect(empty.byCurrency.isEmpty)
        #expect(empty.byAssetType.isEmpty)
    }

    // MARK: - 3. Comparación Semántica de Versiones (GitHub Releases)

    @Test("Comparador de versiones semánticas maneja v1.3.0 vs v1.4.0, 1.10.0 vs 1.9.9 y prefijos v")
    func semanticVersionComparison() {
        #expect(AppVersionComparator.isNewer("v1.4.0", than: "1.3.0"))
        #expect(AppVersionComparator.isNewer("1.3.1", than: "v1.3.0"))
        #expect(AppVersionComparator.isNewer("v2.0.0", than: "1.9.9"))
        #expect(AppVersionComparator.isNewer("v1.10.0", than: "1.9.9"))

        #expect(!AppVersionComparator.isNewer("v1.3.0", than: "1.3.0"))
        #expect(!AppVersionComparator.isNewer("1.2.9", than: "1.3.0"))
        #expect(!AppVersionComparator.isNewer("v1.3.0-beta.1", than: "1.3.0"))
        #expect(!AppVersionComparator.isNewer("invalid", than: "1.3.0"))
    }

    // MARK: - 4. Previsualización CSV con detección de duplicados e incidencias sin mutar BD

    @Test("previewImport detecta nuevas, duplicadas y filas incompletas sin alterar la base de datos")
    func csvPreviewDetectsConflictsAndIssues() {
        let perfil = Perfil(nombre: "Test")
        var db = PortfolioDatabase(perfiles: [perfil])

        let csv1 = """
        transaction_id,date,category,type,asset_class,name,symbol,shares,price,amount,fee,tax,currency
        tx-1,2026-01-10,TRADING,BUY,STOCK,Apple,US0378331005,1,200,-200,1,0,EUR
        """
        let p1 = CSVImporter.previewImport(files: [("a.csv", csv1)], perfilID: perfil.id, database: db)
        #expect(p1.nuevasTransacciones.count == 1)
        #expect(db.transacciones.isEmpty) // todavía no confirmada

        _ = CSVImporter.commitPreview(p1, perfilID: perfil.id, database: &db)
        #expect(db.transacciones.count == 1)

        // Segundo archivo con 1 duplicada, 1 nueva, 1 fila con fecha mala y 1 compra sin ISIN
        let csv2 = """
        transaction_id,date,category,type,asset_class,name,symbol,shares,price,amount,fee,tax,currency
        tx-1,2026-01-10,TRADING,BUY,STOCK,Apple,US0378331005,1,200,-200,1,0,EUR
        tx-2,2026-02-10,TRADING,BUY,STOCK,Apple,US0378331005,1,210,-210,1,0,EUR
        tx-bad-date,fecha-invalida,TRADING,BUY,STOCK,Apple,US0378331005,1,210,-210,0,0,EUR
        tx-no-isin,2026-02-12,TRADING,BUY,STOCK,Desconocido,,1,50,-50,0,0,EUR
        tx-card,2026-02-15,CARD,CARD_TRANSACTION,,Supermercado,,,0,-25,0,0,EUR
        """
        let p2 = CSVImporter.previewImport(files: [("b.csv", csv2)], perfilID: perfil.id, database: db)
        #expect(p2.nuevasTransacciones.count == 1)
        #expect(p2.duplicadasOmitidas == 1)
        #expect(p2.incidencias.count == 2)
        #expect(p2.filasNoInversionOmitidas == 1)
        #expect(db.transacciones.count == 1) // sin mutar hasta confirmar
    }
}
