import Foundation

/// Modo de ajuste manual de coste de adquisición.
public enum ModoAjusteCoste: String, Codable, CaseIterable, Sendable {
    /// Sustituye únicamente las operaciones de transferencia con `amount == 0`.
    case soloTransferencia = "transfer_only"
    /// Sustituye el capital invertido total de la posición.
    case capitalTotal = "total_invested"
}

/// Ajuste manual de coste de adquisición vinculado a un perfil y a un activo concreto.
public struct AjusteCosteManual: Identifiable, Codable, Hashable, Sendable {
    public var id: String { "\(perfilID.uuidString)|\(simbolo)" }
    public let perfilID: UUID
    public let simbolo: String
    public var modo: ModoAjusteCoste
    public var importeEur: Double
    public var nota: String
    public var fechaActualizacion: Date

    public init(
        perfilID: UUID,
        simbolo: String,
        modo: ModoAjusteCoste,
        importeEur: Double,
        nota: String = "",
        fechaActualizacion: Date = Date()
    ) {
        self.perfilID = perfilID
        self.simbolo = simbolo.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        self.modo = modo
        self.importeEur = max(0, importeEur)
        self.nota = nota
        self.fechaActualizacion = fechaActualizacion
    }
}

/// Objetivo porcentual de rebalanceo (*Target Allocation*) por perfil y activo.
public struct ObjetivoRebalanceo: Identifiable, Codable, Hashable, Sendable {
    public var id: String { "\(perfilID.uuidString)|\(simbolo)" }
    public let perfilID: UUID
    public let simbolo: String
    public var porcentajeObjetivo: Double

    public init(
        perfilID: UUID,
        simbolo: String,
        porcentajeObjetivo: Double
    ) {
        self.perfilID = perfilID
        self.simbolo = simbolo.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        self.porcentajeObjetivo = min(100, max(0, porcentajeObjetivo))
    }
}
