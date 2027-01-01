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
