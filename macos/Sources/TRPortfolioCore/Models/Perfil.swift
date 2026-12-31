import Foundation

/// Perfil familiar independiente (aislado completamente del resto de perfiles).
public struct Perfil: Identifiable, Codable, Hashable, Sendable {
    public let id: UUID
    public var nombre: String
    public var colorHex: String
    public var fechaCreacion: Date

    public init(
        id: UUID = UUID(),
        nombre: String,
        colorHex: String = "#00B464",
        fechaCreacion: Date = Date()
    ) {
        self.id = id
        self.nombre = nombre.trimmingCharacters(in: .whitespacesAndNewlines)
        self.colorHex = colorHex
        self.fechaCreacion = fechaCreacion
    }
}
