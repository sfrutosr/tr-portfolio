import Foundation

/// Contenedor serializable completo de la base de datos local de Portfolio TR.
public struct PortfolioDatabase: Codable, Sendable {
    public var schemaVersion: Int
    public var perfiles: [Perfil]
    public var transacciones: [Transaccion]
    public var mapeos: [ActivoMapeo]
    public var ajustesCoste: [AjusteCosteManual]
    public var objetivosRebalanceo: [ObjetivoRebalanceo]
    public var clasificacionesActivos: [ClasificacionActivoOverride]
    public var alertasPrecio: [AlertaPrecio]
    public var alertaRebalanceo: ConfiguracionAlertaRebalanceo
    public var notasActivos: [NotaActivo]

    public init(
        schemaVersion: Int = 3,
        perfiles: [Perfil] = [],
        transacciones: [Transaccion] = [],
        mapeos: [ActivoMapeo] = [],
        ajustesCoste: [AjusteCosteManual] = [],
        objetivosRebalanceo: [ObjetivoRebalanceo] = [],
        clasificacionesActivos: [ClasificacionActivoOverride] = [],
        alertasPrecio: [AlertaPrecio] = [],
        alertaRebalanceo: ConfiguracionAlertaRebalanceo = ConfiguracionAlertaRebalanceo(),
        notasActivos: [NotaActivo] = []
    ) {
        self.schemaVersion = schemaVersion
        self.perfiles = perfiles
        self.transacciones = transacciones
        self.mapeos = mapeos
        self.ajustesCoste = ajustesCoste
        self.objetivosRebalanceo = objetivosRebalanceo
        self.clasificacionesActivos = clasificacionesActivos
        self.alertasPrecio = alertasPrecio
        self.alertaRebalanceo = alertaRebalanceo
        self.notasActivos = notasActivos
    }

    private enum CodingKeys: String, CodingKey {
        case schemaVersion, perfiles, transacciones, mapeos
        case ajustesCoste, objetivosRebalanceo
        case clasificacionesActivos, alertasPrecio, alertaRebalanceo
        case notasActivos
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.schemaVersion = try c.decodeIfPresent(Int.self, forKey: .schemaVersion) ?? 1
        self.perfiles = try c.decodeIfPresent([Perfil].self, forKey: .perfiles) ?? []
        self.transacciones = try c.decodeIfPresent([Transaccion].self, forKey: .transacciones) ?? []
        self.mapeos = try c.decodeIfPresent([ActivoMapeo].self, forKey: .mapeos) ?? []
        self.ajustesCoste = try c.decodeIfPresent([AjusteCosteManual].self, forKey: .ajustesCoste) ?? []
        self.objetivosRebalanceo = try c.decodeIfPresent([ObjetivoRebalanceo].self, forKey: .objetivosRebalanceo) ?? []
        self.clasificacionesActivos = try c.decodeIfPresent([ClasificacionActivoOverride].self, forKey: .clasificacionesActivos) ?? []
        self.alertasPrecio = try c.decodeIfPresent([AlertaPrecio].self, forKey: .alertasPrecio) ?? []
        self.alertaRebalanceo = try c.decodeIfPresent(ConfiguracionAlertaRebalanceo.self, forKey: .alertaRebalanceo) ?? ConfiguracionAlertaRebalanceo()
        self.notasActivos = try c.decodeIfPresent([NotaActivo].self, forKey: .notasActivos) ?? []
    }
}

/// Resultado de eliminar un perfil y limpiar sus datos locales asociados.
public enum ProfileDeletionResult: Sendable, Equatable {
    case deleted(profileName: String, removedTransactions: Int, removedNotes: Int, removedOrphanedMappings: Int)
    case cannotDeleteLastProfile
    case notFound
}

/// Reglas puras y testeables para borrado seguro de perfiles y limpieza de datos/caché asociada.
public enum ProfileManager {
    public static func isDemoProfile(_ perfil: Perfil) -> Bool {
        perfil.id == DemoPortfolioGenerator.demoProfileUUID
            || perfil.nombre.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() == "demo portfolio"
    }

    public static func transactionCount(for profileID: UUID, in database: PortfolioDatabase) -> Int {
        database.transacciones.reduce(0) { $0 + ($1.perfilID == profileID ? 1 : 0) }
    }

    /// Elimina un perfil y todos sus datos vinculados (transacciones, ajustes de coste, objetivos de rebalanceo,
    /// notas por activo y caché/alertas/clasificaciones huérfanas que no use ningún otro perfil).
    /// Impide eliminar el último perfil restante salvo que `allowDeletingLast == true`.
    @discardableResult
    public static func deleteProfile(
        id: UUID,
        in database: inout PortfolioDatabase,
        allowDeletingLast: Bool = false
    ) -> ProfileDeletionResult {
        guard let target = database.perfiles.first(where: { $0.id == id }) else {
            return .notFound
        }
        guard allowDeletingLast || database.perfiles.count > 1 else {
            return .cannotDeleteLastProfile
        }

        database.perfiles.removeAll { $0.id == id }

        let beforeTxCount = database.transacciones.count
        database.transacciones.removeAll { $0.perfilID == id }
        let removedTxs = beforeTxCount - database.transacciones.count

        database.ajustesCoste.removeAll { $0.perfilID == id }
        database.objetivosRebalanceo.removeAll { $0.perfilID == id }

        let beforeNotesCount = database.notasActivos.count
        database.notasActivos.removeAll { $0.perfilID == id }
        let removedNotes = beforeNotesCount - database.notasActivos.count

        // Limpiar caché de cotizaciones, clasificaciones y alertas huérfanas que ya no referencia ningún perfil restante
        let remainingSymbols = Set(database.transacciones.map { $0.simbolo.uppercased() })
        let beforeMapeosCount = database.mapeos.count
        database.mapeos.removeAll { mapeo in
            let sym = mapeo.simbolo.uppercased()
            if sym.hasPrefix("__BENCH_") { return false }
            return !remainingSymbols.contains(sym)
        }
        let removedMapeos = beforeMapeosCount - database.mapeos.count

        database.clasificacionesActivos.removeAll { !remainingSymbols.contains($0.simbolo.uppercased()) }
        database.alertasPrecio.removeAll { !remainingSymbols.contains($0.simbolo.uppercased()) }

        return .deleted(
            profileName: target.nombre,
            removedTransactions: removedTxs,
            removedNotes: removedNotes,
            removedOrphanedMappings: removedMapeos
        )
    }
}

/// Almacenamiento atómico en JSON en `~/Library/Application Support/TRPortfolio/portfolio-store.json`
/// o en una carpeta personalizada (por ejemplo iCloud Drive) resuelta mediante *security-scoped bookmark*.
public struct LocalPortfolioRepository: Sendable {
    public static let storeFileName = "portfolio-store.json"
    public static let customFolderBookmarkKey = "tr_portfolio_custom_folder_bookmark_v1"
    public static let customFolderPathFallbackKey = "tr_portfolio_custom_folder_path_v1"

    public let fileURL: URL?
    public let scopedDirectoryURL: URL?

    public init(
        fileURL: URL? = LocalPortfolioRepository.defaultStoreURL(),
        scopedDirectoryURL: URL? = nil
    ) {
        self.fileURL = fileURL
        self.scopedDirectoryURL = scopedDirectoryURL
    }

    public static func inMemory() -> LocalPortfolioRepository {
        LocalPortfolioRepository(fileURL: nil, scopedDirectoryURL: nil)
    }

    public static func defaultStoreURL() -> URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        return base
            .appendingPathComponent("TRPortfolio", isDirectory: true)
            .appendingPathComponent(storeFileName)
    }

    public var isUsingCustomFolder: Bool {
        scopedDirectoryURL != nil
    }

    public var activeDirectoryURL: URL? {
        scopedDirectoryURL ?? fileURL?.deletingLastPathComponent()
    }

    /// Resuelve la ubicación activa guardada en `UserDefaults` (carpeta personalizada/iCloud si existe; si no, local).
    public static func resolvedFromPreferences(defaults: UserDefaults = .standard) -> LocalPortfolioRepository {
        if let bookmarkData = defaults.data(forKey: customFolderBookmarkKey) {
            var isStale = false
            // 1. Intento con security-scoped bookmark (apps sandboxed / firmadas)
            if let folderURL = try? URL(
                resolvingBookmarkData: bookmarkData,
                options: [.withSecurityScope],
                relativeTo: nil,
                bookmarkDataIsStale: &isStale
            ) {
                if isStale, let refreshed = try? createBookmark(for: folderURL) {
                    defaults.set(refreshed, forKey: customFolderBookmarkKey)
                }
                return LocalPortfolioRepository(
                    fileURL: folderURL.appendingPathComponent(storeFileName),
                    scopedDirectoryURL: folderURL
                )
            }
            // 2. Fallback para binarios ad-hoc no sandboxed
            if let folderURL = try? URL(
                resolvingBookmarkData: bookmarkData,
                options: [],
                relativeTo: nil,
                bookmarkDataIsStale: &isStale
            ) {
                if isStale, let refreshed = try? createBookmark(for: folderURL) {
                    defaults.set(refreshed, forKey: customFolderBookmarkKey)
                }
                return LocalPortfolioRepository(
                    fileURL: folderURL.appendingPathComponent(storeFileName),
                    scopedDirectoryURL: folderURL
                )
            }
        }

        if let fallbackPath = defaults.string(forKey: customFolderPathFallbackKey),
           !fallbackPath.isEmpty {
            let folderURL = URL(fileURLWithPath: fallbackPath, isDirectory: true)
            if FileManager.default.fileExists(atPath: folderURL.path) {
                return LocalPortfolioRepository(
                    fileURL: folderURL.appendingPathComponent(storeFileName),
                    scopedDirectoryURL: folderURL
                )
            }
        }

        return LocalPortfolioRepository(fileURL: defaultStoreURL(), scopedDirectoryURL: nil)
    }

    /// Crea un bookmark persistente (security-scoped con fallback automático si el binario no está en sandbox).
    public static func createBookmark(for folderURL: URL) throws -> Data {
        if let scoped = try? folderURL.bookmarkData(
            options: [.withSecurityScope],
            includingResourceValuesForKeys: nil,
            relativeTo: nil
        ) {
            return scoped
        }
        return try folderURL.bookmarkData(
            options: [],
            includingResourceValuesForKeys: nil,
            relativeTo: nil
        )
    }

    /// Guarda la carpeta personalizada en `UserDefaults` y devuelve el nuevo repositorio configurado.
    public static func saveCustomFolder(
        _ folderURL: URL,
        defaults: UserDefaults = .standard
    ) throws -> LocalPortfolioRepository {
        let needsStop = folderURL.startAccessingSecurityScopedResource()
        defer {
            if needsStop { folderURL.stopAccessingSecurityScopedResource() }
        }
        let bookmark = try createBookmark(for: folderURL)
        defaults.set(bookmark, forKey: customFolderBookmarkKey)
        defaults.set(folderURL.path, forKey: customFolderPathFallbackKey)
        return LocalPortfolioRepository(
            fileURL: folderURL.appendingPathComponent(storeFileName),
            scopedDirectoryURL: folderURL
        )
    }

    /// Restaura el almacenamiento local por defecto en `Application Support`.
    public static func clearCustomFolder(defaults: UserDefaults = .standard) -> LocalPortfolioRepository {
        defaults.removeObject(forKey: customFolderBookmarkKey)
        defaults.removeObject(forKey: customFolderPathFallbackKey)
        return LocalPortfolioRepository(fileURL: defaultStoreURL(), scopedDirectoryURL: nil)
    }

    public func fileExistsOnDisk() -> Bool {
        guard let url = fileURL else { return false }
        let needsStop = scopedDirectoryURL?.startAccessingSecurityScopedResource() ?? false
        defer {
            if needsStop { scopedDirectoryURL?.stopAccessingSecurityScopedResource() }
        }
        return FileManager.default.fileExists(atPath: url.path)
    }

    public func load() -> PortfolioDatabase {
        guard let url = fileURL else { return PortfolioDatabase() }
        let needsStop = scopedDirectoryURL?.startAccessingSecurityScopedResource() ?? false
        defer {
            if needsStop { scopedDirectoryURL?.stopAccessingSecurityScopedResource() }
        }
        guard FileManager.default.fileExists(atPath: url.path) else {
            return PortfolioDatabase()
        }
        do {
            let data = try Data(contentsOf: url)
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            return try decoder.decode(PortfolioDatabase.self, from: data)
        } catch {
            return PortfolioDatabase()
        }
    }

    public func save(_ database: PortfolioDatabase) throws {
        guard let url = fileURL else { return }
        let needsStop = scopedDirectoryURL?.startAccessingSecurityScopedResource() ?? false
        defer {
            if needsStop { scopedDirectoryURL?.stopAccessingSecurityScopedResource() }
        }
        let dir = url.deletingLastPathComponent()
        if !FileManager.default.fileExists(atPath: dir.path) {
            try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        let data = try encoder.encode(database)
        try data.write(to: url, options: .atomic)
    }
}
