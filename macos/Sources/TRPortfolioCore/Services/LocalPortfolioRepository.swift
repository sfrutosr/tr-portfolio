import Foundation

/// Contenedor serializable completo de la base de datos local de Portfolio TR.
public struct PortfolioDatabase: Codable, Sendable {
    public var schemaVersion: Int
    public var perfiles: [Perfil]
    public var transacciones: [Transaccion]
    public var mapeos: [ActivoMapeo]
    public var ajustesCoste: [AjusteCosteManual]
    public var objetivosRebalanceo: [ObjetivoRebalanceo]

    public init(
        schemaVersion: Int = 1,
        perfiles: [Perfil] = [],
        transacciones: [Transaccion] = [],
        mapeos: [ActivoMapeo] = [],
        ajustesCoste: [AjusteCosteManual] = [],
        objetivosRebalanceo: [ObjetivoRebalanceo] = []
    ) {
        self.schemaVersion = schemaVersion
        self.perfiles = perfiles
        self.transacciones = transacciones
        self.mapeos = mapeos
        self.ajustesCoste = ajustesCoste
        self.objetivosRebalanceo = objetivosRebalanceo
    }
}

/// Almacenamiento local atómico en JSON dentro de `~/Library/Application Support/TRPortfolio/`
/// (100 % local, sin dependencias externas y compatible con backups JSON directos).
public struct LocalPortfolioRepository: Sendable {
    public let fileURL: URL?

    public init(fileURL: URL? = LocalPortfolioRepository.defaultStoreURL()) {
        self.fileURL = fileURL
    }

    public static func inMemory() -> LocalPortfolioRepository {
        LocalPortfolioRepository(fileURL: nil)
    }

    public static func defaultStoreURL() -> URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        return base
            .appendingPathComponent("TRPortfolio", isDirectory: true)
            .appendingPathComponent("portfolio-store.json")
    }

    public func load() -> PortfolioDatabase {
        guard let url = fileURL, FileManager.default.fileExists(atPath: url.path) else {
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
