import Foundation
import Testing
@testable import TRPortfolioCore

@Suite("YahooFinanceService y PortfolioEngine — Precios sin NaN, FX a EUR, resolución y splits")
struct YahooFinanceAndEngineTests {

    @Test("Descarta nil, NaN, infinito y valores <= 0 quedándose con el último cierre válido")
    func filtersNaNAndNullPrices() {
        let timestamps = [
            1_735_257_600, // 2024-12-27
            1_735_516_800, // 2024-12-30
            1_735_603_200, // 2024-12-31 (festivo con NaN)
            1_735_689_600  // 2025-01-01 (festivo con nil)
        ]
        let closes: [Double?] = [
            612.45,
            615.80,
            Double.nan,
            nil
        ]

        let res = YahooFinanceService.extractValidDailySeries(
            timestamps: timestamps,
            closes: closes,
            minDateISO: "2024-01-01",
            timeZone: TimeZone(identifier: "UTC")!
        )

        #expect(res.ultimoPrecio == 615.80)
        #expect(res.fechaCierre == "2024-12-30")
        #expect(res.historico.count == 2)
        #expect(res.historico.values.allSatisfy { !$0.isNaN && $0.isFinite && $0 > 0 })
    }

    @Test("Filtra velas intradía 15m quedándose solo con el último día válido sin NaN")
    func filtersIntradayNaNAndTakesLatestDay() {
        let utc = TimeZone(identifier: "UTC")!
        let ts = [
            1_798_538_400, // 2026-12-29 10:00 UTC
            1_798_621_200, // 2026-12-30 09:00 UTC
            1_798_622_100, // 2026-12-30 09:15 UTC
            1_798_623_000  // 2026-12-30 09:30 UTC
        ]
        let closes: [Double?] = [100.0, 101.25, Double.nan, 102.50]

        let intra = YahooFinanceService.extractValidIntradaySeries(timestamps: ts, closes: closes, timeZone: utc)
        #expect(intra.fechaIntradia == "2026-12-30")
        #expect(intra.historico.count == 2)
        #expect(intra.historico["09:00"] == 101.25)
        #expect(intra.historico["09:30"] == 102.50)
    }

    @Test("Prioriza estrictamente .DE (Xetra) y .F (Fráncfort) sobre otras bolsas EUR y sobre USD/HKD")
    func tickerSelectionPriority() {
        // Caso 1: .DE gana a .F, .AS (EUR) y .L (USD)
        let quotes1 = [
            YahooSearchQuote(symbol: "CSPX.L", shortname: "iShares S&P 500", exchange: "LSE", quoteType: "ETF", currency: "USD"),
            YahooSearchQuote(symbol: "SXR8.AS", shortname: "iShares S&P 500", exchange: "AMS", quoteType: "ETF", currency: "EUR"),
            YahooSearchQuote(symbol: "SXR8.F", shortname: "iShares S&P 500", exchange: "FRA", quoteType: "ETF", currency: "EUR"),
            YahooSearchQuote(symbol: "SXR8.DE", shortname: "iShares S&P 500", exchange: "GER", quoteType: "ETF", currency: "EUR")
        ]
        #expect(YahooFinanceService.selectBestQuote(from: quotes1)?.symbol == "SXR8.DE")

        // Caso 2: .F gana a 1211.HK (HKD) aunque 1211.HK venga primero
        let quotes2 = [
            YahooSearchQuote(symbol: "1211.HK", shortname: "BYD", exchange: "HKG", quoteType: "EQUITY", currency: "HKD"),
            YahooSearchQuote(symbol: "BY6.F", shortname: "BYD", exchange: "FRA", quoteType: "EQUITY", currency: "EUR")
        ]
        #expect(YahooFinanceService.selectBestQuote(from: quotes2)?.symbol == "BY6.F")

        #expect(YahooFinanceService.isISIN("IE00B5BMR087"))
        #expect(!YahooFinanceService.isISIN("BTC"))
    }

    @Test("Convierte automáticamente HKD, USD y peniques GBp a EUR en precio actual, diario e intradía")
    func convertsNonEURPricesToEUR() {
        // Ejemplo BYD en HKD (59,90 HKD * 0,1144 ≈ 6,8526 EUR)
        let hkdFX = FXRateSeries(
            baseCurrency: "HKD",
            latestRate: 0.1144,
            dailyRates: [
                "2026-12-28": 0.1140,
                "2026-12-30": 0.1144
            ]
        )
        let convHKD = YahooFinanceService.convertPricesToEUR(
            ultimoPrecio: 59.90,
            historicoDiario: [
                "2026-12-28": 58.00,
                "2026-12-29": 59.00, // fin de semana/festivo -> arrastra tipo de cambio de 2026-12-28
                "2026-12-30": 59.90
            ],
            historicoIntradia: ["09:00": 59.50, "10:00": 59.90],
            unitScale: 1.0,
            fxSeries: hkdFX
        )
        #expect(abs(convHKD.ultimoPrecioEUR - 6.8526) < 0.0005)
        #expect(abs((convHKD.historicoDiarioEUR["2026-12-28"] ?? 0) - 6.612) < 0.0005)
        #expect(abs((convHKD.historicoDiarioEUR["2026-12-29"] ?? 0) - 6.726) < 0.0005)
        #expect(abs((convHKD.historicoIntradiaEUR["10:00"] ?? 0) - 6.8526) < 0.0005)

        // Subunidad GBp (peniques -> /100 antes de multiplicar por GBPEUR=X)
        let normGBP = YahooFinanceService.normalizeCurrencyUnit("GBp")
        #expect(normGBP.baseCurrency == "GBP")
        #expect(normGBP.unitScale == 0.01)

        let gbpFX = FXRateSeries(baseCurrency: "GBP", latestRate: 1.20, dailyRates: ["2026-12-30": 1.20])
        let convGBP = YahooFinanceService.convertPricesToEUR(
            ultimoPrecio: 1000.0, // 10 GBP = 12 EUR
            historicoDiario: ["2026-12-30": 1000.0],
            historicoIntradia: [:],
            unitScale: normGBP.unitScale,
            fxSeries: gbpFX
        )
        #expect(abs(convGBP.ultimoPrecioEUR - 12.0) < 0.0001)
    }

    @Test("Aplica split 3:1 correctamente a compras previas sin alterar capital invertido y formatea es_ES desde 1.000")
    func splitsAndSpanishFormatting() {
        let tx = TxSnapshot(
            fechaISO: "2025-03-16",
            fecha: Date(),
            tipo: .buy,
            claseActivo: "STOCK",
            simbolo: "CNE100000296",
            nombre: "BYD",
            shares: 10,
            price: 30,
            amount: 300,
            fee: 1
        )
        let split = SplitEvento(fecha: "2025-06-10", factor: 3.0, origen: "auto")
        let resumen = PortfolioEngine.calcularResumen(
            transacciones: [tx],
            mapeosPorSimbolo: [
                "CNE100000296": PortfolioEngine.MapeoValoracion(
                    ticker: "1211.HK",
                    precio: 6.85,
                    fechaCierre: "2026-12-30",
                    divisaOriginal: "HKD",
                    tasaCambioAplicada: 0.1144,
                    splits: [split]
                )
            ]
        )

        #expect(resumen.posiciones.count == 1)
        let byd = resumen.posiciones[0]
        #expect(abs(byd.participaciones - 30.0) < 1e-8)
        #expect(abs(byd.capitalInvertido - 300.0) < 1e-8)
        #expect(abs(byd.precioMedioCompra - 10.0) < 1e-8)
        #expect(byd.valorActual == 205.50)
        #expect(byd.conversionDivisaEtiqueta == "HKD→EUR")

        // Formato español con punto de miles incluso en 4 dígitos
        #expect(TRFormatters.formatEUR(1234.56) == "1.234,56\u{00A0}€")
        #expect(TRFormatters.formatSignedEUR(255.43) == "+255,43\u{00A0}€")
    }
}
