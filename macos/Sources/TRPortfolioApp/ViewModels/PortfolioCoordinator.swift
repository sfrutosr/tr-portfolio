import Foundation
import Observation
import SwiftUI
import TRPortfolioCore

enum SidebarSection: String, CaseIterable, Identifiable {
    case resumen = "Resumen"
    case posiciones = "Posiciones"
    case fiscalidad = "Fiscalidad"
    case rebalanceo = "Rebalanceo"
    case simulador = "Simulador"
    case dividendos = "Dividendos"

    var id: String { rawValue }

    func title(lang: ResolvedLanguage) -> String {
        switch self {
        case .resumen: return L10n.tr(.sidebarResumen, lang: lang)
        case .posiciones: return L10n.tr(.sidebarPosiciones, lang: lang)
        case .fiscalidad: return L10n.tr(.sidebarFiscalidad, lang: lang)
        case .rebalanceo: return L10n.tr(.sidebarRebalanceo, lang: lang)
        case .simulador: return L10n.tr(.sidebarSimulador, lang: lang)
        case .dividendos: return L10n.tr(.sidebarDividendos, lang: lang)
        }
    }

    var systemImage: String {
        switch self {
        case .resumen: return "chart.line.uptrend.xyaxis"
        case .posiciones: return "square.stack.3d.up"
        case .fiscalidad: return "doc.text"
        case .rebalanceo: return "slider.horizontal.3"
        case .simulador: return "sparkles"
        case .dividendos: return "banknote"
        }
    }

    var activeSystemImage: String {
        switch self {
        case .resumen: return "chart.line.uptrend.xyaxis"
        case .posiciones: return "square.stack.3d.up.fill"
        case .fiscalidad: return "doc.text.fill"
        case .rebalanceo: return "slider.horizontal.3"
        case .simulador: return "sparkles"
        case .dividendos: return "banknote.fill"
        }
    }

    var shortcutKey: KeyEquivalent {
        switch self {
        case .resumen: return "1"
        case .posiciones: return "2"
        case .fiscalidad: return "3"
        case .rebalanceo: return "4"
        case .simulador: return "5"
        case .dividendos: return "6"
        }
    }
}

/// Coordinador principal de estado (`@Observable`) con persistencia local atómica en JSON
/// (`Application Support/TRPortfolio/portfolio-store.json`), importación CSV, resolución automática
/// de tickers en segundo plano, benchmarks, modo privacidad y actualización automática discreta.
@Observable
@MainActor
final class PortfolioCoordinator {
    private struct ResumenCacheKey: Hashable {
        let dataRevision: Int
        let profileID: UUID
        let incluirPerks: Bool
    }

    private struct SeriesCacheKey: Hashable {
        let dataRevision: Int
        let profileID: UUID
        let range: HeroChartRange
        let incluirPerks: Bool
        let lang: ResolvedLanguage
    }

    private struct ExposureCacheKey: Hashable {
        let dataRevision: Int
        let posicionesCount: Int
        let totalInvestedCents: Int64
        let totalValueCents: Int64
        let lang: ResolvedLanguage
    }

    private struct BenchmarkCacheKey: Hashable {
        let dataRevision: Int
        let option: BenchmarkOption
        let range: HeroChartRange
        let pointsCount: Int
        let firstKey: String
        let lastKey: String
        let endValueCents: Int64
    }

    @ObservationIgnored private var dataRevision: Int = 0
    @ObservationIgnored private var cachedResumenes: [ResumenCacheKey: ResumenCartera] = [:]
    @ObservationIgnored private var cachedSeries: [SeriesCacheKey: PortfolioEvolutionSeries] = [:]
    @ObservationIgnored private var cachedExposures: [ExposureCacheKey: PortfolioExposure] = [:]
    @ObservationIgnored private var cachedBenchmarks: [BenchmarkCacheKey: BenchmarkOverlaySeries] = [:]
    @ObservationIgnored private var cachedDailyChangeBySymbol: [String: Double?] = [:]
    @ObservationIgnored private var cachedMapeosBySymbol: [String: ActivoMapeo] = [:]
    @ObservationIgnored private var cachedMapeosRevision: Int = -1

    private func invalidateComputedCaches() {
        dataRevision &+= 1
        cachedResumenes.removeAll(keepingCapacity: true)
        cachedSeries.removeAll(keepingCapacity: true)
        cachedExposures.removeAll(keepingCapacity: true)
        cachedBenchmarks.removeAll(keepingCapacity: true)
        cachedDailyChangeBySymbol.removeAll(keepingCapacity: true)
        cachedMapeosBySymbol.removeAll(keepingCapacity: true)
        cachedMapeosRevision = -1
    }

    var database: PortfolioDatabase {
        didSet {
            invalidateComputedCaches()
        }
    }
    var selectedProfileID: UUID?
    var selectedSection: SidebarSection? = .resumen
    var incluirPerksComoInvertido: Bool = false
    var heroRange: HeroChartRange {
        didSet {
            UserDefaults.standard.set(heroRange.rawValue, forKey: Self.selectedChartRangeKey)
        }
    }
    var heroChartMode: HeroChartMode {
        didSet {
            UserDefaults.standard.set(heroChartMode.rawValue, forKey: Self.selectedChartModeKey)
        }
    }
    var selectedBenchmark: BenchmarkOption {
        didSet {
            UserDefaults.standard.set(selectedBenchmark.rawValue, forKey: Self.selectedChartBenchmarkKey)
        }
    }
    var privacyMode: Bool = false
    var isWorking: Bool = false
    var isAutoRefreshing: Bool = false
    var isLoadingBenchmark: Bool = false
    var statusMessage: String?
    var errorMessage: String?
    var ultimaActualizacionPrecios: Date?

    // Preferencias persistidas en UserDefaults
    private static let showMenuBarExtraKey = "tr_portfolio_show_menubar_extra_v1"
    private static let showMarketTickerKey = "showMarketTicker"
    private static let portfolioGoalAmountKey = "portfolioGoalAmount"
    private static let portfolioGoalNameKey = "portfolioGoalName"
    private static let marketTickerCacheKey = "tr_portfolio_market_ticker_cache_v1"
    static let selectedChartRangeKey = "selectedChartRange"
    static let selectedChartModeKey = "selectedChartMode"
    static let selectedChartBenchmarkKey = "selectedChartBenchmark"

    var showMenuBarExtra: Bool {
        didSet {
            UserDefaults.standard.set(showMenuBarExtra, forKey: Self.showMenuBarExtraKey)
        }
    }

    var showMarketTicker: Bool {
        didSet {
            UserDefaults.standard.set(showMarketTicker, forKey: Self.showMarketTickerKey)
            if showMarketTicker && marketTickerQuotes.isEmpty {
                Task { await refreshMarketTicker(force: true) }
            }
        }
    }

    var portfolioGoalAmount: Double {
        didSet {
            guard !isDemoMode else { return }
            let safe = (portfolioGoalAmount.isFinite && portfolioGoalAmount > 0) ? portfolioGoalAmount : 0
            UserDefaults.standard.set(safe, forKey: Self.portfolioGoalAmountKey)
        }
    }

    var portfolioGoalName: String {
        didSet {
            guard !isDemoMode else { return }
            UserDefaults.standard.set(portfolioGoalName, forKey: Self.portfolioGoalNameKey)
        }
    }

    var marketTickerQuotes: [MarketTickerQuote] = []
    var isLoadingMarketTicker: Bool = false

    // Modo Demo aislado en memoria (v1.6.0 — nunca sobrescribe portfolio-store.json)
    var isDemoMode: Bool = false
    var showDemoConfirmationAlert: Bool = false
    var showExitDemoDialog: Bool = false
    private var realDatabaseBackup: PortfolioDatabase?
    private var realProfileIDBackup: UUID?
    private var realGoalAmountBackup: Double?
    private var realGoalNameBackup: String?

    // Paleta de comandos ⌘K y apertura rápida de detalle de activo (v1.6.0)
    var showCommandPalette: Bool = false
    var quickOpenDetailPosition: PosicionAgregada?

    // Triggers compartidos entre la barra de menús Archivo/Ver y MainWindowView
    var showImportCSVSheet: Bool = false
    var showExportBackupSheet: Bool = false
    var showRestoreBackupSheet: Bool = false
    var focusPositionsSearchTrigger: Int = 0
    var preferredPositionsDisplayMode: String?

    // Previsualización previa a confirmar importación CSV (v1.3.0)
    var pendingCSVPreview: CSVImportPreview?

    // Comprobador y auto-actualizador nativo desde GitHub Releases (v1.3.0 / v1.6.1)
    var isCheckingUpdates: Bool = false
    var updateCheckOutcome: UpdateCheckOutcome?
    var showUpdateResultSheet: Bool = false
    let updaterService = UpdaterService()

    var currentAppVersion: String {
        (Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String) ?? "1.6.5"
    }

    private var repository: LocalPortfolioRepository
    private let yahooService = YahooFinanceService()
    private var didRunAutoRefreshCheck = false

    var isUsingCustomFolder: Bool {
        repository.isUsingCustomFolder
    }

    var activeStorageURL: URL? {
        repository.fileURL
    }

    var activeStorageDirectoryPath: String {
        repository.activeDirectoryURL?.path ?? LocalPortfolioRepository.defaultStoreURL().deletingLastPathComponent().path
    }

    init(repository: LocalPortfolioRepository? = nil) {
        let resolvedRepo = repository ?? LocalPortfolioRepository.resolvedFromPreferences()
        self.repository = resolvedRepo
        let storedRangeRaw = UserDefaults.standard.string(forKey: Self.selectedChartRangeKey) ?? HeroChartRange.oneMonth.rawValue
        self.heroRange = HeroChartRange(rawValue: storedRangeRaw) ?? .oneMonth
        let storedModeRaw = UserDefaults.standard.string(forKey: Self.selectedChartModeKey) ?? HeroChartMode.rendimiento.rawValue
        self.heroChartMode = HeroChartMode(rawValue: storedModeRaw) ?? .rendimiento
        let storedBenchRaw = UserDefaults.standard.string(forKey: Self.selectedChartBenchmarkKey) ?? BenchmarkOption.none.rawValue
        self.selectedBenchmark = BenchmarkOption(rawValue: storedBenchRaw) ?? .none
        if UserDefaults.standard.object(forKey: Self.showMenuBarExtraKey) == nil {
            self.showMenuBarExtra = true
        } else {
            self.showMenuBarExtra = UserDefaults.standard.bool(forKey: Self.showMenuBarExtraKey)
        }
        if UserDefaults.standard.object(forKey: Self.showMarketTickerKey) == nil {
            self.showMarketTicker = true
        } else {
            self.showMarketTicker = UserDefaults.standard.bool(forKey: Self.showMarketTickerKey)
        }
        let storedGoal = UserDefaults.standard.double(forKey: Self.portfolioGoalAmountKey)
        self.portfolioGoalAmount = (storedGoal.isFinite && storedGoal > 0) ? storedGoal : 0
        self.portfolioGoalName = UserDefaults.standard.string(forKey: Self.portfolioGoalNameKey) ?? ""
        if let cachedData = UserDefaults.standard.data(forKey: Self.marketTickerCacheKey),
           let decodedQuotes = try? JSONDecoder().decode([MarketTickerQuote].self, from: cachedData) {
            self.marketTickerQuotes = decodedQuotes
        }
        let loaded = resolvedRepo.load()
        self.database = loaded
        self.selectedProfileID = loaded.perfiles.first?.id
        self.ultimaActualizacionPrecios = loaded.mapeos.compactMap(\.ultimaActualizacion).max()
    }

    // MARK: - Ubicación de almacenamiento (Local / iCloud Drive)

    private var activeLang: ResolvedLanguage {
        L10n.currentLanguage()
    }

    /// Cambia la carpeta de persistencia (ej. una carpeta en iCloud Drive) guardando un bookmark persistente.
    /// Si ya existe un `portfolio-store.json` en esa carpeta, lo carga automáticamente; si no existe, guarda los datos actuales allí.
    func cambiarCarpetaAlmacenamiento(a folderURL: URL) {
        do {
            let newRepo = try LocalPortfolioRepository.saveCustomFolder(folderURL)
            self.repository = newRepo

            if newRepo.fileExistsOnDisk() {
                let loaded = newRepo.load()
                self.database = loaded
                self.selectedProfileID = loaded.perfiles.first?.id
                self.ultimaActualizacionPrecios = loaded.mapeos.compactMap(\.ultimaActualizacion).max()
                errorMessage = nil
                statusMessage = L10n.format(.statusStorageSyncedExistingFmt, arguments: [folderURL.lastPathComponent, loaded.perfiles.count], lang: activeLang)
            } else {
                try newRepo.save(database)
                errorMessage = nil
                statusMessage = L10n.format(.statusStorageSyncedNewFmt, arguments: [folderURL.lastPathComponent], lang: activeLang)
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    /// Vuelve al almacenamiento local por defecto en `~/Library/Application Support/TRPortfolio/` conservando los datos actuales.
    func volverAlmacenamientoLocal() {
        let localRepo = LocalPortfolioRepository.clearCustomFolder()
        self.repository = localRepo
        do {
            try localRepo.save(database)
            errorMessage = nil
            statusMessage = L10n.tr(.statusStorageRestoredLocal, lang: activeLang)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    /// Variación diaria (`1D`) de un activo concreto (cacheada O(1) por símbolo y revisión de datos).
    func variacionDiariaPct(para simbolo: String) -> Double? {
        let key = simbolo.uppercased()
        if let cached = cachedDailyChangeBySymbol[key] {
            return cached
        }
        let m = mapeo(para: key)
        let computed = AssetDetailEngine.computePriceSeries(mapeo: m, range: .oneDay).deltaPct
        cachedDailyChangeBySymbol[key] = computed
        return computed
    }

    var perfiles: [Perfil] {
        database.perfiles.sorted { $0.fechaCreacion < $1.fechaCreacion }
    }

    var mapeos: [ActivoMapeo] {
        database.mapeos
    }

    var activeProfile: Perfil? {
        if let id = selectedProfileID, let found = database.perfiles.first(where: { $0.id == id }) {
            return found
        }
        return perfiles.first
    }

    private func persist() {
        guard !isDemoMode else { return }
        do {
            try repository.save(database)
        } catch {
            errorMessage = L10n.format(.errDiskSaveFailedFmt, arguments: [error.localizedDescription], lang: activeLang)
        }
    }

    // MARK: - Modo Demo aislado en memoria (v1.6.0)

    /// Solicita activar el modo Demo. Si el usuario ya tiene datos reales, muestra confirmación previa;
    /// si la cartera está vacía, entra directamente sin sobrescribir nada en disco.
    func solicitarModoDemo() {
        guard !isDemoMode else { return }
        let hasRealData = !database.perfiles.isEmpty && !database.transacciones.isEmpty
        if hasRealData {
            showDemoConfirmationAlert = true
        } else {
            activarModoDemo()
        }
    }

    /// Activa el modo Demo con +60 operaciones (2024–2026) completamente aislado en memoria.
    func activarModoDemo() {
        guard !isDemoMode else { return }
        realDatabaseBackup = database
        realProfileIDBackup = selectedProfileID
        realGoalAmountBackup = portfolioGoalAmount
        realGoalNameBackup = portfolioGoalName

        let bundle = DemoPortfolioGenerator.generate(lang: activeLang)
        isDemoMode = true
        database = bundle.database
        selectedProfileID = bundle.perfil.id
        portfolioGoalAmount = bundle.goalAmountEur
        portfolioGoalName = bundle.goalName
        ultimaActualizacionPrecios = Date()
        errorMessage = nil
        statusMessage = L10n.format(.demoStatusLoadedFmt, arguments: [bundle.database.transacciones.count], lang: activeLang)
    }

    /// Indica si el perfil activo es el perfil Demo (ya sea en memoria o conservado en el selector).
    var isActiveProfileDemo: Bool {
        guard let active = activeProfile else { return false }
        return ProfileManager.isDemoProfile(active)
    }

    /// Indica si actualmente se muestra un contexto Demo del que se puede salir (en memoria o con otro perfil real disponible).
    var isShowingDemoBanner: Bool {
        if isDemoMode { return true }
        return isActiveProfileDemo && database.perfiles.contains { !ProfileManager.isDemoProfile($0) }
    }

    /// Permite eliminar perfiles únicamente si no estamos en modo Demo aislado y queda más de un perfil.
    var canDeleteProfiles: Bool {
        !isDemoMode && database.perfiles.count > 1
    }

    func numeroTransacciones(perfilID: UUID) -> Int {
        ProfileManager.transactionCount(for: perfilID, in: database)
    }

    /// Solicita salir del modo Demo: si hay perfil(es) real(es), muestra diálogo ofreciendo
    /// eliminar automáticamente el perfil Demo o conservarlo en el selector.
    func solicitarSalirModoDemo() {
        if isDemoMode {
            let hasRealProfile = (realDatabaseBackup?.perfiles.contains { !ProfileManager.isDemoProfile($0) } ?? false)
            if hasRealProfile {
                showExitDemoDialog = true
            } else {
                salirModoDemo(eliminarPerfilDemo: true)
            }
            return
        }

        if let active = activeProfile,
           ProfileManager.isDemoProfile(active),
           database.perfiles.contains(where: { !ProfileManager.isDemoProfile($0) }) {
            showExitDemoDialog = true
        }
    }

    /// Sale del modo Demo y restaura intacta la cartera real del usuario.
    /// Si `eliminarPerfilDemo == true`, elimina cualquier perfil Demo persistido para mantener limpio el selector.
    /// Si `eliminarPerfilDemo == false`, conserva `Demo Portfolio` en el selector volviendo al perfil real.
    func salirModoDemo(eliminarPerfilDemo: Bool = true) {
        showExitDemoDialog = false

        if isDemoMode {
            let demoSnapshot = database
            var restoredDB = realDatabaseBackup ?? repository.load()
            let restoredProfileID = realProfileIDBackup ?? restoredDB.perfiles.first(where: { !ProfileManager.isDemoProfile($0) })?.id ?? restoredDB.perfiles.first?.id
            let restoredGoalAmt = realGoalAmountBackup ?? UserDefaults.standard.double(forKey: Self.portfolioGoalAmountKey)
            let restoredGoalName = realGoalNameBackup ?? (UserDefaults.standard.string(forKey: Self.portfolioGoalNameKey) ?? "")

            var shouldPersist = false

            if eliminarPerfilDemo {
                // Limpiar cualquier perfil Demo que hubiera quedado persistido previamente
                let demoIDs = restoredDB.perfiles.filter(ProfileManager.isDemoProfile).map(\.id)
                for demoID in demoIDs {
                    let result = ProfileManager.deleteProfile(id: demoID, in: &restoredDB, allowDeletingLast: true)
                    if case .deleted = result {
                        shouldPersist = true
                    }
                }
            } else if let demoPerfil = demoSnapshot.perfiles.first {
                // Conservar el perfil Demo en el selector sin sobrescribir perfiles ni cotizaciones reales
                let existingDemoIDs = restoredDB.perfiles.filter(ProfileManager.isDemoProfile).map(\.id)
                for demoID in existingDemoIDs {
                    ProfileManager.deleteProfile(id: demoID, in: &restoredDB, allowDeletingLast: true)
                }

                restoredDB.perfiles.append(demoPerfil)
                let existingHashes = Set(restoredDB.transacciones.map(\.hashUnico))
                for tx in demoSnapshot.transacciones where tx.perfilID == demoPerfil.id && !existingHashes.contains(tx.hashUnico) {
                    restoredDB.transacciones.append(tx)
                }
                restoredDB.objetivosRebalanceo.append(contentsOf: demoSnapshot.objetivosRebalanceo.filter { $0.perfilID == demoPerfil.id })
                restoredDB.ajustesCoste.append(contentsOf: demoSnapshot.ajustesCoste.filter { $0.perfilID == demoPerfil.id })
                restoredDB.notasActivos.append(contentsOf: demoSnapshot.notasActivos.filter { $0.perfilID == demoPerfil.id })

                let existingMapSymbols = Set(restoredDB.mapeos.map { $0.simbolo.uppercased() })
                for m in demoSnapshot.mapeos where !existingMapSymbols.contains(m.simbolo.uppercased()) {
                    restoredDB.mapeos.append(m)
                }
                shouldPersist = true
            }

            database = restoredDB
            isDemoMode = false
            if let preferred = restoredProfileID, restoredDB.perfiles.contains(where: { $0.id == preferred }) {
                selectedProfileID = preferred
            } else {
                selectedProfileID = restoredDB.perfiles.first(where: { !ProfileManager.isDemoProfile($0) })?.id ?? restoredDB.perfiles.first?.id
            }
            portfolioGoalAmount = restoredGoalAmt
            portfolioGoalName = restoredGoalName
            realDatabaseBackup = nil
            realProfileIDBackup = nil
            realGoalAmountBackup = nil
            realGoalNameBackup = nil
            ultimaActualizacionPrecios = restoredDB.mapeos.compactMap(\.ultimaActualizacion).max()
            if shouldPersist {
                persist()
            }
            errorMessage = nil
            statusMessage = L10n.tr(eliminarPerfilDemo ? .demoStatusExitedDeleted : .demoStatusExitedKept, lang: activeLang)
            return
        }

        // Caso B: el usuario tenía `Demo Portfolio` conservado en el selector y pulsa "Salir del modo Demo"
        guard let active = activeProfile, ProfileManager.isDemoProfile(active) else { return }
        guard let realTarget = perfiles.first(where: { !ProfileManager.isDemoProfile($0) }) else { return }

        if eliminarPerfilDemo {
            let result = ProfileManager.deleteProfile(id: active.id, in: &database, allowDeletingLast: false)
            selectedProfileID = realTarget.id
            ultimaActualizacionPrecios = database.mapeos.compactMap(\.ultimaActualizacion).max()
            if case .deleted = result {
                persist()
                errorMessage = nil
                statusMessage = L10n.tr(.demoStatusExitedDeleted, lang: activeLang)
            }
        } else {
            selectedProfileID = realTarget.id
            errorMessage = nil
            statusMessage = L10n.tr(.demoStatusExitedKept, lang: activeLang)
        }
    }

    /// Elimina un perfil concreto junto con todas sus transacciones, notas, ajustes de coste,
    /// objetivos de rebalanceo y caché huérfana. Impide borrar el último perfil existente.
    @discardableResult
    func eliminarPerfil(id: UUID) -> ProfileDeletionResult {
        guard !isDemoMode else { return .cannotDeleteLastProfile }
        let result = ProfileManager.deleteProfile(id: id, in: &database, allowDeletingLast: false)
        switch result {
        case .deleted(let profileName, let removedTxs, _, _):
            if selectedProfileID == id || !database.perfiles.contains(where: { $0.id == selectedProfileID }) {
                selectedProfileID = perfiles.first?.id
            }
            ultimaActualizacionPrecios = database.mapeos.compactMap(\.ultimaActualizacion).max()
            persist()
            errorMessage = nil
            statusMessage = L10n.format(.profileStatusDeletedFmt, arguments: [profileName, removedTxs], lang: activeLang)
        case .cannotDeleteLastProfile:
            errorMessage = L10n.tr(.profileCannotDeleteLastHint, lang: activeLang)
        case .notFound:
            break
        }
        return result
    }

    // MARK: - Notas / Diario de inversión por activo (v1.6.0)

    func notaActivo(perfil: Perfil, simbolo: String) -> String {
        let sym = simbolo.uppercased()
        return database.notasActivos.first { $0.perfilID == perfil.id && $0.simbolo == sym }?.texto ?? ""
    }

    func tieneNotaActivo(perfil: Perfil, simbolo: String) -> Bool {
        !notaActivo(perfil: perfil, simbolo: simbolo)
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .isEmpty
    }

    func guardarNotaActivo(perfil: Perfil, simbolo: String, texto: String) {
        let sym = simbolo.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard !sym.isEmpty else { return }
        let trimmed = texto.trimmingCharacters(in: .whitespacesAndNewlines)
        database.notasActivos.removeAll { $0.perfilID == perfil.id && $0.simbolo == sym }
        if !trimmed.isEmpty {
            database.notasActivos.append(
                NotaActivo(perfilID: perfil.id, simbolo: sym, texto: texto, fechaActualizacion: Date())
            )
        }
        persist()
    }

    func crearPerfil(nombre: String, colorHex: String = "#00B464") -> Perfil? {
        let clean = nombre.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else { return nil }
        let perfil = Perfil(nombre: clean, colorHex: colorHex)
        database.perfiles.append(perfil)
        selectedProfileID = perfil.id
        persist()
        return perfil
    }

    /// Analiza uno o varios archivos CSV frente al perfil activo **sin modificar la base de datos**
    /// y prepara el resumen para que el usuario confirme antes de guardar.
    func prepararPrevisualizacionCSVs(urls: [URL], perfil: Perfil) {
        guard !urls.isEmpty else { return }
        errorMessage = nil

        var files: [(fileName: String, csvText: String)] = []
        var readIssues: [CSVRowIssue] = []

        for url in urls {
            let needsStop = url.startAccessingSecurityScopedResource()
            defer {
                if needsStop { url.stopAccessingSecurityScopedResource() }
            }
            do {
                let text = try String(contentsOf: url, encoding: .utf8)
                files.append((url.lastPathComponent, text))
            } catch {
                readIssues.append(CSVRowIssue(
                    fileName: url.lastPathComponent,
                    lineNumber: 1,
                    reason: L10n.format(.errCSVReadFailedFmt, arguments: [error.localizedDescription], lang: activeLang),
                    rawSummary: url.lastPathComponent
                ))
            }
        }

        let basePreview = CSVImporter.previewImport(files: files, perfilID: perfil.id, database: database)
        if readIssues.isEmpty {
            pendingCSVPreview = basePreview
        } else {
            pendingCSVPreview = CSVImportPreview(
                fileNames: urls.map(\.lastPathComponent),
                nuevasTransacciones: basePreview.nuevasTransacciones,
                duplicadasOmitidas: basePreview.duplicadasOmitidas,
                filasNoInversionOmitidas: basePreview.filasNoInversionOmitidas,
                incidencias: readIssues + basePreview.incidencias,
                simbolosSinMapeo: basePreview.simbolosSinMapeo,
                nombresPorSimbolo: basePreview.nombresPorSimbolo
            )
        }
    }

    /// Confirma la previsualización activa, guarda las nuevas transacciones y resuelve los tickers nuevos.
    func confirmarImportacionCSV(perfil: Perfil) async {
        guard let preview = pendingCSVPreview else { return }
        pendingCSVPreview = nil
        errorMessage = nil
        isWorking = true
        statusMessage = L10n.format(.statusImportSavingFmt, arguments: [preview.nuevasTransacciones.count], lang: activeLang)

        let summary = CSVImporter.commitPreview(preview, perfilID: perfil.id, database: &database)
        persist()

        if !summary.simbolosSinMapeo.isEmpty {
            await resolverYGuardarActivos(
                simbolos: summary.simbolosSinMapeo,
                nombres: summary.nombresPorSimbolo
            )
        }

        if errorMessage == nil {
            statusMessage = L10n.format(.statusImportDoneFmt, arguments: [summary.insertadas, summary.duplicadas], lang: activeLang)
        }
        isWorking = false
    }

    func cancelarImportacionCSV() {
        pendingCSVPreview = nil
    }

    /// Importa directamente uno o varios archivos CSV al perfil activo (mantenido como respaldo programático).
    func importarCSVs(urls: [URL], perfil: Perfil) async {
        prepararPrevisualizacionCSVs(urls: urls, perfil: perfil)
    }

    /// Resuelve automáticamente los ISINs/símbolos sin caché en `ActivoMapeo` y descarga su precio en EUR.
    func resolverYGuardarActivos(simbolos: [String], nombres: [String: String]) async {
        let total = simbolos.count
        guard total > 0 else { return }

        for (idx, sym) in simbolos.enumerated() {
            statusMessage = L10n.format(.statusResolvingFmt, arguments: [idx + 1, total, sym], lang: activeLang)
            do {
                let resolved = try await yahooService.resolveTicker(for: sym, fallbackName: nombres[sym])
                let snapshot = try? await yahooService.fetchMarketData(for: resolved.tickerYahoo)

                let existing = database.mapeos.first { $0.simbolo == sym }
                let manualSplits = existing?.splits.filter { $0.origen == "manual" } ?? []
                let combinedSplits = manualSplits + (snapshot?.splits ?? [])

                let mapeo = ActivoMapeo(
                    simbolo: sym,
                    tickerYahoo: resolved.tickerYahoo,
                    bolsa: resolved.bolsa,
                    divisa: "EUR",
                    divisaOriginal: snapshot?.divisaOriginal ?? resolved.divisa,
                    tasaCambioAplicada: snapshot?.tasaCambioAplicada,
                    nombre: resolved.nombre,
                    ultimoPrecio: snapshot?.ultimoPrecio ?? existing?.ultimoPrecio,
                    precioManual: existing?.precioManual,
                    fechaCierre: snapshot?.fechaCierre ?? existing?.fechaCierre,
                    fechaIntradia: snapshot?.fechaIntradia ?? existing?.fechaIntradia,
                    ultimaActualizacion: snapshot != nil ? Date() : existing?.ultimaActualizacion,
                    historicoDiario: snapshot?.historicoDiario ?? existing?.historicoDiario ?? [:],
                    historicoIntradia: (snapshot?.historicoIntradia.isEmpty == false)
                        ? (snapshot?.historicoIntradia ?? [:])
                        : (existing?.historicoIntradia ?? [:]),
                    splits: combinedSplits
                )
                upsertMapeo(mapeo)
                persist()
                if snapshot != nil {
                    ultimaActualizacionPrecios = Date()
                }
            } catch {
                continue
            }
        }
    }

    /// Actualización automática discreta al arrancar si la caché tiene > 4 h o es de un día anterior.
    func triggerAutoRefreshIfNeeded() async {
        guard !didRunAutoRefreshCheck else { return }
        didRunAutoRefreshCheck = true

        if showMarketTicker {
            Task { await refreshMarketTicker(force: false) }
        }

        if selectedBenchmark != .none {
            seleccionarBenchmark(selectedBenchmark)
        }

        let userMappings = database.mapeos.filter { !$0.simbolo.hasPrefix("__BENCH_") }
        let lastDate = userMappings.compactMap(\.ultimaActualizacion).max()
        guard AutoRefreshPolicy.shouldAutoRefresh(
            lastUpdated: lastDate,
            hasCachedAssets: !userMappings.isEmpty
        ) else {
            return
        }

        isAutoRefreshing = true
        await actualizarPrecios(perfil: activeProfile, forzarReResolucion: false, silencioso: true)
        isAutoRefreshing = false
    }

    /// Descarga y cachea las cotizaciones globales del Market Ticker (`EUR/USD`, `BTC`, `Oro`, `S&P 500`, `Petróleo`).
    func refreshMarketTicker(force: Bool = false) async {
        guard showMarketTicker, !isLoadingMarketTicker else { return }
        if !force, let newest = marketTickerQuotes.map(\.updatedAt).max(),
           Date().timeIntervalSince(newest) < 900, !marketTickerQuotes.isEmpty {
            return
        }
        isLoadingMarketTicker = true
        defer { isLoadingMarketTicker = false }

        let fetched = await yahooService.fetchMarketTickerQuotes()
        if !fetched.isEmpty {
            marketTickerQuotes = fetched
            if let data = try? JSONEncoder().encode(fetched) {
                UserDefaults.standard.set(data, forKey: Self.marketTickerCacheKey)
            }
        }
    }

    func openPositionsTable() {
        preferredPositionsDisplayMode = "tabla"
        selectedSection = .posiciones
    }

    func openPositionsMap() {
        preferredPositionsDisplayMode = "mapa"
        selectedSection = .posiciones
    }

    /// Selecciona un benchmark y descarga/cachea su histórico en segundo plano si no está actualizado.
    func seleccionarBenchmark(_ option: BenchmarkOption) {
        selectedBenchmark = option
        guard option != .none, let cacheKey = option.cacheSymbol else { return }

        let existing = database.mapeos.first { $0.simbolo == cacheKey }
        let needsFetch = existing == nil
            || (existing?.historicoDiario.isEmpty ?? true)
            || AutoRefreshPolicy.shouldAutoRefresh(lastUpdated: existing?.ultimaActualizacion, hasCachedAssets: true)

        guard needsFetch else { return }

        Task {
            await fetchAndCacheBenchmark(option)
        }
    }

    private func fetchAndCacheBenchmark(_ option: BenchmarkOption) async {
        guard let cacheKey = option.cacheSymbol else { return }
        isLoadingBenchmark = true
        defer { isLoadingBenchmark = false }

        for candidate in option.candidateTickers {
            if let snap = try? await yahooService.fetchMarketData(for: candidate), !snap.historicoDiario.isEmpty {
                let mapeo = ActivoMapeo(
                    simbolo: cacheKey,
                    tickerYahoo: candidate,
                    bolsa: "BENCHMARK",
                    divisa: "EUR",
                    divisaOriginal: snap.divisaOriginal,
                    tasaCambioAplicada: snap.tasaCambioAplicada,
                    nombre: option.titulo,
                    ultimoPrecio: snap.ultimoPrecio,
                    fechaCierre: snap.fechaCierre,
                    fechaIntradia: snap.fechaIntradia,
                    ultimaActualizacion: Date(),
                    historicoDiario: snap.historicoDiario,
                    historicoIntradia: snap.historicoIntradia,
                    splits: snap.splits
                )
                upsertMapeo(mapeo)
                persist()
                return
            }
        }
    }

    func calcularOverlayBenchmark(para series: PortfolioEvolutionSeries) -> BenchmarkOverlaySeries? {
        guard selectedBenchmark != .none, let key = selectedBenchmark.cacheSymbol else { return nil }
        let cacheKey = BenchmarkCacheKey(
            dataRevision: dataRevision,
            option: selectedBenchmark,
            range: series.range,
            pointsCount: series.points.count,
            firstKey: series.points.first?.key ?? "",
            lastKey: series.points.last?.key ?? "",
            endValueCents: Int64(((series.endValue ?? 0) * 100).rounded())
        )
        if let cached = cachedBenchmarks[cacheKey] {
            return cached
        }
        let mapeo = mapeo(para: key)
        guard let computed = BenchmarkEngine.computeOverlay(
            option: selectedBenchmark,
            benchmarkMapeo: mapeo,
            portfolioSeries: series
        ) else {
            return nil
        }
        cachedBenchmarks[cacheKey] = computed
        return computed
    }

    func mapeo(para simbolo: String) -> ActivoMapeo? {
        if cachedMapeosRevision != dataRevision {
            var dict: [String: ActivoMapeo] = [:]
            dict.reserveCapacity(database.mapeos.count)
            for m in database.mapeos {
                dict[m.simbolo.uppercased()] = m
            }
            cachedMapeosBySymbol = dict
            cachedMapeosRevision = dataRevision
        }
        return cachedMapeosBySymbol[simbolo.uppercased()]
    }

    func movimientosDeActivo(perfil: Perfil, simbolo: String) -> [AssetMovementRow] {
        let txs = database.transacciones
            .filter { $0.perfilID == perfil.id }
            .map(TxSnapshot.init(from:))
        let splits = mapeo(para: simbolo)?.splits ?? []
        return AssetDetailEngine.computeMovements(transacciones: txs, simbolo: simbolo, splits: splits)
    }

    func enfocarBusquedaPosiciones() {
        selectedSection = .posiciones
        focusPositionsSearchTrigger += 1
    }

    /// Actualiza cotizaciones (con conversión automática a EUR), históricos diarios/intradía y splits
    /// de todos los activos mapeados. Si `silencioso == true`, no muestra mensajes intrusivos en el pie.
    func actualizarPrecios(
        perfil: Perfil?,
        forzarReResolucion: Bool = false,
        silencioso: Bool = false
    ) async {
        guard !isWorking else { return }
        if !silencioso { errorMessage = nil }
        isWorking = true
        await yahooService.clearFXCache()
        if showMarketTicker {
            Task { await refreshMarketTicker(force: true) }
        }

        // 1. Recolectar cualquier activo del perfil activo que todavía no tenga mapeo
        if let perfil {
            let existingSyms = Set(database.mapeos.map { $0.simbolo.uppercased() })
            var missingNames: [String: String] = [:]
            for tx in database.transacciones where tx.perfilID == perfil.id && !tx.simbolo.isEmpty && tx.tipo != .interestPayment {
                let s = tx.simbolo.uppercased()
                if !existingSyms.contains(s) && missingNames[s] == nil {
                    missingNames[s] = tx.nombre
                }
            }
            if !missingNames.isEmpty {
                await resolverYGuardarActivos(
                    simbolos: missingNames.keys.sorted(),
                    nombres: missingNames
                )
            }
        }

        guard !database.mapeos.isEmpty else {
            if !silencioso { statusMessage = L10n.tr(.statusNoAssetsToRefresh, lang: activeLang) }
            isWorking = false
            return
        }

        var actualizados = 0
        var convertidosFX = 0
        let total = database.mapeos.count

        for idx in database.mapeos.indices {
            let sym = database.mapeos[idx].simbolo
            let isBenchmark = sym.hasPrefix("__BENCH_")
            var ticker = database.mapeos[idx].tickerYahoo

            // Re-resolver si el usuario lo solicitó explícitamente o si el ticker actual no es .DE/.F/EUR (nunca en benchmarks)
            let needsReResolve = !isBenchmark && (
                forzarReResolucion
                    || ticker.isEmpty
                    || (YahooFinanceService.isISIN(sym)
                        && !ticker.uppercased().hasSuffix(".DE")
                        && !ticker.uppercased().hasSuffix(".F")
                        && database.mapeos[idx].divisaOriginal != "EUR")
            )

            if needsReResolve {
                if !silencioso { statusMessage = L10n.format(.statusVerifyingTickerFmt, arguments: [idx + 1, total, sym], lang: activeLang) }
                if let resolved = try? await yahooService.resolveTicker(
                    for: sym,
                    fallbackName: database.mapeos[idx].nombre.isEmpty ? nil : database.mapeos[idx].nombre
                ) {
                    ticker = resolved.tickerYahoo
                    database.mapeos[idx].tickerYahoo = resolved.tickerYahoo
                    database.mapeos[idx].bolsa = resolved.bolsa
                    if !resolved.nombre.isEmpty {
                        database.mapeos[idx].nombre = resolved.nombre
                    }
                }
            }

            guard !ticker.isEmpty else { continue }
            if !silencioso { statusMessage = L10n.format(.statusRefreshingPricesFmt, arguments: [idx + 1, total, ticker], lang: activeLang) }

            do {
                let snap = try await yahooService.fetchMarketData(for: ticker)
                database.mapeos[idx].ultimoPrecio = snap.ultimoPrecio
                database.mapeos[idx].divisa = "EUR"
                database.mapeos[idx].divisaOriginal = snap.divisaOriginal
                database.mapeos[idx].tasaCambioAplicada = snap.tasaCambioAplicada
                database.mapeos[idx].fechaCierre = snap.fechaCierre
                database.mapeos[idx].historicoDiario = snap.historicoDiario
                if !snap.historicoIntradia.isEmpty {
                    database.mapeos[idx].historicoIntradia = snap.historicoIntradia
                    database.mapeos[idx].fechaIntradia = snap.fechaIntradia
                }
                if !snap.splits.isEmpty {
                    let manuales = database.mapeos[idx].splits.filter { $0.origen == "manual" }
                    database.mapeos[idx].splits = manuales + snap.splits
                }
                database.mapeos[idx].ultimaActualizacion = Date()
                if !isBenchmark {
                    actualizados += 1
                    if snap.divisaOriginal != "EUR" {
                        convertidosFX += 1
                    }
                }
            } catch {
                // Conservar siempre el último precio válido previo si Yahoo falla
                continue
            }
        }

        persist()
        ultimaActualizacionPrecios = Date()
        await evaluarAlertasLocales(perfil: perfil ?? activeProfile)
        if !silencioso {
            let userTotal = database.mapeos.filter { !$0.simbolo.hasPrefix("__BENCH_") }.count
            let fxNote = convertidosFX > 0 ? L10n.format(.statusFXSuffixFmt, arguments: [convertidosFX], lang: activeLang) : ""
            statusMessage = L10n.format(.statusPricesUpdatedFmt, arguments: [actualizados, userTotal, fxNote], lang: activeLang)
        }
        isWorking = false
    }

    // MARK: - Exposición por Divisa y Tipo de Activo (v1.3.0)

    func clasificacionesActivosPorSimbolo() -> [String: TipoActivoExposicion] {
        var out: [String: TipoActivoExposicion] = [:]
        for ov in database.clasificacionesActivos {
            out[ov.simbolo.uppercased()] = ov.tipo
        }
        return out
    }

    func tipoExposicion(para pos: PosicionAgregada) -> TipoActivoExposicion {
        ExposureEngine.classifyAssetType(
            simbolo: pos.simbolo,
            nombre: pos.nombre,
            claseActivo: pos.claseActivo,
            override: clasificacionesActivosPorSimbolo()[pos.simbolo.uppercased()]
        )
    }

    func guardarClasificacionActivo(simbolo: String, tipo: TipoActivoExposicion) {
        let sym = simbolo.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard !sym.isEmpty else { return }
        database.clasificacionesActivos.removeAll { $0.simbolo.uppercased() == sym }
        database.clasificacionesActivos.append(ClasificacionActivoOverride(simbolo: sym, tipo: tipo))
        persist()
    }

    func limpiarClasificacionActivo(simbolo: String) {
        let sym = simbolo.uppercased()
        database.clasificacionesActivos.removeAll { $0.simbolo.uppercased() == sym }
        persist()
    }

    func calcularExposicion(resumen: ResumenCartera, lang: ResolvedLanguage? = nil) -> PortfolioExposure {
        let resolvedLang = lang ?? activeLang
        let key = ExposureCacheKey(
            dataRevision: dataRevision,
            posicionesCount: resumen.posiciones.count,
            totalInvestedCents: Int64((resumen.capitalInvertidoTotal * 100).rounded()),
            totalValueCents: Int64(((resumen.valorActualTotal ?? 0) * 100).rounded()),
            lang: resolvedLang
        )
        if let cached = cachedExposures[key] {
            return cached
        }
        let computed = ExposureEngine.computeExposure(
            posiciones: resumen.posiciones,
            overrides: clasificacionesActivosPorSimbolo(),
            lang: resolvedLang
        )
        cachedExposures[key] = computed
        return computed
    }

    // MARK: - Alertas Locales de Precio y Rebalanceo (UserNotifications, v1.3.0)

    var alertasPrecio: [AlertaPrecio] {
        database.alertasPrecio
    }

    var alertaRebalanceo: ConfiguracionAlertaRebalanceo {
        database.alertaRebalanceo
    }

    func alertasPrecio(para simbolo: String) -> [AlertaPrecio] {
        let sym = simbolo.uppercased()
        return database.alertasPrecio.filter { $0.simbolo.uppercased() == sym }
    }

    func agregarAlertaPrecio(
        simbolo: String,
        nombreActivo: String,
        condicion: CondicionAlertaPrecio,
        precioObjetivoEur: Double
    ) async {
        guard precioObjetivoEur.isFinite, precioObjetivoEur > 0 else { return }
        _ = await LocalNotificationService.shared.requestAuthorizationIfNeeded()
        let alerta = AlertaPrecio(
            simbolo: simbolo,
            nombreActivo: nombreActivo,
            condicion: condicion,
            precioObjetivoEur: precioObjetivoEur,
            activa: true,
            disparada: false
        )
        database.alertasPrecio.append(alerta)
        persist()
        statusMessage = L10n.format(.statusAlertCreatedFmt, arguments: [nombreActivo, condicion.simboloCorto, TRFormatters.formatEUR(precioObjetivoEur, lang: activeLang)], lang: activeLang)
    }

    func alternarAlertaPrecio(id: UUID) async {
        guard let idx = database.alertasPrecio.firstIndex(where: { $0.id == id }) else { return }
        database.alertasPrecio[idx].activa.toggle()
        if database.alertasPrecio[idx].activa {
            database.alertasPrecio[idx].disparada = false
            _ = await LocalNotificationService.shared.requestAuthorizationIfNeeded()
        }
        persist()
    }

    func rearmarAlertaPrecio(id: UUID) {
        guard let idx = database.alertasPrecio.firstIndex(where: { $0.id == id }) else { return }
        database.alertasPrecio[idx].disparada = false
        database.alertasPrecio[idx].activa = true
        persist()
    }

    func eliminarAlertaPrecio(id: UUID) {
        database.alertasPrecio.removeAll { $0.id == id }
        persist()
    }

    func actualizarAlertaRebalanceo(activa: Bool, umbralPct: Double) async {
        if activa {
            _ = await LocalNotificationService.shared.requestAuthorizationIfNeeded()
        }
        database.alertaRebalanceo.activa = activa
        database.alertaRebalanceo.umbralDesviacionPct = min(50, max(0.5, umbralPct))
        persist()
    }

    /// Evalúa alertas de precio y de desviación de rebalanceo tras actualizar cotizaciones,
    /// marcándolas como disparadas (precio) o con enfriamiento de 24 h (rebalanceo) para evitar bucles.
    func evaluarAlertasLocales(perfil: Perfil?) async {
        let now = Date()
        var changed = false

        // 1. Alertas de precio
        for idx in database.alertasPrecio.indices {
            let alert = database.alertasPrecio[idx]
            guard alert.activa && !alert.disparada else { continue }
            guard let m = mapeo(para: alert.simbolo), let currentPrice = m.precioEfectivo else { continue }

            let triggered: Bool
            switch alert.condicion {
            case .porEncima:
                triggered = currentPrice >= alert.precioObjetivoEur
            case .porDebajo:
                triggered = currentPrice <= alert.precioObjetivoEur
            }

            if triggered {
                database.alertasPrecio[idx].disparada = true
                database.alertasPrecio[idx].ultimaNotificacion = now
                changed = true

                await LocalNotificationService.shared.post(
                    identifier: "price-alert-\(alert.id.uuidString)",
                    title: L10n.format(.notifPriceAlertTitleFmt, arguments: [alert.nombreActivo], lang: activeLang),
                    subtitle: "\(alert.condicion.etiqueta(lang: activeLang)) \(TRFormatters.formatEUR(alert.precioObjetivoEur, lang: activeLang))",
                    body: L10n.format(.notifPriceAlertBodyFmt, arguments: [TRFormatters.formatEUR(currentPrice, lang: activeLang), m.tickerYahoo], lang: activeLang)
                )
            }
        }

        // 2. Alertas de desviación de rebalanceo (cooldown 24 h por símbolo)
        if database.alertaRebalanceo.activa, let perfil {
            let resumen = calcularResumen(perfil: perfil)
            let plan = calcularPlanRebalanceo(perfil: perfil, resumen: resumen, nuevaAportacion: 0)
            let threshold = database.alertaRebalanceo.umbralDesviacionPct
            let cooldownSeconds: TimeInterval = 24 * 3600

            for row in plan.rows where row.pesoObjetivoPct > 0 && abs(row.desviacionPct) >= threshold {
                let sym = row.simbolo.uppercased()
                if let lastSent = database.alertaRebalanceo.ultimaNotificacionPorSimbolo[sym],
                   now.timeIntervalSince(lastSent) < cooldownSeconds {
                    continue
                }
                database.alertaRebalanceo.ultimaNotificacionPorSimbolo[sym] = now
                changed = true

                let dir = row.desviacionPct > 0
                    ? L10n.tr(.notifOverweight, lang: activeLang)
                    : L10n.tr(.notifUnderweight, lang: activeLang)
                await LocalNotificationService.shared.post(
                    identifier: "rebalance-alert-\(sym)",
                    title: L10n.format(.notifRebalanceTitleFmt, arguments: [row.nombre], lang: activeLang),
                    subtitle: L10n.format(.notifRebalanceSubFmt, arguments: [TRFormatters.formatPercent(row.desviacionPct, signed: true, lang: activeLang), TRFormatters.formatPercent(threshold, lang: activeLang)], lang: activeLang),
                    body: L10n.format(.notifRebalanceBodyFmt, arguments: [TRFormatters.formatPercent(row.pesoActualPct, lang: activeLang), TRFormatters.formatPercent(row.pesoObjetivoPct, lang: activeLang), dir], lang: activeLang)
                )
            }
        }

        if changed {
            persist()
        }
    }

    // MARK: - Comprobador de Actualizaciones desde GitHub Releases (v1.3.0)

    func buscarActualizaciones(mostrarHoja: Bool = true) async {
        guard !isCheckingUpdates else { return }
        isCheckingUpdates = true
        updaterService.reset()
        let outcome = await GitHubUpdateChecker.checkLatestRelease(currentVersion: currentAppVersion)
        updateCheckOutcome = outcome
        isCheckingUpdates = false
        if mostrarHoja {
            showUpdateResultSheet = true
        }
    }

    func instalarActualizacion(_ release: GitHubReleaseInfo) {
        updaterService.installUpdate(release: release, lang: activeLang)
    }

    private func upsertMapeo(_ mapeo: ActivoMapeo) {
        if let idx = database.mapeos.firstIndex(where: { $0.simbolo == mapeo.simbolo }) {
            database.mapeos[idx] = mapeo
        } else {
            database.mapeos.append(mapeo)
        }
    }

    /// Devuelve el ajuste manual de coste activo para un perfil y símbolo, si existe.
    func ajusteCoste(perfil: Perfil, simbolo: String) -> AjusteCosteManual? {
        let sym = simbolo.uppercased()
        return database.ajustesCoste.first { $0.perfilID == perfil.id && $0.simbolo == sym }
    }

    /// Guarda o actualiza un ajuste manual de coste de adquisición para un activo del perfil.
    func guardarAjusteCoste(
        perfil: Perfil,
        simbolo: String,
        modo: ModoAjusteCoste,
        importeEur: Double,
        nota: String
    ) {
        let sym = simbolo.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard !sym.isEmpty, importeEur.isFinite, importeEur >= 0 else { return }
        let ajuste = AjusteCosteManual(
            perfilID: perfil.id,
            simbolo: sym,
            modo: modo,
            importeEur: importeEur,
            nota: nota.trimmingCharacters(in: .whitespacesAndNewlines)
        )
        if let idx = database.ajustesCoste.firstIndex(where: { $0.perfilID == perfil.id && $0.simbolo == sym }) {
            database.ajustesCoste[idx] = ajuste
        } else {
            database.ajustesCoste.append(ajuste)
        }
        persist()
        statusMessage = L10n.format(.statusCostSavedFmt, arguments: [sym, TRFormatters.formatEUR(importeEur, lang: activeLang)], lang: activeLang)
    }

    /// Elimina un ajuste manual de coste existente.
    func eliminarAjusteCoste(perfil: Perfil, simbolo: String) {
        let sym = simbolo.uppercased()
        database.ajustesCoste.removeAll { $0.perfilID == perfil.id && $0.simbolo == sym }
        persist()
        statusMessage = L10n.format(.statusCostDeletedFmt, arguments: [sym], lang: activeLang)
    }

    // MARK: - Objetivos de Rebalanceo

    func objetivosPorSimbolo(perfil: Perfil) -> [String: Double] {
        var out: [String: Double] = [:]
        for obj in database.objetivosRebalanceo where obj.perfilID == perfil.id {
            out[obj.simbolo.uppercased()] = obj.porcentajeObjetivo
        }
        return out
    }

    func guardarObjetivoRebalanceo(perfil: Perfil, simbolo: String, porcentaje: Double) {
        let sym = simbolo.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard !sym.isEmpty, porcentaje.isFinite else { return }
        let clamped = min(100, max(0, (porcentaje * 100).rounded() / 100))
        database.objetivosRebalanceo.removeAll { $0.perfilID == perfil.id && $0.simbolo == sym }
        if clamped > 0 {
            database.objetivosRebalanceo.append(
                ObjetivoRebalanceo(perfilID: perfil.id, simbolo: sym, porcentajeObjetivo: clamped)
            )
        }
        persist()
    }

    func igualarObjetivosAlActual(perfil: Perfil, resumen: ResumenCartera) {
        database.objetivosRebalanceo.removeAll { $0.perfilID == perfil.id }
        let total = resumen.posiciones.reduce(0.0) { $0 + max(0, $1.valorActual ?? $1.capitalInvertido) }
        guard total > 0 else { persist(); return }
        var sumSoFar = 0.0
        for (idx, pos) in resumen.posiciones.enumerated() {
            let val = max(0, pos.valorActual ?? pos.capitalInvertido)
            let pct: Double
            if idx == resumen.posiciones.count - 1 {
                pct = max(0, ((100.0 - sumSoFar) * 100).rounded() / 100)
            } else {
                pct = ((val / total) * 100.0 * 100).rounded() / 100
                sumSoFar += pct
            }
            if pct > 0 {
                database.objetivosRebalanceo.append(
                    ObjetivoRebalanceo(perfilID: perfil.id, simbolo: pos.simbolo, porcentajeObjetivo: pct)
                )
            }
        }
        persist()
        statusMessage = L10n.tr(.statusObjectivesMatched, lang: activeLang)
    }

    func limpiarObjetivosRebalanceo(perfil: Perfil) {
        database.objetivosRebalanceo.removeAll { $0.perfilID == perfil.id }
        persist()
        statusMessage = L10n.tr(.statusObjectivesCleared, lang: activeLang)
    }

    // MARK: - Cálculos Fase 3 (Fiscalidad, Rebalanceo, Simulador, Dividendos)

    func calcularReporteFiscal(perfil: Perfil, year: Int?) -> FiscalYearReport {
        let txs = database.transacciones
            .filter { $0.perfilID == perfil.id }
            .map(TxSnapshot.init(from:))

        var mapeoDict: [String: PortfolioEngine.MapeoValoracion] = [:]
        for m in database.mapeos {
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

        var ajusteDict: [String: (modo: ModoAjusteCoste, importeEur: Double)] = [:]
        for a in database.ajustesCoste where a.perfilID == perfil.id {
            ajusteDict[a.simbolo.uppercased()] = (a.modo, a.importeEur)
        }

        return FiscalReportEngine.computeReport(
            transacciones: txs,
            selectedYear: year,
            mapeosPorSimbolo: mapeoDict,
            ajustesPorSimbolo: ajusteDict,
            incluirPerksComoInvertido: incluirPerksComoInvertido
        )
    }

    func calcularPlanRebalanceo(perfil: Perfil, resumen: ResumenCartera, nuevaAportacion: Double) -> RebalancePlan {
        RebalanceEngine.computePlan(
            posiciones: resumen.posiciones,
            objetivosPorSimbolo: objetivosPorSimbolo(perfil: perfil),
            nuevaAportacionEur: nuevaAportacion
        )
    }

    func calcularBaselineSimulador(perfil: Perfil, resumen: ResumenCartera, lang: ResolvedLanguage? = nil) -> SimulatorBaseline {
        let txs = database.transacciones
            .filter { $0.perfilID == perfil.id }
            .map(TxSnapshot.init(from:))
        return SimulatorEngine.computeBaseline(transacciones: txs, resumen: resumen, lang: lang ?? activeLang)
    }

    func calcularIngresosPasivos(perfil: Perfil, lang: ResolvedLanguage? = nil) -> PassiveIncomeReport {
        let txs = database.transacciones
            .filter { $0.perfilID == perfil.id }
            .map(TxSnapshot.init(from:))
        return PassiveIncomeEngine.computeReport(transacciones: txs, lang: lang ?? activeLang)
    }

    // MARK: - Backup / Restauración (.json)

    func crearDocumentoBackup() throws -> PortfolioBackupDocument {
        try PortfolioBackupDocument(database: realDatabaseBackup ?? database)
    }

    func restaurarBackup(desde url: URL) {
        let needsStop = url.startAccessingSecurityScopedResource()
        defer {
            if needsStop { url.stopAccessingSecurityScopedResource() }
        }
        do {
            let data = try Data(contentsOf: url)
            let restored = try PortfolioBackupDocument.decodeDatabase(from: data)
            self.database = restored
            self.selectedProfileID = restored.perfiles.first?.id
            self.ultimaActualizacionPrecios = restored.mapeos.compactMap(\.ultimaActualizacion).max()
            persist()
            errorMessage = nil
            statusMessage = L10n.format(.statusBackupRestoredFmt, arguments: [restored.perfiles.count, restored.transacciones.count, restored.mapeos.count], lang: activeLang)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    /// Calcula la serie temporal de evolución (1D, 1S, 1M, YTD, 1A, Todo) para el perfil activo (cacheada O(1)).
    func calcularSerieTemporal(perfil: Perfil, range: HeroChartRange? = nil, lang: ResolvedLanguage? = nil) -> PortfolioEvolutionSeries {
        let effectiveRange = range ?? heroRange
        let effectiveLang = lang ?? activeLang
        let cacheKey = SeriesCacheKey(
            dataRevision: dataRevision,
            profileID: perfil.id,
            range: effectiveRange,
            incluirPerks: incluirPerksComoInvertido,
            lang: effectiveLang
        )
        if let cached = cachedSeries[cacheKey] {
            return cached
        }

        let txs = database.transacciones
            .filter { $0.perfilID == perfil.id }
            .map(TxSnapshot.init(from:))

        var ajusteDict: [String: (modo: ModoAjusteCoste, importeEur: Double)] = [:]
        for a in database.ajustesCoste where a.perfilID == perfil.id {
            ajusteDict[a.simbolo.uppercased()] = (a.modo, a.importeEur)
        }

        let computed = PortfolioTimeSeriesEngine.computeSeries(
            transacciones: txs,
            range: effectiveRange,
            mapeos: database.mapeos,
            ajustesPorSimbolo: ajusteDict,
            incluirPerksComoInvertido: incluirPerksComoInvertido,
            lang: effectiveLang
        )
        cachedSeries[cacheKey] = computed
        return computed
    }

    /// Calcula el resumen de cartera para el perfil activo (cacheado O(1) para evitar recalcular XIRR/TWR/Drawdown en cada frame).
    func calcularResumen(
        perfil: Perfil,
        incluirPerksComoInvertido overridePerks: Bool? = nil
    ) -> ResumenCartera {
        let usePerks = overridePerks ?? incluirPerksComoInvertido
        let cacheKey = ResumenCacheKey(
            dataRevision: dataRevision,
            profileID: perfil.id,
            incluirPerks: usePerks
        )
        if let cached = cachedResumenes[cacheKey] {
            return cached
        }

        let txs = database.transacciones
            .filter { $0.perfilID == perfil.id }
            .map(TxSnapshot.init(from:))

        var mapeoDict: [String: PortfolioEngine.MapeoValoracion] = [:]
        mapeoDict.reserveCapacity(database.mapeos.count)
        for m in database.mapeos {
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

        var ajusteDict: [String: (modo: ModoAjusteCoste, importeEur: Double)] = [:]
        for a in database.ajustesCoste where a.perfilID == perfil.id {
            ajusteDict[a.simbolo.uppercased()] = (a.modo, a.importeEur)
        }

        let computed = PortfolioEngine.calcularResumen(
            transacciones: txs,
            mapeosPorSimbolo: mapeoDict,
            ajustesPorSimbolo: ajusteDict,
            incluirPerksComoInvertido: usePerks
        )
        cachedResumenes[cacheKey] = computed
        return computed
    }
}
