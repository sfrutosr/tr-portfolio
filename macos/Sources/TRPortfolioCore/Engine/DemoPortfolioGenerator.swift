import Foundation

/// Resultado completo del generador de cartera Demo aislada en memoria (sin escribir sobre datos reales del usuario).
public struct DemoPortfolioBundle: Sendable {
    public let perfil: Perfil
    public let database: PortfolioDatabase
    public let goalAmountEur: Double
    public let goalName: String

    public init(perfil: Perfil, database: PortfolioDatabase, goalAmountEur: Double, goalName: String) {
        self.perfil = perfil
        self.database = database
        self.goalAmountEur = goalAmountEur
        self.goalName = goalName
    }
}

/// Genera en Swift puro una cartera de demostración completa y realista (+60 movimientos entre 2024, 2025 y 2026)
/// con activos variados (ETFs EUR, acciones USD y EUR, oro físico y cripto), DCA mensual, ventas parciales FIFO,
/// dividendos trimestrales, intereses, Saveback, objetivos de rebalanceo, notas de ejemplo y precios históricos locales.
public enum DemoPortfolioGenerator {
    public static let demoProfileUUID = UUID(uuidString: "DE000000-0000-4000-8000-000000001600")!

    private struct AssetSpec {
        let simbolo: String
        let tickerYahoo: String
        let bolsa: String
        let divisaOriginal: String
        let tasaCambio: Double?
        let nombre: String
        let claseActivo: String
        let startPrice: Double
        let endPrice: Double
        let volatility: Double
        let phase: Double
        let targetWeightPct: Double
    }

    private static let specs: [AssetSpec] = [
        AssetSpec(
            simbolo: "IE00BK5BQT80", tickerYahoo: "VWCE.DE", bolsa: "XETRA",
            divisaOriginal: "EUR", tasaCambio: nil,
            nombre: "Vanguard FTSE All-World (Acc)", claseActivo: "FUND",
            startPrice: 109.50, endPrice: 138.40, volatility: 0.045, phase: 0.3,
            targetWeightPct: 32.0
        ),
        AssetSpec(
            simbolo: "IE00B5BMR087", tickerYahoo: "SXR8.DE", bolsa: "XETRA",
            divisaOriginal: "EUR", tasaCambio: nil,
            nombre: "iShares Core S&P 500 (Acc)", claseActivo: "FUND",
            startPrice: 465.00, endPrice: 618.50, volatility: 0.055, phase: 0.9,
            targetWeightPct: 23.0
        ),
        AssetSpec(
            simbolo: "US0378331005", tickerYahoo: "AAPL", bolsa: "NASDAQ",
            divisaOriginal: "USD", tasaCambio: 0.9250,
            nombre: "Apple Inc.", claseActivo: "STOCK",
            startPrice: 172.00, endPrice: 224.80, volatility: 0.070, phase: 1.7,
            targetWeightPct: 10.0
        ),
        AssetSpec(
            simbolo: "US5949181045", tickerYahoo: "MSFT", bolsa: "NASDAQ",
            divisaOriginal: "USD", tasaCambio: 0.9250,
            nombre: "Microsoft Corp.", claseActivo: "STOCK",
            startPrice: 356.00, endPrice: 428.60, volatility: 0.060, phase: 2.3,
            targetWeightPct: 10.0
        ),
        AssetSpec(
            simbolo: "US67066G1040", tickerYahoo: "NVDA", bolsa: "NASDAQ",
            divisaOriginal: "USD", tasaCambio: 0.9250,
            nombre: "NVIDIA Corp.", claseActivo: "STOCK",
            startPrice: 62.50, endPrice: 131.20, volatility: 0.130, phase: 0.5,
            targetWeightPct: 8.0
        ),
        AssetSpec(
            simbolo: "NL0010273215", tickerYahoo: "ASML.AS", bolsa: "AMS",
            divisaOriginal: "EUR", tasaCambio: nil,
            nombre: "ASML Holding N.V.", claseActivo: "STOCK",
            startPrice: 710.00, endPrice: 768.00, volatility: 0.110, phase: 3.1,
            targetWeightPct: 7.0
        ),
        AssetSpec(
            simbolo: "IE00B4ND3602", tickerYahoo: "4GLD.DE", bolsa: "XETRA",
            divisaOriginal: "EUR", tasaCambio: nil,
            nombre: "iShares Physical Gold ETC", claseActivo: "FUND",
            startPrice: 41.80, endPrice: 63.90, volatility: 0.040, phase: 1.2,
            targetWeightPct: 5.0
        ),
        AssetSpec(
            simbolo: "BTC", tickerYahoo: "BTC-EUR", bolsa: "CCC",
            divisaOriginal: "EUR", tasaCambio: nil,
            nombre: "Bitcoin", claseActivo: "CRYPTO",
            startPrice: 42_500.00, endPrice: 78_900.00, volatility: 0.180, phase: 2.0,
            targetWeightPct: 5.0
        )
    ]

    private static func makeDateFormatter() -> DateFormatter {
        let df = DateFormatter()
        df.locale = Locale(identifier: "en_US_POSIX")
        df.timeZone = TimeZone(identifier: "UTC")
        df.dateFormat = "yyyy-MM-dd"
        return df
    }

    private static func round2(_ v: Double) -> Double {
        (v * 100.0).rounded() / 100.0
    }

    private static func round6(_ v: Double) -> Double {
        (v * 1_000_000.0).rounded() / 1_000_000.0
    }

    /// Genera una serie diaria determinista entre `2024-01-02` y `endDateISO` con tendencia realista y pullbacks.
    private static func buildDailyHistory(spec: AssetSpec, dates: [String]) -> [String: Double] {
        guard !dates.isEmpty else { return [:] }
        let total = Double(max(1, dates.count - 1))
        var hist: [String: Double] = [:]
        hist.reserveCapacity(dates.count)

        for (i, iso) in dates.enumerated() {
            let t = Double(i) / total
            let baseTrend = spec.startPrice * pow(spec.endPrice / spec.startPrice, t)
            // Dos armónicos deterministas + pequeña corrección de mercado en otoño 2024 y primavera 2025
            let wave1 = sin(t * .pi * 6.0 + spec.phase) * spec.volatility * 0.65
            let wave2 = cos(t * .pi * 15.0 + spec.phase * 1.7) * spec.volatility * 0.35
            let dipSpring2025 = exp(-pow((t - 0.44) / 0.055, 2.0)) * (-spec.volatility * 1.35)
            // Suavizar los extremos para que el último día cierre exacto en endPrice
            let envelope = sin(t * .pi)
            let multiplier = max(0.45, 1.0 + (wave1 + wave2 + dipSpring2025) * envelope)
            let price = (i == dates.count - 1) ? spec.endPrice : round2(baseTrend * multiplier)
            hist[iso] = max(0.01, price)
        }
        return hist
    }

    /// Genera velas intradía 15m (`09:00` a `17:30`) para que la vista `1D` y el popover de barra de menú funcionen sin red.
    private static func buildIntradayHistory(spec: AssetSpec) -> [String: Double] {
        let slots = [
            "09:00", "09:30", "10:00", "10:30", "11:00", "11:30",
            "12:00", "12:30", "13:00", "13:30", "14:00", "14:30",
            "15:00", "15:30", "16:00", "16:30", "17:00", "17:30"
        ]
        var intra: [String: Double] = [:]
        let openFactor = 1.0 - (0.0085 * cos(spec.phase))
        let startP = spec.endPrice * openFactor
        let count = Double(max(1, slots.count - 1))
        for (i, hhmm) in slots.enumerated() {
            let t = Double(i) / count
            let interp = startP + (spec.endPrice - startP) * t
            let jitter = sin(t * .pi * 3.0 + spec.phase) * spec.endPrice * 0.003 * sin(t * .pi)
            intra[hhmm] = round2((i == slots.count - 1) ? spec.endPrice : (interp + jitter))
        }
        return intra
    }

    private static func tradingDates(from startISO: String, to endISO: String) -> [String] {
        let df = makeDateFormatter()
        guard let start = df.date(from: startISO), let end = df.date(from: endISO), start <= end else {
            return [startISO, endISO]
        }
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "UTC")!
        var dates: [String] = []
        var cur = start
        while cur <= end {
            let weekday = cal.component(.weekday, from: cur)
            // Días laborables (Lunes=2 ... Viernes=6)
            if weekday >= 2 && weekday <= 6 {
                dates.append(df.string(from: cur))
            }
            guard let next = cal.date(byAdding: .day, value: 1, to: cur) else { break }
            cur = next
        }
        if dates.last != endISO {
            dates.append(endISO)
        }
        return dates
    }

    /// Construye la cartera Demo completa (64 operaciones entre 2024 y 2026) lista para explorar todas las vistas.
    public static func generate(lang: ResolvedLanguage = .es, now: Date = Date()) -> DemoPortfolioBundle {
        let df = makeDateFormatter()
        let endDateISO = "2026-12-30"
        let dates = tradingDates(from: "2024-01-02", to: endDateISO)

        // 1. Mapeos con históricos locales diarios e intradía
        var mapeos: [ActivoMapeo] = []
        var priceLookup: [String: [String: Double]] = [:]
        var specBySym: [String: AssetSpec] = [:]

        for spec in specs {
            let daily = buildDailyHistory(spec: spec, dates: dates)
            let intra = buildIntradayHistory(spec: spec)
            priceLookup[spec.simbolo] = daily
            specBySym[spec.simbolo] = spec

            mapeos.append(
                ActivoMapeo(
                    simbolo: spec.simbolo,
                    tickerYahoo: spec.tickerYahoo,
                    bolsa: spec.bolsa,
                    divisa: "EUR",
                    divisaOriginal: spec.divisaOriginal,
                    tasaCambioAplicada: spec.tasaCambio,
                    nombre: spec.nombre,
                    ultimoPrecio: spec.endPrice,
                    fechaCierre: endDateISO,
                    fechaIntradia: endDateISO,
                    ultimaActualizacion: now,
                    historicoDiario: daily,
                    historicoIntradia: intra,
                    splits: []
                )
            )
        }

        // Benchmark demo S&P 500 y MSCI World cacheados para que la comparativa funcione offline al instante
        if let spDaily = priceLookup["IE00B5BMR087"] {
            mapeos.append(
                ActivoMapeo(
                    simbolo: "__BENCH_SP500__",
                    tickerYahoo: "SXR8.DE",
                    bolsa: "BENCHMARK",
                    divisa: "EUR",
                    divisaOriginal: "EUR",
                    nombre: "S&P 500",
                    ultimoPrecio: spDaily[endDateISO],
                    fechaCierre: endDateISO,
                    ultimaActualizacion: now,
                    historicoDiario: spDaily
                )
            )
        }
        if let worldDaily = priceLookup["IE00BK5BQT80"] {
            mapeos.append(
                ActivoMapeo(
                    simbolo: "__BENCH_MSCI_WORLD__",
                    tickerYahoo: "VWCE.DE",
                    bolsa: "BENCHMARK",
                    divisa: "EUR",
                    divisaOriginal: "EUR",
                    nombre: "MSCI World",
                    ultimoPrecio: worldDaily[endDateISO],
                    fechaCierre: endDateISO,
                    ultimaActualizacion: now,
                    historicoDiario: worldDaily
                )
            )
        }

        func nearestPrice(sym: String, isoDate: String) -> Double {
            if let exact = priceLookup[sym]?[isoDate] { return exact }
            let sorted = (priceLookup[sym] ?? [:]).sorted { $0.key < $1.key }
            if let match = sorted.last(where: { $0.key <= isoDate }) {
                return match.value
            }
            return specBySym[sym]?.startPrice ?? 100.0
        }

        let perfil = Perfil(
            id: demoProfileUUID,
            nombre: "Demo Portfolio",
            colorHex: "#10B981",
            fechaCreacion: df.date(from: "2024-01-10") ?? now
        )

        var txs: [Transaccion] = []
        var seq = 0

        func addBuy(dateISO: String, sym: String, amountEur: Double, fee: Double = 0.0) {
            guard let spec = specBySym[sym], let dt = df.date(from: dateISO) else { return }
            seq += 1
            let px = nearestPrice(sym: sym, isoDate: dateISO)
            let sh = round6(amountEur / px)
            txs.append(
                Transaccion(
                    hashUnico: "DEMO-\(seq)-\(dateISO)-BUY-\(sym)",
                    perfilID: perfil.id,
                    transactionIdOriginal: "demo-tx-\(seq)",
                    fecha: dt,
                    fechaISO: dateISO,
                    tipo: .buy,
                    claseActivo: spec.claseActivo,
                    simbolo: sym,
                    nombre: spec.nombre,
                    shares: sh,
                    price: px,
                    amount: round2(amountEur),
                    fee: fee,
                    tax: 0
                )
            )
        }

        func addSell(dateISO: String, sym: String, shares: Double, fee: Double = 1.0, customPrice: Double? = nil) {
            guard let spec = specBySym[sym], let dt = df.date(from: dateISO) else { return }
            seq += 1
            let px = customPrice ?? nearestPrice(sym: sym, isoDate: dateISO)
            let amt = round2(shares * px)
            txs.append(
                Transaccion(
                    hashUnico: "DEMO-\(seq)-\(dateISO)-SELL-\(sym)",
                    perfilID: perfil.id,
                    transactionIdOriginal: "demo-tx-\(seq)",
                    fecha: dt,
                    fechaISO: dateISO,
                    tipo: .sell,
                    claseActivo: spec.claseActivo,
                    simbolo: sym,
                    nombre: spec.nombre,
                    shares: round6(shares),
                    price: px,
                    amount: amt,
                    fee: fee,
                    tax: 0
                )
            )
        }

        func addSaveback(dateISO: String, sym: String, amountEur: Double) {
            guard let spec = specBySym[sym], let dt = df.date(from: dateISO) else { return }
            seq += 1
            let px = nearestPrice(sym: sym, isoDate: dateISO)
            let sh = round6(amountEur / px)
            txs.append(
                Transaccion(
                    hashUnico: "DEMO-\(seq)-\(dateISO)-SAVEBACK-\(sym)",
                    perfilID: perfil.id,
                    transactionIdOriginal: "demo-tx-\(seq)",
                    fecha: dt,
                    fechaISO: dateISO,
                    tipo: .benefitsSaveback,
                    claseActivo: spec.claseActivo,
                    simbolo: sym,
                    nombre: spec.nombre,
                    shares: sh,
                    price: px,
                    amount: round2(amountEur),
                    fee: 0,
                    tax: 0
                )
            )
        }

        func addDividend(dateISO: String, sym: String, grossEur: Double, taxEur: Double) {
            guard let spec = specBySym[sym], let dt = df.date(from: dateISO) else { return }
            seq += 1
            txs.append(
                Transaccion(
                    hashUnico: "DEMO-\(seq)-\(dateISO)-DIV-\(sym)",
                    perfilID: perfil.id,
                    transactionIdOriginal: "demo-tx-\(seq)",
                    fecha: dt,
                    fechaISO: dateISO,
                    tipo: .dividend,
                    claseActivo: spec.claseActivo,
                    simbolo: sym,
                    nombre: spec.nombre,
                    shares: 0,
                    price: 0,
                    amount: round2(grossEur),
                    fee: 0,
                    tax: round2(taxEur)
                )
            )
        }

        func addInterest(dateISO: String, grossEur: Double, taxEur: Double) {
            guard let dt = df.date(from: dateISO) else { return }
            seq += 1
            txs.append(
                Transaccion(
                    hashUnico: "DEMO-\(seq)-\(dateISO)-INT",
                    perfilID: perfil.id,
                    transactionIdOriginal: "demo-tx-\(seq)",
                    fecha: dt,
                    fechaISO: dateISO,
                    tipo: .interestPayment,
                    claseActivo: "CASH",
                    simbolo: "EUR_CASH",
                    nombre: "Trade Republic Cash Interest",
                    shares: 0,
                    price: 0,
                    amount: round2(grossEur),
                    fee: 0,
                    tax: round2(taxEur)
                )
            )
        }

        // --- 2024: Inicio de cartera + DCA periódico (24 operaciones) ---
        addBuy(dateISO: "2024-01-15", sym: "IE00BK5BQT80", amountEur: 1_200, fee: 0) // VWCE
        addBuy(dateISO: "2024-01-18", sym: "IE00B5BMR087", amountEur: 900, fee: 0)   // SXR8
        addBuy(dateISO: "2024-02-05", sym: "US0378331005", amountEur: 750, fee: 1)   // AAPL
        addBuy(dateISO: "2024-02-19", sym: "US5949181045", amountEur: 800, fee: 1)   // MSFT
        addBuy(dateISO: "2024-03-04", sym: "US67066G1040", amountEur: 650, fee: 1)   // NVDA
        addBuy(dateISO: "2024-03-18", sym: "IE00BK5BQT80", amountEur: 450, fee: 0)
        addBuy(dateISO: "2024-04-08", sym: "NL0010273215", amountEur: 1_100, fee: 1) // ASML
        addBuy(dateISO: "2024-04-16", sym: "IE00B4ND3602", amountEur: 450, fee: 0)   // Gold
        addBuy(dateISO: "2024-05-06", sym: "BTC", amountEur: 550, fee: 1)            // BTC
        addBuy(dateISO: "2024-05-20", sym: "IE00B5BMR087", amountEur: 450, fee: 0)
        addBuy(dateISO: "2024-06-10", sym: "IE00BK5BQT80", amountEur: 450, fee: 0)
        addBuy(dateISO: "2024-07-08", sym: "US0378331005", amountEur: 500, fee: 1)
        addBuy(dateISO: "2024-08-05", sym: "IE00B5BMR087", amountEur: 500, fee: 0)
        addBuy(dateISO: "2024-09-09", sym: "US67066G1040", amountEur: 450, fee: 1)
        addBuy(dateISO: "2024-10-07", sym: "IE00BK5BQT80", amountEur: 500, fee: 0)
        addBuy(dateISO: "2024-11-04", sym: "US5949181045", amountEur: 500, fee: 1)
        addBuy(dateISO: "2024-12-09", sym: "IE00B4ND3602", amountEur: 400, fee: 0)
        addSaveback(dateISO: "2024-12-02", sym: "IE00BK5BQT80", amountEur: 15.00)
        addDividend(dateISO: "2024-05-16", sym: "US0378331005", grossEur: 8.40, taxEur: 1.26)
        addDividend(dateISO: "2024-06-13", sym: "US5949181045", grossEur: 11.20, taxEur: 1.68)
        addDividend(dateISO: "2024-09-12", sym: "NL0010273215", grossEur: 14.50, taxEur: 2.18)
        addDividend(dateISO: "2024-11-14", sym: "US0378331005", grossEur: 12.10, taxEur: 1.82)
        addInterest(dateISO: "2024-06-28", grossEur: 18.60, taxEur: 3.53)
        addInterest(dateISO: "2024-12-30", grossEur: 22.40, taxEur: 4.26)

        // --- 2025: DCA + 3 ventas FIFO (ganancias + 1 pérdida) + dividendos + intereses (21 operaciones) ---
        addBuy(dateISO: "2025-01-13", sym: "IE00BK5BQT80", amountEur: 550, fee: 0)
        addBuy(dateISO: "2025-02-10", sym: "IE00B5BMR087", amountEur: 550, fee: 0)
        addBuy(dateISO: "2025-03-10", sym: "BTC", amountEur: 400, fee: 1)
        addBuy(dateISO: "2025-04-14", sym: "IE00BK5BQT80", amountEur: 600, fee: 0)
        // Venta parcial 1 (2025): toma parcial de beneficios en NVDA
        addSell(dateISO: "2025-05-19", sym: "US67066G1040", shares: 3.5, fee: 1)
        addBuy(dateISO: "2025-06-09", sym: "US5949181045", amountEur: 550, fee: 1)
        // Venta parcial 2 (2025): recorte en ASML con ligera pérdida controlada para compensar FIFO
        addSell(dateISO: "2025-07-14", sym: "NL0010273215", shares: 0.45, fee: 1, customPrice: 662.00)
        addBuy(dateISO: "2025-08-11", sym: "IE00B5BMR087", amountEur: 550, fee: 0)
        addBuy(dateISO: "2025-09-08", sym: "IE00B4ND3602", amountEur: 350, fee: 0)
        addBuy(dateISO: "2025-10-13", sym: "IE00BK5BQT80", amountEur: 550, fee: 0)
        // Venta parcial 3 (2025): toma de beneficios en AAPL
        addSell(dateISO: "2025-11-10", sym: "US0378331005", shares: 1.5, fee: 1)
        addBuy(dateISO: "2025-12-08", sym: "NL0010273215", amountEur: 600, fee: 1)
        addSaveback(dateISO: "2025-06-02", sym: "IE00BK5BQT80", amountEur: 15.00)
        addSaveback(dateISO: "2025-12-02", sym: "IE00BK5BQT80", amountEur: 15.00)
        addDividend(dateISO: "2025-02-13", sym: "US0378331005", grossEur: 13.40, taxEur: 2.01)
        addDividend(dateISO: "2025-03-13", sym: "US5949181045", grossEur: 16.80, taxEur: 2.52)
        addDividend(dateISO: "2025-05-15", sym: "NL0010273215", grossEur: 21.90, taxEur: 3.29)
        addDividend(dateISO: "2025-09-11", sym: "US5949181045", grossEur: 19.20, taxEur: 2.88)
        addDividend(dateISO: "2025-11-13", sym: "US0378331005", grossEur: 14.10, taxEur: 2.12)
        addInterest(dateISO: "2025-06-30", grossEur: 24.15, taxEur: 4.59)
        addInterest(dateISO: "2025-12-30", grossEur: 21.80, taxEur: 4.14)

        // --- 2026: Consolidación + 4 ventas FIFO + dividendos + intereses (19 operaciones) ---
        addBuy(dateISO: "2026-01-12", sym: "IE00BK5BQT80", amountEur: 600, fee: 0)
        addBuy(dateISO: "2026-02-09", sym: "IE00B5BMR087", amountEur: 600, fee: 0)
        // Venta parcial 4 (2026): rebalanceo de Bitcoin con plusvalía
        addSell(dateISO: "2026-03-16", sym: "BTC", shares: 0.0045, fee: 1)
        addBuy(dateISO: "2026-04-13", sym: "US0378331005", amountEur: 550, fee: 1)
        addBuy(dateISO: "2026-05-11", sym: "IE00BK5BQT80", amountEur: 600, fee: 0)
        // Venta parcial 5 (2026): toma parcial en Microsoft
        addSell(dateISO: "2026-06-15", sym: "US5949181045", shares: 0.8, fee: 1)
        addBuy(dateISO: "2026-07-13", sym: "IE00B5BMR087", amountEur: 600, fee: 0)
        // Venta parcial 6 (2026): recorte en NVIDIA tras rally
        addSell(dateISO: "2026-08-17", sym: "US67066G1040", shares: 2.0, fee: 1)
        addBuy(dateISO: "2026-09-14", sym: "IE00BK5BQT80", amountEur: 600, fee: 0)
        // Venta parcial 7 (2026): liquidez parcial en Oro físico
        addSell(dateISO: "2026-10-19", sym: "IE00B4ND3602", shares: 4.0, fee: 1)
        addBuy(dateISO: "2026-11-09", sym: "US67066G1040", amountEur: 450, fee: 1)
        addBuy(dateISO: "2026-12-07", sym: "IE00BK5BQT80", amountEur: 650, fee: 0)
        addSaveback(dateISO: "2026-09-02", sym: "IE00BK5BQT80", amountEur: 15.00)
        addDividend(dateISO: "2026-02-12", sym: "US0378331005", grossEur: 15.20, taxEur: 2.28)
        addDividend(dateISO: "2026-03-12", sym: "US5949181045", grossEur: 21.40, taxEur: 3.21)
        addDividend(dateISO: "2026-05-14", sym: "NL0010273215", grossEur: 26.80, taxEur: 4.02)
        addDividend(dateISO: "2026-09-10", sym: "US5949181045", grossEur: 19.80, taxEur: 2.97)
        addDividend(dateISO: "2026-11-12", sym: "US0378331005", grossEur: 17.60, taxEur: 2.64)
        addInterest(dateISO: "2026-06-30", grossEur: 19.40, taxEur: 3.69)

        // 2. Objetivos de rebalanceo (suman 100 %)
        let objetivos: [ObjetivoRebalanceo] = specs.map { spec in
            ObjetivoRebalanceo(perfilID: perfil.id, simbolo: spec.simbolo, porcentajeObjetivo: spec.targetWeightPct)
        }

        // 3. Notas de ejemplo en 2 activos clave
        let noteVWCE = lang == .es
            ? "Núcleo global a largo plazo (horizonte > 15 años). Aportación mensual automatizada sin comisiones y destino principal del Saveback."
            : "Long-term global equity core (15+ year horizon). Automated monthly DCA with zero fees and primary destination for Saveback."
        let noteASML = lang == .es
            ? "Monopolio estratégico en litografía EUV. Mantener peso cercano al 7 % y aprovechar correcciones > 15 % para ampliar."
            : "Strategic monopoly in EUV lithography. Keep allocation near 7% and accumulate on >15% pullbacks."

        let notas: [NotaActivo] = [
            NotaActivo(perfilID: perfil.id, simbolo: "IE00BK5BQT80", texto: noteVWCE, fechaActualizacion: now),
            NotaActivo(perfilID: perfil.id, simbolo: "NL0010273215", texto: noteASML, fechaActualizacion: now)
        ]

        let db = PortfolioDatabase(
            schemaVersion: 3,
            perfiles: [perfil],
            transacciones: txs,
            mapeos: mapeos,
            ajustesCoste: [],
            objetivosRebalanceo: objetivos,
            clasificacionesActivos: [],
            alertasPrecio: [],
            alertaRebalanceo: ConfiguracionAlertaRebalanceo(),
            notasActivos: notas
        )

        let goalName = lang == .es ? "Objetivo Demo 2027" : "2027 Demo Goal"
        return DemoPortfolioBundle(
            perfil: perfil,
            database: db,
            goalAmountEur: 25_000.0,
            goalName: goalName
        )
    }
}
