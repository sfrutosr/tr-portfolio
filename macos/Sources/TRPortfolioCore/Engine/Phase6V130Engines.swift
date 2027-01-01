import Foundation

// MARK: - 1. Exposición por Divisa Original y Tipo de Activo

public struct ExposureSlice: Identifiable, Sendable, Equatable {
    public let id: String
    public let label: String
    public let amountEur: Double
    public let percentage: Double
    public let assetCount: Int

    public init(id: String, label: String, amountEur: Double, percentage: Double, assetCount: Int) {
        self.id = id
        self.label = label
        self.amountEur = amountEur
        self.percentage = percentage
        self.assetCount = assetCount
    }
}

public struct PortfolioExposure: Sendable, Equatable {
    public let byCurrency: [ExposureSlice]
    public let byAssetType: [ExposureSlice]
    public let totalValueEur: Double
}

public enum ExposureEngine {
    private static let eps = 1e-8

    private static let commodityKeywords = [
        "GOLD", "ORO", "SILVER", "PLATA", "PHYSICAL METALS", "PHYSICAL GOLD",
        "PHYSICAL SILVER", "COMMODIT", "PLATINUM", "PALLADIUM", "ETC"
    ]

    private static let etfKeywords = [
        "UCITS", "ETF", "S&P 500", "S&P500", "MSCI", "FTSE", "NASDAQ 100",
        "ALL-WORLD", "EMERGING MARKETS", "CORE ", "INDEX"
    ]

    private static func round2(_ v: Double) -> Double {
        guard v.isFinite else { return 0 }
        return (v * 100.0).rounded() / 100.0
    }

    /// Clasifica automáticamente un activo en `ETF`, `Acciones`, `Cripto` o `Materias primas / Oro`,
    /// respetando cualquier override manual configurado por el usuario.
    public static func classifyAssetType(
        simbolo: String,
        nombre: String,
        claseActivo: String,
        override: TipoActivoExposicion? = nil
    ) -> TipoActivoExposicion {
        if let override { return override }

        let cls = claseActivo.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        let upperName = nombre.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        let upperSym = simbolo.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()

        if cls == "CRYPTO" || (!YahooFinanceService.isISIN(upperSym) && upperSym.count <= 6 && ["BTC", "ETH", "SOL", "ADA", "XRP", "DOGE", "LTC", "DOT", "AVAX"].contains(upperSym)) {
            return .cripto
        }

        if commodityKeywords.contains(where: { upperName.contains($0) }) {
            return .materiasPrimas
        }

        if cls == "FUND" || cls == "ETF" || etfKeywords.contains(where: { upperName.contains($0) }) {
            return .etf
        }

        return .acciones
    }

    /// Calcula el desglose de exposición de la cartera por divisa original de cotización y tipo de activo.
    public static func computeExposure(
        posiciones: [PosicionAgregada],
        overrides: [String: TipoActivoExposicion] = [:],
        lang: ResolvedLanguage = .es
    ) -> PortfolioExposure {
        var currencyBuckets: [String: (amount: Double, count: Int)] = [:]
        var typeBuckets: [TipoActivoExposicion: (amount: Double, count: Int)] = [:]
        var total = 0.0

        for pos in posiciones {
            let val = max(0, pos.valorActual ?? pos.capitalInvertido)
            guard val.isFinite, val > eps else { continue }
            total += val

            let curr = pos.divisaOriginal.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
            let cleanCurr = curr.isEmpty ? "EUR" : curr
            var cb = currencyBuckets[cleanCurr] ?? (0, 0)
            cb.amount += val
            cb.count += 1
            currencyBuckets[cleanCurr] = cb

            let assetType = classifyAssetType(
                simbolo: pos.simbolo,
                nombre: pos.nombre,
                claseActivo: pos.claseActivo,
                override: overrides[pos.simbolo.uppercased()]
            )
            var tb = typeBuckets[assetType] ?? (0, 0)
            tb.amount += val
            tb.count += 1
            typeBuckets[assetType] = tb
        }

        guard total > eps else {
            return PortfolioExposure(byCurrency: [], byAssetType: [], totalValueEur: 0)
        }

        let byCurrency = currencyBuckets
            .map { key, bucket in
                ExposureSlice(
                    id: key,
                    label: key,
                    amountEur: round2(bucket.amount),
                    percentage: round2((bucket.amount / total) * 100.0),
                    assetCount: bucket.count
                )
            }
            .sorted { $0.amountEur > $1.amountEur }

        let byAssetType = typeBuckets
            .map { key, bucket in
                ExposureSlice(
                    id: key.rawValue,
                    label: key.titulo(lang: lang),
                    amountEur: round2(bucket.amount),
                    percentage: round2((bucket.amount / total) * 100.0),
                    assetCount: bucket.count
                )
            }
            .sorted { $0.amountEur > $1.amountEur }

        return PortfolioExposure(
            byCurrency: byCurrency,
            byAssetType: byAssetType,
            totalValueEur: round2(total)
        )
    }
}

// MARK: - 2. Drawdown Máximo Histórico y Distancia al Máximo (ATH)

public struct DrawdownMetrics: Sendable, Equatable {
    /// Mayor caída histórica desde un máximo previo (valor negativo o `0.0`, ej. `-14.25`).
    public let maxDrawdownPct: Double?
    /// Caída actual respecto al máximo histórico (`ATH`); `0.0` si la cartera está en máximos.
    public let currentDrawdownPct: Double?
    /// Fecha ISO del pico del drawdown máximo.
    public let peakDateISO: String?
    /// Fecha ISO del valle del drawdown máximo.
    public let troughDateISO: String?
    /// Indica si la cartera está actualmente en su máximo histórico (`ATH`).
    public let isAtAllTimeHigh: Bool
    public let hasData: Bool

    public init(
        maxDrawdownPct: Double?,
        currentDrawdownPct: Double?,
        peakDateISO: String?,
        troughDateISO: String?,
        isAtAllTimeHigh: Bool,
        hasData: Bool
    ) {
        self.maxDrawdownPct = maxDrawdownPct
        self.currentDrawdownPct = currentDrawdownPct
        self.peakDateISO = peakDateISO
        self.troughDateISO = troughDateISO
        self.isAtAllTimeHigh = isAtAllTimeHigh
        self.hasData = hasData
    }

    public static let empty = DrawdownMetrics(
        maxDrawdownPct: nil,
        currentDrawdownPct: nil,
        peakDateISO: nil,
        troughDateISO: nil,
        isAtAllTimeHigh: false,
        hasData: false
    )
}

/// Calcula el Drawdown máximo histórico y la distancia actual respecto al ATH sobre la curva de riqueza TWR
/// (inmune a la distorsión por nuevas aportaciones DCA).
public enum DrawdownEngine {
    private static let eps = 1e-8

    private static func round2(_ v: Double) -> Double {
        guard v.isFinite else { return 0 }
        return (v * 100.0).rounded() / 100.0
    }

    private static func priceAtOrBefore(_ sorted: [(String, Double)], key: String) -> Double? {
        guard !sorted.isEmpty else { return nil }
        var lo = 0
        var hi = sorted.count - 1
        var best = -1
        while lo <= hi {
            let mid = (lo + hi) >> 1
            if sorted[mid].0 <= key {
                best = mid
                lo = mid + 1
            } else {
                hi = mid - 1
            }
        }
        return best >= 0 ? sorted[best].1 : nil
    }

    /// Calcula drawdown máximo y drawdown actual sobre una curva cronológica de valores positivos.
    public static func compute(fromWealthCurve curve: [(dateISO: String, value: Double)]) -> DrawdownMetrics {
        let valid = curve.filter { $0.value.isFinite && $0.value > eps }
        guard valid.count >= 2 else { return .empty }

        var runningPeak = valid[0].value
        var runningPeakDate = valid[0].dateISO

        var worstDrawdown = 0.0 // <= 0
        var worstPeakDate: String? = valid[0].dateISO
        var worstTroughDate: String? = valid[0].dateISO

        for pt in valid {
            if pt.value >= runningPeak {
                runningPeak = pt.value
                runningPeakDate = pt.dateISO
            } else if runningPeak > eps {
                let dd = ((pt.value - runningPeak) / runningPeak) * 100.0
                if dd < worstDrawdown {
                    worstDrawdown = dd
                    worstPeakDate = runningPeakDate
                    worstTroughDate = pt.dateISO
                }
            }
        }

        let lastVal = valid.last!.value
        let currentDD = runningPeak > eps
            ? min(0.0, ((lastVal - runningPeak) / runningPeak) * 100.0)
            : 0.0
        let roundedMax = round2(worstDrawdown)
        let roundedCurrent = round2(currentDD)

        return DrawdownMetrics(
            maxDrawdownPct: roundedMax,
            currentDrawdownPct: roundedCurrent,
            peakDateISO: roundedMax < 0 ? worstPeakDate : nil,
            troughDateISO: roundedMax < 0 ? worstTroughDate : nil,
            isAtAllTimeHigh: abs(roundedCurrent) < 0.05,
            hasData: true
        )
    }

    /// Construye la curva diaria de índice de riqueza (TWR encadenado) de la cartera y calcula el drawdown.
    public static func computePortfolioDrawdown(
        transacciones: [TxSnapshot],
        mapeosPorSimbolo: [String: PortfolioEngine.MapeoValoracion],
        ajustesPorSimbolo: [String: (modo: ModoAjusteCoste, importeEur: Double)] = [:],
        incluirPerksComoInvertido: Bool = false
    ) -> DrawdownMetrics {
        let normalized = PortfolioEngine.normalizeTransactionsForCalculation(
            transacciones,
            splitsBySymbol: mapeosPorSimbolo.mapValues(\.splits)
        )
        let relevant = normalized
            .filter { $0.tipo.afectaParticipaciones || $0.tipo == .dividend }
            .sorted { lhs, rhs in
                if lhs.fechaISO != rhs.fechaISO { return lhs.fechaISO < rhs.fechaISO }
                if lhs.tipo.esEntradaParticipaciones != rhs.tipo.esEntradaParticipaciones {
                    return lhs.tipo.esEntradaParticipaciones
                }
                return lhs.fecha < rhs.fecha
            }

        guard !relevant.isEmpty else { return .empty }

        var emptyTransferShares: [String: Double] = [:]
        var allSymbols = Set<String>()
        for tx in relevant where tx.tipo.afectaParticipaciones && tx.shares > eps {
            allSymbols.insert(tx.simbolo)
            if (tx.tipo == .buy || tx.tipo == .transferIn) && tx.amount == 0 {
                let splits = mapeosPorSimbolo[tx.simbolo]?.splits ?? []
                let f = PortfolioEngine.splitFactorAplicable(fechaOperacionISO: tx.fechaISO, tipo: tx.tipo, splits: splits)
                emptyTransferShares[tx.simbolo, default: 0] += tx.shares * f
            }
        }
        guard !allSymbols.isEmpty else { return .empty }

        var dailySortedBySym: [String: [(String, Double)]] = [:]
        var hasAnyMarketPrice = false
        var latestDate = relevant.last!.fechaISO
        var dateSet = Set<String>(relevant.map(\.fechaISO))

        for sym in allSymbols {
            if let m = mapeosPorSimbolo[sym] {
                let sortedDaily = m.historicoDiario
                    .filter { $0.value.isFinite && $0.value > 0 }
                    .sorted { $0.key < $1.key }
                dailySortedBySym[sym] = sortedDaily
                if let p = m.precio, p.isFinite, p > 0 { hasAnyMarketPrice = true }
                if !sortedDaily.isEmpty { hasAnyMarketPrice = true }
                for (d, _) in sortedDaily {
                    dateSet.insert(d)
                    if d > latestDate { latestDate = d }
                }
                if let fc = m.fechaCierre, fc > latestDate { latestDate = fc }
            }
        }
        guard hasAnyMarketPrice else { return .empty }

        let firstDate = relevant.first!.fechaISO
        dateSet.insert(latestDate)
        let timeline = dateSet.filter { $0 >= firstDate && $0 <= latestDate }.sorted()
        guard timeline.count >= 2 else { return .empty }

        var txByDate: [String: [TxSnapshot]] = [:]
        for tx in relevant { txByDate[tx.fechaISO, default: []].append(tx) }

        var sharesBySym: [String: Double] = [:]
        var lastExecPriceBySym: [String: Double] = [:]

        func valuation(on isoDate: String, isLast: Bool) -> Double {
            var total = 0.0
            for (sym, sh) in sharesBySym where sh > eps {
                let m = mapeosPorSimbolo[sym]
                let daily = dailySortedBySym[sym] ?? []
                let p: Double
                if isLast, let cur = m?.precio, cur.isFinite, cur > 0 {
                    p = cur
                } else if !daily.isEmpty {
                    p = priceAtOrBefore(daily, key: isoDate) ?? (lastExecPriceBySym[sym] ?? daily.first!.1)
                } else if let cur = m?.precio, cur.isFinite, cur > 0 {
                    p = cur
                } else {
                    p = lastExecPriceBySym[sym] ?? 0
                }
                if p.isFinite && p > 0 { total += sh * p }
            }
            return total
        }

        var wealthIndex = 100.0
        var prevEndValue = 0.0
        var curve: [(dateISO: String, value: Double)] = []
        curve.reserveCapacity(timeline.count)

        for (idx, d) in timeline.enumerated() {
            let isLast = (idx == timeline.count - 1)
            let dayTxs = txByDate[d] ?? []
            let preValue = valuation(on: d, isLast: isLast)

            var dividendsOnDay = 0.0
            var freePerkValueOnDay = 0.0
            var initialEntryCost = 0.0

            for tx in dayTxs {
                let sym = tx.simbolo
                let splits = mapeosPorSimbolo[sym]?.splits ?? []
                let f = PortfolioEngine.splitFactorAplicable(fechaOperacionISO: tx.fechaISO, tipo: tx.tipo, splits: splits)
                let adjShares = tx.shares * f
                let unitPrice = tx.price > 0 ? tx.price / f : (adjShares > eps ? tx.amount / adjShares : 0)

                switch tx.tipo {
                case .dividend:
                    dividendsOnDay += tx.amount
                case .buy, .transferIn:
                    guard adjShares > eps else { continue }
                    if unitPrice > 0 { lastExecPriceBySym[sym] = unitPrice }
                    let isEmptyTransfer = tx.amount == 0
                    let adj = ajustesPorSimbolo[sym]
                    let effCost: Double
                    if isEmptyTransfer, let adj, adj.modo == .soloTransferencia {
                        let totalTr = emptyTransferShares[sym] ?? adjShares
                        effCost = adj.importeEur * (totalTr > eps ? adjShares / totalTr : 1.0)
                    } else if isEmptyTransfer && unitPrice > 0 {
                        effCost = adjShares * unitPrice
                    } else {
                        effCost = tx.amount
                    }
                    initialEntryCost += max(0, effCost)
                    sharesBySym[sym, default: 0] += adjShares
                case .benefitsSaveback, .stockperk:
                    guard adjShares > eps else { continue }
                    if unitPrice > 0 { lastExecPriceBySym[sym] = unitPrice }
                    let daily = dailySortedBySym[sym] ?? []
                    let refPrice = isLast
                        ? (mapeosPorSimbolo[sym]?.precio ?? priceAtOrBefore(daily, key: d) ?? unitPrice)
                        : (priceAtOrBefore(daily, key: d) ?? unitPrice)
                    let perkMarketVal = refPrice > 0 ? adjShares * refPrice : (tx.amount > 0 ? tx.amount : 0)
                    if incluirPerksComoInvertido {
                        initialEntryCost += max(0, tx.amount > 0 ? tx.amount : perkMarketVal)
                    } else {
                        freePerkValueOnDay += max(0, perkMarketVal)
                    }
                    sharesBySym[sym, default: 0] += adjShares
                case .sell, .transferOut:
                    guard adjShares > eps else { continue }
                    if unitPrice > 0 { lastExecPriceBySym[sym] = unitPrice }
                    let remaining = max(0, (sharesBySym[sym] ?? 0) - adjShares)
                    sharesBySym[sym] = remaining <= eps ? 0 : remaining
                case .interestPayment:
                    break
                }
            }

            let postValue = valuation(on: d, isLast: isLast)

            if prevEndValue > eps {
                let factor = (preValue + dividendsOnDay + freePerkValueOnDay) / prevEndValue
                if factor.isFinite && factor > 0 {
                    wealthIndex *= factor
                }
                curve.append((d, wealthIndex))
            } else if initialEntryCost > eps && postValue > eps {
                let factor = (postValue + dividendsOnDay) / initialEntryCost
                if factor.isFinite && factor > 0 {
                    wealthIndex *= factor
                }
                curve.append((d, wealthIndex))
            }

            prevEndValue = postValue > eps ? postValue : 0
        }

        return compute(fromWealthCurve: curve)
    }
}

// MARK: - 3. Comparación Semántica de Versiones y Comprobador de GitHub Releases

public struct SemanticVersion: Comparable, Hashable, Sendable {
    public let major: Int
    public let minor: Int
    public let patch: Int

    public init(major: Int, minor: Int, patch: Int) {
        self.major = max(0, major)
        self.minor = max(0, minor)
        self.patch = max(0, patch)
    }

    /// Parsea etiquetas tipo `"v1.3.0"`, `"1.4.2"`, `"v2.0"`, `"1.3.0-beta.1"`.
    public static func parse(_ raw: String) -> SemanticVersion? {
        var cleaned = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if cleaned.hasPrefix("v") || cleaned.hasPrefix("V") {
            cleaned.removeFirst()
        }
        // Descartar sufijos de pre-release o metadatos (+build / -rc1)
        if let dash = cleaned.firstIndex(of: "-") {
            cleaned = String(cleaned[..<dash])
        }
        if let plus = cleaned.firstIndex(of: "+") {
            cleaned = String(cleaned[..<plus])
        }
        let parts = cleaned.split(separator: ".")
        guard !parts.isEmpty, let maj = Int(parts[0]) else { return nil }
        let min = parts.count > 1 ? (Int(parts[1]) ?? 0) : 0
        let pat = parts.count > 2 ? (Int(parts[2]) ?? 0) : 0
        return SemanticVersion(major: maj, minor: min, patch: pat)
    }

    public static func < (lhs: SemanticVersion, rhs: SemanticVersion) -> Bool {
        if lhs.major != rhs.major { return lhs.major < rhs.major }
        if lhs.minor != rhs.minor { return lhs.minor < rhs.minor }
        return lhs.patch < rhs.patch
    }
}

public enum AppVersionComparator {
    /// Devuelve `true` solo si `candidate` es estrictamente mayor que `current` según SemVer.
    public static func isNewer(_ candidate: String, than current: String) -> Bool {
        guard let c = SemanticVersion.parse(candidate),
              let cur = SemanticVersion.parse(current) else {
            return false
        }
        return c > cur
    }
}

public struct GitHubReleaseAsset: Sendable, Equatable {
    public let name: String
    public let browserDownloadURL: URL
    public let size: Int64

    public init(name: String, browserDownloadURL: URL, size: Int64) {
        self.name = name
        self.browserDownloadURL = browserDownloadURL
        self.size = max(0, size)
    }
}

public struct GitHubReleaseInfo: Sendable, Equatable {
    public let tagName: String
    public let name: String
    public let body: String
    public let htmlURL: URL
    public let publishedAt: String?
    public let zipAsset: GitHubReleaseAsset?

    public init(
        tagName: String,
        name: String,
        body: String,
        htmlURL: URL,
        publishedAt: String?,
        zipAsset: GitHubReleaseAsset? = nil
    ) {
        self.tagName = tagName
        self.name = name
        self.body = body
        self.htmlURL = htmlURL
        self.publishedAt = publishedAt
        self.zipAsset = zipAsset
    }
}

public enum UpdateCheckOutcome: Sendable, Equatable {
    case upToDate(currentVersion: String, latestTag: String)
    case updateAvailable(currentVersion: String, release: GitHubReleaseInfo)
    case failed(String)
}

/// Evaluación pura y testeable de si el bundle en ejecución puede sustituirse in-place de forma segura.
public enum UpdaterInstallTargetDecision: Sendable, Equatable {
    case replaceInPlace(appBundleURL: URL)
    case manualInstallRequired(reason: String)
}

public enum UpdaterPathPolicy {
    public static func evaluateInstallTarget(
        bundleURL: URL,
        isBundleWritable: Bool,
        isParentWritable: Bool
    ) -> UpdaterInstallTargetDecision {
        let path = bundleURL.path
        guard bundleURL.pathExtension.lowercased() == "app" else {
            return .manualInstallRequired(reason: "not_app_bundle")
        }
        if path.contains("/AppTranslocation/") {
            return .manualInstallRequired(reason: "app_translocation")
        }
        if path.hasPrefix("/Volumes/") {
            return .manualInstallRequired(reason: "mounted_volume")
        }
        guard isBundleWritable && isParentWritable else {
            return .manualInstallRequired(reason: "not_writable")
        }
        return .replaceInPlace(appBundleURL: bundleURL)
    }
}

public enum GitHubUpdateChecker {
    private struct GitHubAssetDTO: Decodable {
        let name: String
        let browser_download_url: String
        let size: Int64?
    }

    private struct GitHubReleaseDTO: Decodable {
        let tag_name: String
        let name: String?
        let body: String?
        let html_url: String?
        let published_at: String?
        let assets: [GitHubAssetDTO]?
    }

    /// Selecciona el asset `.zip` de macOS del release (priorizando `TR-Portfolio-v*-macOS.zip`).
    public static func selectMacOSZipAsset(from assets: [GitHubReleaseAsset]) -> GitHubReleaseAsset? {
        let zips = assets.filter { $0.name.lowercased().hasSuffix(".zip") }
        if let exact = zips.first(where: {
            let low = $0.name.lowercased()
            return low.contains("tr-portfolio") && low.contains("macos")
        }) {
            return exact
        }
        if let named = zips.first(where: { $0.name.lowercased().contains("tr-portfolio") }) {
            return named
        }
        return zips.first
    }

    /// Valida que una página de release pertenezca estrictamente a `https://github.com/{owner}/{repo}/releases/tag/...`.
    public static func isTrustedReleaseHTMLURL(
        _ url: URL,
        owner: String = "sfrutosr",
        repo: String = "tr-portfolio"
    ) -> Bool {
        guard url.scheme?.lowercased() == "https",
              url.host?.lowercased() == "github.com" else {
            return false
        }
        let expectedPrefix = "/\(owner.lowercased())/\(repo.lowercased())/releases/tag/"
        return url.path.lowercased().hasPrefix(expectedPrefix)
            && url.path.count > expectedPrefix.count
    }

    /// Valida que una URL de descarga de asset pertenezca estrictamente a `https://github.com/{owner}/{repo}/releases/download/...`.
    public static func isTrustedDownloadURL(
        _ url: URL,
        owner: String = "sfrutosr",
        repo: String = "tr-portfolio"
    ) -> Bool {
        guard url.scheme?.lowercased() == "https",
              url.host?.lowercased() == "github.com" else {
            return false
        }
        let expectedPrefix = "/\(owner.lowercased())/\(repo.lowercased())/releases/download/"
        return url.path.lowercased().hasPrefix(expectedPrefix)
            && url.path.count > expectedPrefix.count
    }

    /// Sanitiza el nombre de archivo de un asset de release para prevenir *path traversal* (`../` o `/`).
    public static func sanitizeAssetFileName(_ rawName: String) -> String? {
        let trimmed = rawName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !trimmed.contains("\0") else { return nil }
        guard let lastPart = trimmed.split(whereSeparator: { $0 == "/" || $0 == "\\" }).last else {
            return nil
        }
        let base = String(lastPart).trimmingCharacters(in: .whitespacesAndNewlines)
        guard !base.isEmpty, base != ".", base != ".." else { return nil }
        return base
    }

    /// Parsea la respuesta JSON de `/repos/{owner}/{repo}/releases/latest`, garantizando que `htmlURL`
    /// apunte siempre a la página exacta del release (`https://github.com/{owner}/{repo}/releases/tag/...`)
    /// y filtrando únicamente assets con URL oficial verificada.
    public static func parseRelease(
        from data: Data,
        owner: String = "sfrutosr",
        repo: String = "tr-portfolio"
    ) throws -> GitHubReleaseInfo {
        let dto = try JSONDecoder().decode(GitHubReleaseDTO.self, from: data)
        let tag = dto.tag_name.trimmingCharacters(in: .whitespacesAndNewlines)
        let fallbackURLString = "https://github.com/\(owner)/\(repo)/releases/tag/\(tag)"

        let releaseURL: URL
        if let rawHTML = dto.html_url?.trimmingCharacters(in: .whitespacesAndNewlines),
           let parsed = URL(string: rawHTML),
           isTrustedReleaseHTMLURL(parsed, owner: owner, repo: repo) {
            releaseURL = parsed
        } else if let fallback = URL(string: fallbackURLString),
                  isTrustedReleaseHTMLURL(fallback, owner: owner, repo: repo) {
            releaseURL = fallback
        } else {
            throw URLError(.badURL)
        }

        let decodedAssets: [GitHubReleaseAsset] = (dto.assets ?? []).compactMap { item in
            guard let safeName = sanitizeAssetFileName(item.name),
                  let dlURL = URL(string: item.browser_download_url),
                  isTrustedDownloadURL(dlURL, owner: owner, repo: repo) else {
                return nil
            }
            return GitHubReleaseAsset(name: safeName, browserDownloadURL: dlURL, size: item.size ?? 0)
        }

        return GitHubReleaseInfo(
            tagName: tag,
            name: (dto.name?.isEmpty == false) ? dto.name! : tag,
            body: dto.body ?? "",
            htmlURL: releaseURL,
            publishedAt: dto.published_at,
            zipAsset: selectMacOSZipAsset(from: decodedAssets)
        )
    }

    public static func checkLatestRelease(
        currentVersion: String,
        owner: String = "sfrutosr",
        repo: String = "tr-portfolio",
        session: URLSession = .shared,
        lang: ResolvedLanguage? = nil
    ) async -> UpdateCheckOutcome {
        let resolvedLang = lang ?? L10n.currentLanguage()
        guard let url = URL(string: "https://api.github.com/repos/\(owner)/\(repo)/releases/latest") else {
            return .failed(L10n.tr(.errGitHubInvalidURL, lang: resolvedLang))
        }

        var req = URLRequest(url: url)
        req.httpMethod = "GET"
        req.timeoutInterval = 12
        req.cachePolicy = .reloadIgnoringLocalCacheData
        req.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        req.setValue("TRPortfolio-macOS/\(currentVersion)", forHTTPHeaderField: "User-Agent")

        do {
            let (data, response) = try await session.data(for: req)
            guard let http = response as? HTTPURLResponse else {
                return .failed(L10n.tr(.errGitHubInvalidResponse, lang: resolvedLang))
            }
            guard (200...299).contains(http.statusCode) else {
                return .failed(L10n.format(.errGitHubHTTPFmt, arguments: [http.statusCode], lang: resolvedLang))
            }
            let info = try parseRelease(from: data, owner: owner, repo: repo)
            if AppVersionComparator.isNewer(info.tagName, than: currentVersion) {
                return .updateAvailable(currentVersion: currentVersion, release: info)
            } else {
                return .upToDate(currentVersion: currentVersion, latestTag: info.tagName)
            }
        } catch {
            return .failed(L10n.format(.errGitHubCheckFailedFmt, arguments: [error.localizedDescription], lang: resolvedLang))
        }
    }
}
