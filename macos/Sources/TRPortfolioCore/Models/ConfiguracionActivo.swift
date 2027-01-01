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

/// Categoría de exposición para el desglose por tipo de activo en Resumen.
public enum TipoActivoExposicion: String, CaseIterable, Identifiable, Codable, Hashable, Sendable {
    case etf = "ETF"
    case acciones = "Acciones"
    case cripto = "Cripto"
    case materiasPrimas = "Materias primas / Oro"

    public var id: String { rawValue }
    public var titulo: String { titulo(lang: .es) }

    public func titulo(lang: ResolvedLanguage) -> String {
        switch self {
        case .etf: return L10n.tr(.assetTypeETF, lang: lang)
        case .acciones: return L10n.tr(.assetTypeStocks, lang: lang)
        case .cripto: return L10n.tr(.assetTypeCrypto, lang: lang)
        case .materiasPrimas: return L10n.tr(.assetTypeCommodities, lang: lang)
        }
    }
}

/// Clasificación manual opcional del tipo de activo para un símbolo/ISIN concreto.
public struct ClasificacionActivoOverride: Identifiable, Codable, Hashable, Sendable {
    public var id: String { simbolo }
    public let simbolo: String
    public var tipo: TipoActivoExposicion

    public init(simbolo: String, tipo: TipoActivoExposicion) {
        self.simbolo = simbolo.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        self.tipo = tipo
    }
}

/// Condición de disparo para una alerta local de precio.
public enum CondicionAlertaPrecio: String, CaseIterable, Identifiable, Codable, Hashable, Sendable {
    case porEncima = "above"
    case porDebajo = "below"

    public var id: String { rawValue }

    public var etiqueta: String { etiqueta(lang: .es) }

    public func etiqueta(lang: ResolvedLanguage) -> String {
        switch self {
        case .porEncima: return L10n.tr(.alertCondAbove, lang: lang)
        case .porDebajo: return L10n.tr(.alertCondBelow, lang: lang)
        }
    }

    public var simboloCorto: String {
        switch self {
        case .porEncima: return "≥"
        case .porDebajo: return "≤"
        }
    }
}

/// Alerta local de precio en EUR evaluada automáticamente al actualizar cotizaciones.
public struct AlertaPrecio: Identifiable, Codable, Hashable, Sendable {
    public let id: UUID
    public let simbolo: String
    public var nombreActivo: String
    public var condicion: CondicionAlertaPrecio
    public var precioObjetivoEur: Double
    public var activa: Bool
    public var disparada: Bool
    public var ultimaNotificacion: Date?

    public init(
        id: UUID = UUID(),
        simbolo: String,
        nombreActivo: String,
        condicion: CondicionAlertaPrecio,
        precioObjetivoEur: Double,
        activa: Bool = true,
        disparada: Bool = false,
        ultimaNotificacion: Date? = nil
    ) {
        self.id = id
        self.simbolo = simbolo.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        self.nombreActivo = nombreActivo
        self.condicion = condicion
        self.precioObjetivoEur = max(0, precioObjetivoEur)
        self.activa = activa
        self.disparada = disparada
        self.ultimaNotificacion = ultimaNotificacion
    }
}

/// Configuración de alertas locales por desviación de rebalanceo (*Target Allocation*).
public struct ConfiguracionAlertaRebalanceo: Codable, Hashable, Sendable {
    public var activa: Bool
    /// Umbral porcentual de desviación absoluta (ej. `5.0` = `±5 %`).
    public var umbralDesviacionPct: Double
    /// Registro del último aviso por símbolo para evitar notificaciones repetidas en bucle (cooldown 24 h).
    public var ultimaNotificacionPorSimbolo: [String: Date]

    public init(
        activa: Bool = false,
        umbralDesviacionPct: Double = 5.0,
        ultimaNotificacionPorSimbolo: [String: Date] = [:]
    ) {
        self.activa = activa
        self.umbralDesviacionPct = min(50, max(0.5, umbralDesviacionPct))
        self.ultimaNotificacionPorSimbolo = ultimaNotificacionPorSimbolo
    }
}

/// Nota personal / tesis de inversión asociada a un perfil y a un activo concreto (`ISIN`/símbolo).
public struct NotaActivo: Identifiable, Codable, Hashable, Sendable {
    public var id: String { "\(perfilID.uuidString)|\(simbolo)" }
    public let perfilID: UUID
    public let simbolo: String
    public var texto: String
    public var fechaActualizacion: Date

    public init(
        perfilID: UUID,
        simbolo: String,
        texto: String,
        fechaActualizacion: Date = Date()
    ) {
        self.perfilID = perfilID
        self.simbolo = simbolo.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        self.texto = texto
        self.fechaActualizacion = fechaActualizacion
    }
}
