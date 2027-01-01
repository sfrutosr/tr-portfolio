import Foundation

/// Resultado de búsqueda individual devuelto por Yahoo Finance `/v1/finance/search`.
public struct YahooSearchQuote: Codable, Hashable, Sendable {
    public let symbol: String
    public let shortname: String?
    public let longname: String?
    public let exchange: String?
    public let exchDisp: String?
    public let quoteType: String?
    public let currency: String?

    public init(
        symbol: String,
        shortname: String? = nil,
        longname: String? = nil,
        exchange: String? = nil,
        exchDisp: String? = nil,
        quoteType: String? = nil,
        currency: String? = nil
    ) {
        self.symbol = symbol
        self.shortname = shortname
        self.longname = longname
        self.exchange = exchange
        self.exchDisp = exchDisp
        self.quoteType = quoteType
        self.currency = currency
    }
}

/// Ticker resuelto automáticamente para un ISIN o símbolo cripto.
public struct ResolvedTicker: Hashable, Sendable {
    public let simboloOriginal: String
    public let tickerYahoo: String
    public let bolsa: String
    public let divisa: String
    public let nombre: String
}

/// Serie histórica y tipo de cambio actual de una divisa hacia EUR (ej. `USDEUR=X`, `HKDEUR=X`).
public struct FXRateSeries: Sendable {
    public let baseCurrency: String
    public let latestRate: Double
    public let dailyRates: [String: Double]
    public let fetchedAt: Date

    public init(baseCurrency: String, latestRate: Double, dailyRates: [String: Double], fetchedAt: Date = Date()) {
        self.baseCurrency = baseCurrency
        self.latestRate = latestRate
        self.dailyRates = dailyRates
        self.fetchedAt = fetchedAt
    }
}

/// Datos de mercado válidos obtenidos desde la API v8 chart de Yahoo Finance,
/// ya convertidos automáticamente a EUR cuando `divisaOriginal != "EUR"`.
public struct YahooMarketSnapshot: Sendable {
    public let ticker: String
    /// Divisa normalizada de salida (siempre `"EUR"`).
    public let divisa: String
    /// Divisa original en la que cotiza el ticker en Yahoo Finance (`"EUR"`, `"USD"`, `"HKD"`, `"GBP"`, etc.).
    public let divisaOriginal: String
    /// Tipo de cambio aplicado hacia EUR (`nil` si el ticker ya cotizaba en EUR).
    public let tasaCambioAplicada: Double?
    public let ultimoPrecio: Double
    public let fechaCierre: String
    public let historicoDiario: [String: Double]
    public let fechaIntradia: String?
    public let historicoIntradia: [String: Double]
    public let splits: [SplitEvento]
}

public enum YahooFinanceError: LocalizedError {
    case simboloVacio
    case tickerNoEncontrado(String)
    case sinPreciosValidos(String)
    case tipoCambioNoDisponible(String)
    case respuestaHTTPInvalida(Int)

    public var errorDescription: String? {
        let lang = L10n.currentLanguage()
        switch self {
        case .simboloVacio:
            return L10n.tr(.errYahooEmptySymbol, lang: lang)
        case .tickerNoEncontrado(let sym):
            return L10n.format(.errYahooTickerNotFoundFmt, arguments: [sym], lang: lang)
        case .sinPreciosValidos(let tk):
            return L10n.format(.errYahooNoValidPricesFmt, arguments: [tk], lang: lang)
        case .tipoCambioNoDisponible(let curr):
            return L10n.format(.errYahooFXUnavailableFmt, arguments: [curr], lang: lang)
        case .respuestaHTTPInvalida(let code):
            return L10n.format(.errYahooHTTPFmt, arguments: [code], lang: lang)
        }
    }
}

/// Cliente nativo en Swift (`URLSession` + `async/await`) para resolver ISINs y descargar
/// cotizaciones, histórico diario, velas intradía, splits y conversión automática a EUR.
public actor YahooFinanceService {
    public static let standardUserAgent =
        "Mozilla/5.0 (Macintosh; Intel Mac OS X 14_0) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.0 Safari/605.1.15"

    private static let knownCryptoSymbols: Set<String> = [
        "BTC", "ETH", "SOL", "ADA", "XRP", "DOT", "DOGE", "AVAX", "LTC",
        "LINK", "MATIC", "POL", "BNB", "UNI", "ATOM", "XLM", "ALGO", "NEAR",
        "AAVE", "SHIB", "PEPE", "SUI", "TON", "BCH", "ETC", "TRX"
    ]

    /// Mapa de respaldo para ISINs habituales en Trade Republic donde `/v1/finance/search?q=<ISIN>`
    /// solo devuelve la plaza primaria extranjera (ej. `1211.HK`, `BABA`, `PHYMF`) en lugar de la
    /// cotización europea en EUR de Xetra (`.DE`) o Fráncfort (`.F`).
    /// Se complementa de forma universal con la resolución automática en vivo vía OpenFIGI (`GY`/`GF`).
    public static let preferredEuropeanTickersByISIN: [String: [String]] = [
        "CNE100000296": ["BY6.DE", "BY6.F"],      // BYD Co. Ltd. (Trade Republic: BY6)
        "US01609W1027": ["AHLA.DE", "AHLA.F"],    // Alibaba Group ADR (Trade Republic: AHLA)
        "US0378331005": ["APC.DE", "APC.F"],      // Apple Inc. (Trade Republic: APC)
        "US5949181045": ["MSF.DE", "MSF.F"],      // Microsoft Corp. (Trade Republic: MSF)
        "US88160R1014": ["TL0.DE", "TL0.F"],      // Tesla Inc. (Trade Republic: TL0)
        "US03703U1079": ["1ANT.DE", "1ANT.F"],    // Anthropic (Trade Republic: 1ANT)
        "IE00B4ND3602": ["PPFB.DE", "PPFB.F"],    // iShares Physical Gold ETC
        "IE00B5BMR087": ["SXR8.DE", "CSSPX.MI"],  // iShares Core S&P 500 UCITS ETF
        "IE00B4L5Y983": ["EUNL.DE", "IWDA.AS"],   // iShares Core MSCI World UCITS ETF
        "IE00BK5BQT80": ["VWCE.DE"],              // Vanguard FTSE All-World Acc
        "IE00BK5BR733": ["VFEA.DE"],              // Vanguard FTSE Emerging Markets Acc
        "IE00B3RBWM25": ["VGWL.DE", "VWRL.AS"],   // Vanguard FTSE All-World Dist
        "IE00B53SZB19": ["SXRV.DE", "CNDX.AS"],   // iShares Nasdaq 100 UCITS ETF
        "IE00B4L5YC18": ["IS3N.DE", "EMIM.AS"]    // iShares Core MSCI EM IMI UCITS ETF
    ]

    /// Devuelve la lista ordenada de tickers europeos preferidos (`.DE` antes que `.F`) para un ISIN si aplica.
    public static func preferredEuropeanCandidates(for isin: String) -> [String] {
        let key = isin.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        return preferredEuropeanTickersByISIN[key] ?? []
    }

    /// Construye candidatos de Yahoo Finance (`.DE` Xetra primero, luego `.F` Fráncfort)
    /// a partir de tickers base descubiertos en OpenFIGI, sin duplicados y preservando prioridad.
    public static func buildEuropeanYahooCandidates(
        xetraTickers: [String],
        frankfurtTickers: [String],
        fallbackCandidates: [String] = []
    ) -> [String] {
        var ordered: [String] = []
        var seen = Set<String>()

        func appendUnique(_ raw: String) {
            let clean = raw.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
            guard !clean.isEmpty, !seen.contains(clean) else { return }
            seen.insert(clean)
            ordered.append(clean)
        }

        // 1º: Xetra (.DE) primero para cualquier ticker hallado en GY o GF (muchos ETFs figuran en GF pero cotizan en .DE)
        for tk in xetraTickers + frankfurtTickers {
            let base = tk.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
            guard !base.isEmpty, !base.contains(" ") else { continue }
            appendUnique("\(base).DE")
        }
        // 2º: Fráncfort (.F) como alternativa directa en EUR (ej. BY6.F cuando BY6.DE no existe en Yahoo)
        for tk in frankfurtTickers + xetraTickers {
            let base = tk.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
            guard !base.isEmpty, !base.contains(" ") else { continue }
            appendUnique("\(base).F")
        }
        // 3º: Respaldo local curado
        for fb in fallbackCandidates {
            appendUnique(fb)
        }
        return ordered
    }

    private let session: URLSession
    private var fxCache: [String: FXRateSeries] = [:]

    public init(session: URLSession = .shared) {
        self.session = session
    }

    /// Limpia la caché de tipos de cambio para forzar una descarga fresca en la siguiente actualización.
    public func clearFXCache() {
        fxCache.removeAll()
    }

    // MARK: - Helpers puros y testeables

    /// Comprueba si una cadena tiene formato estándar de ISIN de 12 caracteres (ej. `IE00B5BMR087`).
    public static func isISIN(_ raw: String) -> Bool {
        let s = raw.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard s.count == 12 else { return false }
        let chars = Array(s)
        guard chars[0].isASCII && chars[0].isLetter,
              chars[1].isASCII && chars[1].isLetter,
              chars[11].isASCII && chars[11].isNumber else {
            return false
        }
        return chars[2...10].allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber) }
    }

    /// Comprueba si un valor de cierre es estrictamente válido (no `nil`, no `NaN`, finito y > 0).
    public static func isValidPrice(_ value: Double?) -> Bool {
        guard let v = value else { return false }
        return !v.isNaN && v.isFinite && v > 0
    }

    /// Normaliza subunidades bursátiles (ej. `GBp`/`GBX` peniques -> `GBP` con escala `0.01`).
    public static func normalizeCurrencyUnit(_ rawCurrency: String?) -> (baseCurrency: String, unitScale: Double) {
        let raw = (rawCurrency ?? "EUR").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !raw.isEmpty else { return ("EUR", 1.0) }
        switch raw {
        case "GBp", "GBX", "GBx":
            return ("GBP", 0.01)
        case "ILA", "ILX":
            return ("ILS", 0.01)
        case "ZAc", "ZAC":
            return ("ZAR", 0.01)
        default:
            return (raw.uppercased(), 1.0)
        }
    }

    /// Selecciona automáticamente el mejor ticker entre los resultados de Yahoo Finance priorizando estrictamente:
    /// 1º bolsas europeas con sufijo `.DE` (Xetra) o `.F` (Fráncfort),
    /// 2º cualquier otra bolsa en divisa `EUR`,
    /// 3º mejor coincidencia de inversión (que luego se convertirá automáticamente a EUR).
    public static func selectBestQuote(from quotes: [YahooSearchQuote]) -> YahooSearchQuote? {
        let candidates = quotes.filter { !$0.symbol.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
        guard !candidates.isEmpty else { return nil }

        func score(_ q: YahooSearchQuote, index: Int) -> Int {
            var points = 0
            let sym = q.symbol.uppercased()
            let exch = (q.exchange ?? "").uppercased()
            let disp = (q.exchDisp ?? "").uppercased()
            let curr = (q.currency ?? "").uppercased()
            let qType = (q.quoteType ?? "").uppercased()

            // 1º Prioridad estricta: Xetra (.DE) y Fráncfort (.F)
            if sym.hasSuffix(".DE") || exch == "GER" || disp.contains("XETRA") {
                points += 2200
            } else if sym.hasSuffix(".F") || exch == "FRA" || disp.contains("FRANKFURT") {
                points += 2000
            }

            // 2º Prioridad: Cualquier otra bolsa europea en EUR
            let isOtherEurExchange = sym.hasSuffix(".AS") || sym.hasSuffix(".PA")
                || sym.hasSuffix(".MI") || sym.hasSuffix(".MC")
                || sym.hasSuffix(".VI") || sym.hasSuffix(".BR")
                || sym.hasSuffix(".LS") || sym.hasSuffix("-EUR")
                || ["AMS", "PAR", "MIL", "MCE", "VIE", "BRU", "LIS"].contains(exch)

            if curr == "EUR" {
                points += 1200
            } else if curr.isEmpty && isOtherEurExchange {
                points += 1000
            } else if isOtherEurExchange {
                points += 600
            }

            // 3º Prioridad: Instrumento de inversión frente a derivados
            if ["ETF", "EQUITY", "MUTUALFUND", "CRYPTOCURRENCY"].contains(qType) {
                points += 120
            } else if ["OPTION", "FUTURE", "WARRANT"].contains(qType) {
                points -= 500
            }

            // Desempate conservando la relevancia devuelta por Yahoo
            points -= index
            return points
        }

        return candidates.enumerated().max { lhs, rhs in
            score(lhs.element, index: lhs.offset) < score(rhs.element, index: rhs.offset)
        }?.element
    }

    /// Filtra estrictamente valores `nil`/`NaN`/`<= 0` de una serie diaria de Yahoo Finance
    /// y devuelve un diccionario `YYYY-MM-DD -> precio` a partir de `minDateISO`,
    /// más el último cierre válido y su fecha exacta.
    public static func extractValidDailySeries(
        timestamps: [Int],
        closes: [Double?],
        minDateISO: String = "2024-01-01",
        timeZone: TimeZone = TimeZone(identifier: "Europe/Madrid") ?? .current
    ) -> (historico: [String: Double], ultimoPrecio: Double?, fechaCierre: String?) {
        let count = min(timestamps.count, closes.count)
        guard count > 0 else { return ([:], nil, nil) }

        let df = DateFormatter()
        df.locale = Locale(identifier: "en_US_POSIX")
        df.timeZone = timeZone
        df.dateFormat = "yyyy-MM-dd"

        var historico: [String: Double] = [:]
        var latestValidPrice: Double?
        var latestValidDate: String?

        for i in 0..<count {
            guard isValidPrice(closes[i]), let rawVal = closes[i] else { continue }
            let rounded = (rawVal * 10_000).rounded() / 10_000
            let dateStr = df.string(from: Date(timeIntervalSince1970: TimeInterval(timestamps[i])))

            latestValidPrice = rounded
            latestValidDate = dateStr

            if dateStr >= minDateISO {
                historico[dateStr] = rounded
            }
        }

        if historico.isEmpty, let p = latestValidPrice, let d = latestValidDate {
            historico[d] = p
        }

        return (historico, latestValidPrice, latestValidDate)
    }

    /// Filtra estrictamente `nil`/`NaN`/`<= 0` de velas intradía (15m) y se queda únicamente
    /// con las velas del último día hábil con datos válidos (`HH:MM -> precio`).
    public static func extractValidIntradaySeries(
        timestamps: [Int],
        closes: [Double?],
        timeZone: TimeZone = TimeZone(identifier: "Europe/Madrid") ?? .current
    ) -> (historico: [String: Double], fechaIntradia: String?) {
        let count = min(timestamps.count, closes.count)
        guard count > 0 else { return ([:], nil) }

        let dayFmt = DateFormatter()
        dayFmt.locale = Locale(identifier: "en_US_POSIX")
        dayFmt.timeZone = timeZone
        dayFmt.dateFormat = "yyyy-MM-dd"

        let timeFmt = DateFormatter()
        timeFmt.locale = Locale(identifier: "en_US_POSIX")
        timeFmt.timeZone = timeZone
        timeFmt.dateFormat = "HH:mm"

        var validPoints: [(day: String, hhmm: String, price: Double)] = []
        for i in 0..<count {
            guard isValidPrice(closes[i]), let rawVal = closes[i] else { continue }
            let dt = Date(timeIntervalSince1970: TimeInterval(timestamps[i]))
            let rounded = (rawVal * 10_000).rounded() / 10_000
            validPoints.append((dayFmt.string(from: dt), timeFmt.string(from: dt), rounded))
        }

        guard let lastDay = validPoints.last?.day else { return ([:], nil) }

        var intra: [String: Double] = [:]
        for pt in validPoints where pt.day == lastDay {
            intra[pt.hhmm] = pt.price
        }

        return (intra, lastDay)
    }

    /// Convierte precio actual, histórico diario (usando el tipo de cambio de cada fecha o anterior más cercano)
    /// e histórico intradía a EUR.
    public static func convertPricesToEUR(
        ultimoPrecio: Double,
        historicoDiario: [String: Double],
        historicoIntradia: [String: Double],
        unitScale: Double = 1.0,
        fxSeries: FXRateSeries
    ) -> (ultimoPrecioEUR: Double, historicoDiarioEUR: [String: Double], historicoIntradiaEUR: [String: Double]) {
        func round4(_ v: Double) -> Double {
            (v * 10_000).rounded() / 10_000
        }

        let sortedFX = fxSeries.dailyRates.sorted { $0.key < $1.key }

        func rateOnOrBefore(_ isoDate: String) -> Double {
            guard !sortedFX.isEmpty else { return fxSeries.latestRate }
            if let exact = fxSeries.dailyRates[isoDate], isValidPrice(exact) {
                return exact
            }
            var lo = 0
            var hi = sortedFX.count - 1
            var best = -1
            while lo <= hi {
                let mid = (lo + hi) >> 1
                if sortedFX[mid].key <= isoDate {
                    best = mid
                    lo = mid + 1
                } else {
                    hi = mid - 1
                }
            }
            return best >= 0 ? sortedFX[best].value : (sortedFX.first?.value ?? fxSeries.latestRate)
        }

        let spotEUR = round4(ultimoPrecio * unitScale * fxSeries.latestRate)

        var dailyEUR: [String: Double] = [:]
        dailyEUR.reserveCapacity(historicoDiario.count)
        for (dateKey, rawPrice) in historicoDiario where isValidPrice(rawPrice) {
            let rate = rateOnOrBefore(dateKey)
            dailyEUR[dateKey] = round4(rawPrice * unitScale * rate)
        }

        var intraEUR: [String: Double] = [:]
        intraEUR.reserveCapacity(historicoIntradia.count)
        for (timeKey, rawPrice) in historicoIntradia where isValidPrice(rawPrice) {
            intraEUR[timeKey] = round4(rawPrice * unitScale * fxSeries.latestRate)
        }

        return (spotEUR, dailyEUR, intraEUR)
    }

    // MARK: - API de red (Yahoo Finance Search + Chart v8 + FX)

    private func performGET(pathAndQuery: String) async throws -> Data {
        let hosts = ["https://query1.finance.yahoo.com", "https://query2.finance.yahoo.com"]
        var lastError: Error = YahooFinanceError.respuestaHTTPInvalida(500)

        for (idx, host) in hosts.enumerated() {
            guard let url = URL(string: "\(host)\(pathAndQuery)") else { continue }
            var req = URLRequest(url: url)
            req.httpMethod = "GET"
            req.timeoutInterval = 20
            req.setValue(Self.standardUserAgent, forHTTPHeaderField: "User-Agent")
            req.setValue("application/json", forHTTPHeaderField: "Accept")

            do {
                let (data, response) = try await session.data(for: req)
                if let http = response as? HTTPURLResponse {
                    if (200...299).contains(http.statusCode) {
                        return data
                    }
                    lastError = YahooFinanceError.respuestaHTTPInvalida(http.statusCode)
                    if (http.statusCode == 429 || http.statusCode >= 500) && idx == 0 {
                        try? await Task.sleep(nanoseconds: 350_000_000)
                        continue
                    }
                    throw lastError
                }
                return data
            } catch {
                lastError = error
                if idx == 0 {
                    try? await Task.sleep(nanoseconds: 250_000_000)
                    continue
                }
            }
        }
        throw lastError
    }

    /// Descarga y cachea en memoria el tipo de cambio `<DIVISA>EUR=X` (ej. `USDEUR=X`, `HKDEUR=X`, `GBPEUR=X`).
    public func fetchFXRateToEUR(for baseCurrency: String) async throws -> FXRateSeries {
        let curr = baseCurrency.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        if curr == "EUR" {
            return FXRateSeries(baseCurrency: "EUR", latestRate: 1.0, dailyRates: [:])
        }

        // Reutilizar caché durante la sesión (TTL 15 min)
        if let cached = fxCache[curr], Date().timeIntervalSince(cached.fetchedAt) < 900 {
            return cached
        }

        let fxTicker = "\(curr)EUR=X"
        guard let encoded = fxTicker.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) else {
            throw YahooFinanceError.tipoCambioNoDisponible(curr)
        }

        let period1 = 1_577_836_800 // 2020-01-01 UTC
        let period2 = Int(Date().timeIntervalSince1970) + 86_400
        let data = try await performGET(pathAndQuery: "/v8/finance/chart/\(encoded)?period1=\(period1)&period2=\(period2)&interval=1d")
        let decoded = try JSONDecoder().decode(YahooChartResponse.self, from: data)
        guard let result = decoded.chart.result?.first else {
            throw YahooFinanceError.tipoCambioNoDisponible(curr)
        }

        let daily = Self.extractValidDailySeries(
            timestamps: result.timestamp ?? [],
            closes: result.indicators?.quote?.first?.close ?? [],
            minDateISO: "2024-01-01"
        )

        let latestRate: Double
        if let p = daily.ultimoPrecio, Self.isValidPrice(p) {
            latestRate = p
        } else if let mp = result.meta?.regularMarketPrice, Self.isValidPrice(mp) {
            latestRate = (mp * 10_000).rounded() / 10_000
        } else {
            throw YahooFinanceError.tipoCambioNoDisponible(curr)
        }

        let series = FXRateSeries(baseCurrency: curr, latestRate: latestRate, dailyRates: daily.historico)
        fxCache[curr] = series
        return series
    }

    /// Resuelve automáticamente el mejor ticker de Yahoo Finance para un ISIN o símbolo cripto.
    public func resolveTicker(for isinOrSymbol: String, fallbackName: String? = nil) async throws -> ResolvedTicker {
        let clean = isinOrSymbol.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard !clean.isEmpty else { throw YahooFinanceError.simboloVacio }

        // 1. Cripto conocida o símbolo sin formato ISIN de 12 caracteres -> probar <SIMBOLO>-EUR
        if Self.knownCryptoSymbols.contains(clean) || !Self.isISIN(clean) {
            let cryptoCandidate = clean.hasSuffix("-EUR") ? clean : "\(clean)-EUR"
            if let meta = try? await probeChartMeta(for: cryptoCandidate) {
                return ResolvedTicker(
                    simboloOriginal: clean,
                    tickerYahoo: cryptoCandidate,
                    bolsa: meta.exchangeName ?? "CCC",
                    divisa: (meta.currency ?? "EUR").uppercased(),
                    nombre: fallbackName ?? meta.shortName ?? clean
                )
            }
        }

        // 2. Resolver cotización nativa europea en EUR (.DE Xetra / .F Fráncfort)
        // combinando OpenFIGI (universal para cualquier ISIN) + respaldo local curado
        if Self.isISIN(clean) {
            let fallback = Self.preferredEuropeanCandidates(for: clean)
            let figi = await fetchOpenFIGIGermanTickers(for: clean)
            let euroCandidates = Self.buildEuropeanYahooCandidates(
                xetraTickers: figi.xetra,
                frankfurtTickers: figi.frankfurt,
                fallbackCandidates: fallback
            )
            for candidate in euroCandidates {
                if let meta = try? await probeChartMeta(for: candidate) {
                    let resolvedCurr = Self.normalizeCurrencyUnit(meta.currency).baseCurrency
                    guard resolvedCurr == "EUR" else { continue }
                    return ResolvedTicker(
                        simboloOriginal: clean,
                        tickerYahoo: candidate,
                        bolsa: meta.exchangeName ?? (candidate.hasSuffix(".DE") ? "XETRA" : "FRA"),
                        divisa: resolvedCurr,
                        nombre: fallbackName ?? meta.shortName ?? candidate
                    )
                }
            }
        }

        // 3. Búsqueda por ISIN o símbolo en /v1/finance/search (con preferencia regional DE)
        guard let encoded = clean.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) else {
            throw YahooFinanceError.tickerNoEncontrado(clean)
        }

        let data = try await performGET(pathAndQuery: "/v1/finance/search?q=\(encoded)&quotesCount=20&newsCount=0&region=DE&lang=de-DE")
        let decoded = try JSONDecoder().decode(YahooSearchResponse.self, from: data)
        guard let best = Self.selectBestQuote(from: decoded.quotes ?? []) else {
            throw YahooFinanceError.tickerNoEncontrado(clean)
        }

        // Completar divisa real desde chart meta
        var resolvedCurrency = (best.currency ?? "").uppercased()
        var resolvedExchange = best.exchDisp ?? best.exchange ?? ""
        if let meta = try? await probeChartMeta(for: best.symbol) {
            if let metaCurr = meta.currency, !metaCurr.isEmpty {
                resolvedCurrency = Self.normalizeCurrencyUnit(metaCurr).baseCurrency
            }
            if resolvedExchange.isEmpty {
                resolvedExchange = meta.exchangeName ?? ""
            }
        }
        if resolvedCurrency.isEmpty { resolvedCurrency = "EUR" }

        return ResolvedTicker(
            simboloOriginal: clean,
            tickerYahoo: best.symbol,
            bolsa: resolvedExchange,
            divisa: resolvedCurrency,
            nombre: fallbackName ?? best.longname ?? best.shortname ?? best.symbol
        )
    }

    /// Descarga último cierre válido, histórico diario (2024+), splits (2020+) y velas intradía 15m (`1D`).
    /// Si `meta.currency != "EUR"`, convierte automáticamente todos los precios e históricos a EUR.
    public func fetchMarketData(for ticker: String) async throws -> YahooMarketSnapshot {
        let cleanTicker = ticker.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let encoded = cleanTicker.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) else {
            throw YahooFinanceError.tickerNoEncontrado(cleanTicker)
        }

        // Usar period1=2020-01-01..hoy con interval=1d para obtener siempre velas diarias reales (evita que range=max degrade a mensual)
        let period1 = 1_577_836_800 // 2020-01-01 UTC
        let period2 = Int(Date().timeIntervalSince1970) + 86_400
        let dailyData = try await performGET(pathAndQuery: "/v8/finance/chart/\(encoded)?period1=\(period1)&period2=\(period2)&interval=1d&events=splits")
        let dailyChart = try JSONDecoder().decode(YahooChartResponse.self, from: dailyData)
        guard let result = dailyChart.chart.result?.first else {
            throw YahooFinanceError.sinPreciosValidos(cleanTicker)
        }

        let timestamps = result.timestamp ?? []
        let closes = result.indicators?.quote?.first?.close ?? []
        let daily = Self.extractValidDailySeries(timestamps: timestamps, closes: closes, minDateISO: "2024-01-01")

        let rawUltimoPrecio: Double
        let fechaCierre: String
        if let p = daily.ultimoPrecio, let d = daily.fechaCierre {
            rawUltimoPrecio = p
            fechaCierre = d
        } else if let metaPrice = result.meta?.regularMarketPrice, Self.isValidPrice(metaPrice) {
            rawUltimoPrecio = (metaPrice * 10_000).rounded() / 10_000
            let df = DateFormatter()
            df.locale = Locale(identifier: "en_US_POSIX")
            df.dateFormat = "yyyy-MM-dd"
            fechaCierre = df.string(from: Date())
        } else {
            throw YahooFinanceError.sinPreciosValidos(cleanTicker)
        }

        // Extraer splits desde 2020-01-01
        let splits = extractSplits(from: result.events?.splits)

        // Descargar intradía 15m (si falla, no rompe la actualización diaria)
        var rawIntraMap: [String: Double] = [:]
        var intraDay: String?
        if let intraData = try? await performGET(pathAndQuery: "/v8/finance/chart/\(encoded)?range=5d&interval=15m"),
           let intraResp = try? JSONDecoder().decode(YahooChartResponse.self, from: intraData),
           let intraRes = intraResp.chart.result?.first {
            let intraExtracted = Self.extractValidIntradaySeries(
                timestamps: intraRes.timestamp ?? [],
                closes: intraRes.indicators?.quote?.first?.close ?? []
            )
            rawIntraMap = intraExtracted.historico
            intraDay = intraExtracted.fechaIntradia
        }

        // Leer divisa real desde meta.currency y convertir a EUR si es distinta
        let (baseCurrency, unitScale) = Self.normalizeCurrencyUnit(result.meta?.currency)

        if baseCurrency == "EUR" && unitScale == 1.0 {
            return YahooMarketSnapshot(
                ticker: cleanTicker,
                divisa: "EUR",
                divisaOriginal: "EUR",
                tasaCambioAplicada: nil,
                ultimoPrecio: rawUltimoPrecio,
                fechaCierre: fechaCierre,
                historicoDiario: daily.historico,
                fechaIntradia: intraDay,
                historicoIntradia: rawIntraMap,
                splits: splits
            )
        }

        let fxSeries = try await fetchFXRateToEUR(for: baseCurrency)
        let converted = Self.convertPricesToEUR(
            ultimoPrecio: rawUltimoPrecio,
            historicoDiario: daily.historico,
            historicoIntradia: rawIntraMap,
            unitScale: unitScale,
            fxSeries: fxSeries
        )

        return YahooMarketSnapshot(
            ticker: cleanTicker,
            divisa: "EUR",
            divisaOriginal: baseCurrency,
            tasaCambioAplicada: fxSeries.latestRate,
            ultimoPrecio: converted.ultimoPrecioEUR,
            fechaCierre: fechaCierre,
            historicoDiario: converted.historicoDiarioEUR,
            fechaIntradia: intraDay,
            historicoIntradia: converted.historicoIntradiaEUR,
            splits: splits
        )
    }

    /// Descarga en paralelo las cotizaciones clave del Market Ticker (`EUR/USD`, `BTC`, `Oro`, `S&P 500`, `Petróleo`).
    /// Si algún instrumento falla temporalmente, lo omite sin bloquear el resto.
    public func fetchMarketTickerQuotes() async -> [MarketTickerQuote] {
        await withTaskGroup(of: MarketTickerQuote?.self, returning: [MarketTickerQuote].self) { group in
            for instrument in MarketTickerInstrument.allCases {
                group.addTask {
                    await self.fetchSingleMarketTickerQuote(for: instrument)
                }
            }
            var quotes: [MarketTickerQuote] = []
            for await q in group {
                if let q { quotes.append(q) }
            }
            return quotes.sorted { $0.instrument.displayOrder < $1.instrument.displayOrder }
        }
    }

    private func fetchSingleMarketTickerQuote(for instrument: MarketTickerInstrument) async -> MarketTickerQuote? {
        for candidate in instrument.candidateTickers {
            guard let encoded = candidate.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) else { continue }
            guard let data = try? await performGET(pathAndQuery: "/v8/finance/chart/\(encoded)?range=5d&interval=1d"),
                  let resp = try? JSONDecoder().decode(YahooChartResponse.self, from: data),
                  let res = resp.chart.result?.first else {
                continue
            }
            let closes = res.indicators?.quote?.first?.close ?? []
            if let quote = MarketTickerEngine.extractQuote(
                instrument: instrument,
                tickerUsed: candidate,
                closes: closes,
                regularMarketPrice: res.meta?.regularMarketPrice,
                previousClose: res.meta?.previousClose ?? res.meta?.chartPreviousClose,
                currency: res.meta?.currency
            ) {
                return quote
            }
        }
        return nil
    }

    /// Consulta la API pública OpenFIGI v3 para descubrir los tickers en Xetra (`GY`) y Fráncfort (`GF`) de cualquier ISIN.
    /// Falla silenciosamente devolviendo listas vacías si no hay red o hay límite temporal de peticiones.
    private func fetchOpenFIGIGermanTickers(for isin: String) async -> (xetra: [String], frankfurt: [String]) {
        guard let url = URL(string: "https://api.openfigi.com/v3/mapping") else {
            return ([], [])
        }
        let jobs: [[String: String]] = [
            ["idType": "ID_ISIN", "idValue": isin, "exchCode": "GY"],
            ["idType": "ID_ISIN", "idValue": isin, "exchCode": "GF"]
        ]
        guard let body = try? JSONSerialization.data(withJSONObject: jobs) else {
            return ([], [])
        }

        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.timeoutInterval = 8
        req.httpBody = body
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue(Self.standardUserAgent, forHTTPHeaderField: "User-Agent")

        guard let (data, response) = try? await session.data(for: req),
              let http = response as? HTTPURLResponse,
              (200...299).contains(http.statusCode),
              let results = try? JSONDecoder().decode([OpenFIGIMappingResult].self, from: data),
              results.count == 2 else {
            return ([], [])
        }

        func validTickers(from items: [OpenFIGIInstrument]?) -> [String] {
            guard let items else { return [] }
            let excludedTypes: Set<String> = ["OPTION", "WARRANT", "FUTURE", "RIGHT"]
            return items.compactMap { inst in
                let secType = (inst.securityType ?? "").uppercased()
                if excludedTypes.contains(where: { secType.contains($0) }) { return nil }
                let tk = (inst.ticker ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                return tk.isEmpty ? nil : tk
            }
        }

        return (validTickers(from: results[0].data), validTickers(from: results[1].data))
    }

    private func probeChartMeta(for ticker: String) async throws -> YahooChartMeta {
        guard let encoded = ticker.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) else {
            throw YahooFinanceError.tickerNoEncontrado(ticker)
        }
        let data = try await performGET(pathAndQuery: "/v8/finance/chart/\(encoded)?range=5d&interval=1d")
        let chart = try JSONDecoder().decode(YahooChartResponse.self, from: data)
        guard let first = chart.chart.result?.first, let meta = first.meta else {
            throw YahooFinanceError.tickerNoEncontrado(ticker)
        }
        let closes = first.indicators?.quote?.first?.close ?? []
        guard closes.contains(where: Self.isValidPrice) || Self.isValidPrice(meta.regularMarketPrice) else {
            throw YahooFinanceError.sinPreciosValidos(ticker)
        }
        return meta
    }

    private func extractSplits(from rawSplits: [String: YahooSplitEvent]?) -> [SplitEvento] {
        guard let rawSplits, !rawSplits.isEmpty else { return [] }
        let df = DateFormatter()
        df.locale = Locale(identifier: "en_US_POSIX")
        df.timeZone = TimeZone(identifier: "UTC")
        df.dateFormat = "yyyy-MM-dd"

        var out: [SplitEvento] = []
        for (_, ev) in rawSplits {
            guard let ts = ev.date, let num = ev.numerator, let den = ev.denominator, den > 0 else { continue }
            let factor = (num / den * 10_000).rounded() / 10_000
            guard factor.isFinite && factor > 0 && factor != 1 else { continue }
            let dateStr = df.string(from: Date(timeIntervalSince1970: TimeInterval(ts)))
            if dateStr >= "2020-01-01" {
                out.append(SplitEvento(fecha: dateStr, factor: factor, origen: "auto"))
            }
        }
        return out.sorted { $0.fecha < $1.fecha }
    }
}

// MARK: - DTOs privados de decodificación Yahoo Finance

private struct OpenFIGIMappingResult: Decodable {
    let data: [OpenFIGIInstrument]?
}

private struct OpenFIGIInstrument: Decodable {
    let ticker: String?
    let exchCode: String?
    let securityType: String?
    let name: String?
}

private struct YahooSearchResponse: Decodable {
    let quotes: [YahooSearchQuote]?
}

private struct YahooChartResponse: Decodable {
    let chart: YahooChartContainer
}

private struct YahooChartContainer: Decodable {
    let result: [YahooChartResult]?
}

private struct YahooChartResult: Decodable {
    let meta: YahooChartMeta?
    let timestamp: [Int]?
    let indicators: YahooChartIndicators?
    let events: YahooChartEvents?
}

private struct YahooChartMeta: Decodable {
    let currency: String?
    let exchangeName: String?
    let shortName: String?
    let regularMarketPrice: Double?
    let previousClose: Double?
    let chartPreviousClose: Double?
}

private struct YahooChartIndicators: Decodable {
    let quote: [YahooChartQuote]?
}

private struct YahooChartQuote: Decodable {
    let close: [Double?]?
}

private struct YahooChartEvents: Decodable {
    let splits: [String: YahooSplitEvent]?
}

private struct YahooSplitEvent: Decodable {
    let date: Int?
    let numerator: Double?
    let denominator: Double?
}
