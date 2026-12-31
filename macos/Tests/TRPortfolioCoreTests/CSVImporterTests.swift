import Foundation
import Testing
@testable import TRPortfolioCore

@Suite("CSVImporter — Parseo, deduplicación y persistencia local")
struct CSVImporterTests {

    @Test("Soporta comas y puntos decimales en parseNumber")
    func parseNumbersFormats() {
        #expect(abs(CSVImporter.parseNumber("-15.00") - (-15.0)) < 1e-9)
        #expect(abs(CSVImporter.parseNumber("-15,50 €") - (-15.5)) < 1e-9)
        #expect(abs(CSVImporter.parseNumber("1.234,56") - 1234.56) < 1e-9)
        #expect(abs(CSVImporter.parseNumber("1,234.56") - 1234.56) < 1e-9)
        #expect(abs(CSVImporter.parseNumber("0.0066660000") - 0.006666) < 1e-10)
        #expect(CSVImporter.parseNumber("") == 0)
    }

    @Test("Parsea compras, ventas, dividendos, saveback, transferencias cripto con amount vacío e ignora gastos/canceladas")
    func parseTradeRepublicFullCSV() throws {
        let csv = """
        transaction_id,date,category,type,status,asset_class,name,symbol,shares,price,amount,fee,tax,currency
        tx-1,2026-01-10T09:15:00+0100,TRADING,BUY,EXECUTED,FUND,"iShares Core S&P 500, UCITS",IE00B5BMR087,1.5,500.00,-750.00,-1.00,0.00,EUR
        tx-2,2026-01-12T10:00:00+0100,CRYPTO,TRANSFER,EXECUTED,CRYPTO,"Bitcoin",BTC,0.0066660000,55033.37,,0.00,0.00,EUR
        tx-3,2026-01-15T12:00:00+0100,OTHER,CARD_TRANSACTION,EXECUTED,CASH,"Supermercado",,0,0,-42.10,0.00,0.00,EUR
        tx-4,2026-01-16T08:00:00+0100,CASH,CUSTOMER_INBOUND,EXECUTED,CASH,"Transferencia SEPA",,0,0,500.00,0.00,0.00,EUR
        tx-5,2026-01-17T09:00:00+0100,TRADING,BUY,CANCELED,STOCK,"Apple, Inc.",US0378331005,1,200.00,-200.00,0,0,EUR
        tx-6,2026-02-01T09:00:00+0100,BENEFITS,BENEFITS_SAVEBACK,EXECUTED,FUND,"iShares Core S&P 500, UCITS",IE00B5BMR087,0.025,600.00,15.00,0.00,0.00,EUR
        tx-7,2026-02-10T10:00:00+0100,INCOME,DIVIDEND,EXECUTED,STOCK,"Apple, Inc.",US0378331005,0,0,2.50,0,-0.38,EUR
        tx-8,2026-02-28T23:59:00+0100,INCOME,INTEREST_PAYMENT,EXECUTED,CASH,"Intereses",,0,0,4.20,0,-0.80,EUR
        tx-1,2026-01-10T09:15:00+0100,TRADING,BUY,EXECUTED,FUND,"iShares Core S&P 500, UCITS",IE00B5BMR087,1.5,500.00,-750.00,-1.00,0.00,EUR
        """

        let result = try CSVImporter.parse(csvText: csv)
        #expect(result.transacciones.count == 5)
        #expect(result.filasIgnoradas == 3) // card + cash inbound + canceled
        #expect(result.duplicadosInternos == 1) // tx-1 repetida

        let btc = result.transacciones.first { $0.simbolo == "BTC" }
        #expect(btc != nil)
        #expect(btc?.tipo == .transferIn)
        #expect(abs((btc?.shares ?? 0) - 0.006666) < 1e-10)
        #expect(btc?.amount == 0)

        #expect(result.simbolosInversionUnicos == ["BTC", "IE00B5BMR087", "US0378331005"])
    }

    @Test("Importación en base local evita duplicados, aísla perfiles y devuelve ISINs sin ActivoMapeo")
    func importIntoDatabaseDeduplicatesAndReturnsUnresolved() throws {
        var db = PortfolioDatabase()
        let perfil = Perfil(nombre: "Personal")
        db.perfiles.append(perfil)
        db.mapeos.append(ActivoMapeo(simbolo: "IE00B5BMR087", tickerYahoo: "SXR8.DE", bolsa: "XETRA", divisa: "EUR"))

        let csv = """
        transaction_id,date,category,type,asset_class,name,symbol,shares,price,amount,fee,tax,currency
        t-001,2026-01-15,TRADING,BUY,FUND,"Core S&P 500",IE00B5BMR087,1,600,-600,-1,0,EUR
        t-002,2026-01-20,TRADING,BUY,CRYPTO,"Bitcoin",BTC,0.001,50000,-50,-1,0,EUR
        """

        let first = try CSVImporter.importIntoDatabase(csvText: csv, perfilID: perfil.id, database: &db)
        #expect(first.insertadas == 2)
        #expect(first.duplicadas == 0)
        #expect(first.simbolosSinMapeo == ["BTC"])

        // Segunda importación del mismo archivo -> 0 insertadas, 2 duplicadas
        let second = try CSVImporter.importIntoDatabase(csvText: csv, perfilID: perfil.id, database: &db)
        #expect(second.insertadas == 0)
        #expect(second.duplicadas == 2)
        #expect(db.transacciones.count == 2)

        // Verificar persistencia atómica en archivo temporal y recarga íntegra
        let tmpURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("tr-portfolio-test-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: tmpURL) }

        let repo = LocalPortfolioRepository(fileURL: tmpURL)
        try repo.save(db)
        let reloaded = repo.load()
        #expect(reloaded.perfiles.count == 1)
        #expect(reloaded.transacciones.count == 2)
        #expect(reloaded.mapeos.count == 1)
    }
}
