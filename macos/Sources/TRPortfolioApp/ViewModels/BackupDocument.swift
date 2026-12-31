import Foundation
import SwiftUI
import TRPortfolioCore
import UniformTypeIdentifiers

/// Envoltorio JSON versionado para copias de seguridad completas de Portfolio TR.
struct PortfolioBackupEnvelope: Codable, Sendable {
    let app: String
    let schemaVersion: Int
    let exportedAt: Date
    let data: PortfolioDatabase
}

/// Documento SwiftUI `FileDocument` para exportar la base de datos completa mediante `fileExporter`.
struct PortfolioBackupDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.json] }

    let jsonData: Data

    init(database: PortfolioDatabase) throws {
        let envelope = PortfolioBackupEnvelope(
            app: "PortfolioTR-macOS",
            schemaVersion: database.schemaVersion,
            exportedAt: Date(),
            data: database
        )
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        self.jsonData = try encoder.encode(envelope)
    }

    init(configuration: ReadConfiguration) throws {
        self.jsonData = configuration.file.regularFileContents ?? Data()
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: jsonData)
    }

    /// Parsea un archivo de backup (tanto con envoltorio `PortfolioBackupEnvelope` como `PortfolioDatabase` directo).
    static func decodeDatabase(from data: Data) throws -> PortfolioDatabase {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        if let envelope = try? decoder.decode(PortfolioBackupEnvelope.self, from: data) {
            return envelope.data
        }
        return try decoder.decode(PortfolioDatabase.self, from: data)
    }
}
