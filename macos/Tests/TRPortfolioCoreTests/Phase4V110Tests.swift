import Foundation
import Testing
@testable import TRPortfolioCore

@Suite("v1.1.0 — Detalle por activo, Benchmark, Modo Privacidad y Auto-Refresh")
struct Phase4V110Tests {

    private func date(_ iso: String) -> Date {
        let df = DateFormatter()
        df.locale = Locale(identifier: "en_US_POSIX")
        df.timeZone = TimeZone(identifier: "UTC")
        df.dateFormat = "yyyy-MM-dd"
        return df.date(from: iso)!
    }

    @Test("Modo Privacidad oculta importes en EUR y participaciones pero mantiene porcentajes visibles")
    func privacyFormatting() {
        #expect(TRFormatters.formatEUR(1234.56, privacy: false) == "1.234,56\u{00A0}€")
        #expect(TRFormatters.formatEUR(1234.56, privacy: true) == "••••\u{00A0}€")
        #expect(TRFormatters.formatSignedEUR(125.50, privacy: true) == "••••\u{00A0}€")
        #expect(TRFormatters.formatShares(12.345, privacy: false) == "12,345")
        #expect(TRFormatters.formatShares(12.345, privacy: true) == "••••")
        #expect(TRFormatters.formatPercent(10.25, signed: true) == "+10,25 %")
    }

    @Test("Benchmark normaliza al inicio del rango (0 % en t=0) y calcula rendimiento equivalente sin NaN")
    func benchmarkNormalization() {
        let pts = [
            PortfolioChartPoint(index: 0, key: "2026-01-01", label: "1 Ene", tooltipLabel: "01/01/2026", valorCartera: 1000, capitalInvertido: 1000, gananciaAcumulada: 0, gananciaPeriodo: 0),
            PortfolioChartPoint(index: 1, key: "2026-06-01", label: "1 Jun", tooltipLabel: "01/06/2026", valorCartera: 1120, capitalInvertido: 1000, gananciaAcumulada: 120, gananciaPeriodo: 120),
            PortfolioChartPoint(index: 2, key: "2026-12-01", label: "1 Dic", tooltipLabel: "01/12/2026", valorCartera: 1200, capitalInvertido: 1000, gananciaAcumulada: 200, gananciaPeriodo: 200)
        ]
        let portfolioSeries = PortfolioEvolutionSeries(
            range: .ytd, isIntraday: false, points: pts,
            startValue: 1000, endValue: 1200, startInvested: 1000, endInvested: 1000,
            deltaEur: 200, deltaPct: 20.0, note: "2026", hasHistory: true
        )
        let sp500Mapeo = ActivoMapeo(
            simbolo: "__BENCH_SP500__",
            tickerYahoo: "SXR8.DE",
            divisa: "EUR",
            ultimoPrecio: 550.0,
            historicoDiario: [
                "2026-01-01": 500.0,
                "2026-06-01": 525.0,
                "2026-12-01": 550.0
            ]
        )

        let overlay = BenchmarkEngine.computeOverlay(
            option: .sp500,
            benchmarkMapeo: sp500Mapeo,
            portfolioSeries: portfolioSeries
        )

        #expect(overlay != nil)
        #expect(overlay?.points.count == 3)
        #expect(overlay?.points[0].returnPct == 0)
        #expect(overlay?.points[0].equivalentGainEur == 0)
        #expect(overlay?.points[1].returnPct == 5.0)
        #expect(overlay?.points[1].equivalentGainEur == 50.0)
        #expect(overlay?.points[2].returnPct == 10.0)
        #expect(overlay?.points[2].equivalentGainEur == 100.0)
        #expect(overlay?.points[2].equivalentTotalEur == 1100.0)
        #expect(overlay?.totalReturnPct == 10.0)

        // Rango 1D o Benchmark .none -> nil sin error
        #expect(BenchmarkEngine.computeOverlay(option: .none, benchmarkMapeo: sp500Mapeo, portfolioSeries: portfolioSeries) == nil)
    }

    @Test("Detalle por activo construye serie individual y movimientos con splits aplicados")
    func assetDetailSeriesAndMovements() {
        let mapeo = ActivoMapeo(
            simbolo: "CNE100000296",
            tickerYahoo: "BY6.F",
            divisa: "EUR",
            ultimoPrecio: 7.0,
            fechaCierre: "2026-12-30",
            historicoDiario: [
                "2026-12-01": 6.50,
                "2026-12-15": 6.80,
                "2026-12-30": 7.00
            ],
            splits: [SplitEvento(fecha: "2025-06-10", factor: 3.0, origen: "auto")]
        )

        let s1M = AssetDetailEngine.computePriceSeries(mapeo: mapeo, range: .oneMonth)
        #expect(s1M.hasHistory)
        #expect(s1M.points.count == 3)
        #expect(s1M.deltaEur == 0.50)

        // 1D sin intradía -> fallback limpio a últimos 2 cierres diarios
        let s1D = AssetDetailEngine.computePriceSeries(mapeo: mapeo, range: .oneDay)
        #expect(s1D.hasHistory)
        #expect(s1D.deltaEur == 0.20)

        let txs = [
            TxSnapshot(fechaISO: "2025-03-16", fecha: date("2025-03-16"), tipo: .buy, claseActivo: "STOCK", simbolo: "CNE100000296", nombre: "BYD", shares: 10, price: 30, amount: 300, fee: 1),
            TxSnapshot(fechaISO: "2025-09-01", fecha: date("2025-09-01"), tipo: .dividend, claseActivo: "STOCK", simbolo: "CNE100000296", nombre: "BYD", shares: 0, price: 0, amount: 3.5, fee: 0)
        ]
        let movs = AssetDetailEngine.computeMovements(transacciones: txs, simbolo: "CNE100000296", splits: mapeo.splits)
        #expect(movs.count == 2)
        #expect(movs[0].tipo == .dividend) // más reciente primero
        #expect(movs[1].splitFactor == 3.0)
        #expect(abs(movs[1].sharesAplicadas - 30.0) < 1e-8)
    }

    @Test("Política de auto-refresh dispara si han pasado > 4 horas o es un día anterior")
    func autoRefreshPolicyRules() {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "UTC")!
        let now = Date(timeIntervalSince1970: 1_798_722_000) // 2026-12-31 13:00 UTC

        // Sin activos cacheados -> false
        #expect(!AutoRefreshPolicy.shouldAutoRefresh(lastUpdated: nil, hasCachedAssets: false, now: now, calendar: cal))
        // Con activos y sin fecha -> true
        #expect(AutoRefreshPolicy.shouldAutoRefresh(lastUpdated: nil, hasCachedAssets: true, now: now, calendar: cal))
        // Hace 2 horas mismo día -> false
        #expect(!AutoRefreshPolicy.shouldAutoRefresh(lastUpdated: now.addingTimeInterval(-2 * 3600), hasCachedAssets: true, now: now, calendar: cal))
        // Hace 5 horas mismo día -> true
        #expect(AutoRefreshPolicy.shouldAutoRefresh(lastUpdated: now.addingTimeInterval(-5 * 3600), hasCachedAssets: true, now: now, calendar: cal))
        // Ayer hace solo 2 horas (ej. 23:00 -> 01:00) -> true por cambio de día
        let earlyMorning = Date(timeIntervalSince1970: 1_798_678_800) // 2026-12-31 01:00 UTC
        let yesterdayNight = earlyMorning.addingTimeInterval(-2 * 3600) // 2026-12-30 23:00 UTC
        #expect(AutoRefreshPolicy.shouldAutoRefresh(lastUpdated: yesterdayNight, hasCachedAssets: true, now: earlyMorning, calendar: cal))
    }
}
