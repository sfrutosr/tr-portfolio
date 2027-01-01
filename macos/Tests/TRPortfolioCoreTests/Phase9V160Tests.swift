import Foundation
import Testing
@testable import TRPortfolioCore

@Suite("v1.6.0 — Cartera Demo (+55 movs, 3 años), Notas por activo y coherencia financiera")
struct Phase9V160Tests {

    @Test("La cartera Demo tiene >= 50 operaciones, compras y ventas, >= 2 años y cero NaN en XIRR, TWR, FIFO y Drawdown")
    func demoPortfolioIntegrityAndFinancialEngines() {
        let bundle = DemoPortfolioGenerator.generate(lang: .es)
        let db = bundle.database
        let txs = db.transacciones

        // Requisitos estructurales mínimos
        #expect(txs.count >= 55)
        #expect(db.perfiles.count == 1)
        #expect(db.mapeos.count >= 8)
        #expect(bundle.goalAmountEur == 25_000.0)

        let buys = txs.filter { $0.tipo == .buy }
        let sells = txs.filter { $0.tipo == .sell }
        let dividends = txs.filter { $0.tipo == .dividend }
        let interests = txs.filter { $0.tipo == .interestPayment }
        let savebacks = txs.filter { $0.tipo == .benefitsSaveback }
        let years = Set(txs.compactMap { Int($0.fechaISO.prefix(4)) })

        #expect(buys.count >= 25)
        #expect(sells.count >= 6)
        #expect(dividends.count >= 8)
        #expect(interests.count >= 3)
        #expect(savebacks.count >= 2)
        #expect(years.count >= 3)
        #expect(years.contains(2024) && years.contains(2025) && years.contains(2026))

        // Preparar diccionarios del motor
        let snapshots = txs.map(TxSnapshot.init(from:))
        var mapeoDict: [String: PortfolioEngine.MapeoValoracion] = [:]
        for m in db.mapeos {
            mapeoDict[m.simbolo.uppercased()] = PortfolioEngine.MapeoValoracion(
                ticker: m.tickerYahoo,
                precio: m.precioEfectivo,
                fechaCierre: m.fechaCierre,
                divisaOriginal: m.divisaOriginal,
                tasaCambioAplicada: m.tasaCambioAplicada,
                splits: m.splits,
                historicoDiario: m.historicoDiario
            )
        }

        // 1. ResumenCartera + XIRR + TWR + Drawdown sin NaN
        let resumen = PortfolioEngine.calcularResumen(transacciones: snapshots, mapeosPorSimbolo: mapeoDict)
        #expect(resumen.posiciones.count == 8)
        #expect(resumen.valorActualTotal != nil)
        #expect((resumen.valorActualTotal ?? 0) > 0)
        #expect((resumen.valorActualTotal ?? .nan).isFinite)
        #expect(resumen.capitalInvertidoTotal > 0 && resumen.capitalInvertidoTotal.isFinite)

        #expect(resumen.xirr.ratePct != nil)
        #expect((resumen.xirr.ratePct ?? .nan).isFinite)

        #expect(resumen.twr.cumulativePct != nil)
        #expect((resumen.twr.cumulativePct ?? .nan).isFinite)

        #expect(resumen.drawdown.hasData)
        #expect((resumen.drawdown.maxDrawdownPct ?? .nan).isFinite)
        #expect((resumen.drawdown.currentDrawdownPct ?? .nan).isFinite)

        // 2. Fiscalidad FIFO en 2025 y 2026 sin NaN
        let fiscal2025 = FiscalReportEngine.computeReport(transacciones: snapshots, selectedYear: 2025, mapeosPorSimbolo: mapeoDict)
        let fiscal2026 = FiscalReportEngine.computeReport(transacciones: snapshots, selectedYear: 2026, mapeosPorSimbolo: mapeoDict)
        #expect(fiscal2025.closedSales.count >= 3)
        #expect(fiscal2026.closedSales.count >= 4)
        #expect(fiscal2025.totalCapitalGain.isFinite)
        #expect(fiscal2026.totalCapitalGain.isFinite)
        #expect(fiscal2025.dividendsGross > 0 && fiscal2025.interestGross > 0)
        #expect(fiscal2026.dividendsGross > 0 && fiscal2026.interestGross > 0)

        // 3. Rebalanceo suma exactamente 100 %
        var objDict: [String: Double] = [:]
        for o in db.objetivosRebalanceo { objDict[o.simbolo] = o.porcentajeObjetivo }
        let plan = RebalanceEngine.computePlan(posiciones: resumen.posiciones, objetivosPorSimbolo: objDict, nuevaAportacionEur: 1_000)
        #expect(plan.isTargetSumValid)
        #expect(abs(plan.totalPesoObjetivoPct - 100.0) < 0.01)

        // 4. Series temporales (1D y Todo) funcionan offline sin NaN
        let series1D = PortfolioTimeSeriesEngine.computeSeries(transacciones: snapshots, range: .oneDay, mapeos: db.mapeos)
        let seriesAll = PortfolioTimeSeriesEngine.computeSeries(transacciones: snapshots, range: .all, mapeos: db.mapeos)
        #expect(series1D.hasHistory && !series1D.points.isEmpty)
        #expect(seriesAll.hasHistory && seriesAll.points.count >= 100)
        #expect((seriesAll.deltaEur ?? .nan).isFinite)
    }

    @Test("Persistencia de notas por activo (NotaActivo) guarda, recarga y mantiene compatibilidad con backups antiguos")
    func assetNotesPersistenceAndBackwardsCompatibility() throws {
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("tr-portfolio-v160-notes-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let storeURL = tempDir.appendingPathComponent("portfolio-store.json")
        let repo = LocalPortfolioRepository(fileURL: storeURL)
        let perfil = Perfil(nombre: "Inversor")

        let note1 = NotaActivo(
            perfilID: perfil.id,
            simbolo: "ie00bk5bqt80",
            texto: "Core ETF global a 20 años. No tocar en caídas."
        )
        let note2 = NotaActivo(
            perfilID: perfil.id,
            simbolo: "NL0010273215",
            texto: "Objetivo de acumulación por debajo de 700 €."
        )

        let db = PortfolioDatabase(perfiles: [perfil], notasActivos: [note1, note2])
        try repo.save(db)

        let reloaded = repo.load()
        #expect(reloaded.notasActivos.count == 2)
        #expect(reloaded.notasActivos.first { $0.simbolo == "IE00BK5BQT80" }?.texto == note1.texto)
        #expect(reloaded.notasActivos.first { $0.simbolo == "NL0010273215" }?.texto == note2.texto)

        // Compatibilidad con JSON antiguo (schemaVersion 2 sin el campo `notasActivos`)
        let legacyJSON = """
        {
          "schemaVersion": 2,
          "perfiles": [],
          "transacciones": [],
          "mapeos": []
        }
        """.data(using: .utf8)!
        let decodedLegacy = try JSONDecoder().decode(PortfolioDatabase.self, from: legacyJSON)
        #expect(decodedLegacy.notasActivos.isEmpty)
    }
}
