import Foundation

/// Evento de split (desdoblamiento) de una acción.
public struct SplitEvento: Codable, Hashable, Sendable {
    /// Fecha efectiva en formato `YYYY-MM-DD`.
    public let fecha: String
    /// Factor multiplicador (> 0, distinto de 1; ej. `3.0` en un split 3:1).
    public let factor: Double
    /// Origen del split (`auto` desde Yahoo Finance o `manual` introducido por el usuario).
    public let origen: String

    public init(fecha: String, factor: Double, origen: String = "auto") {
        self.fecha = fecha
        self.factor = factor
        self.origen = origen
    }
}

/// Caché local persistente que mapea `ISIN/símbolo -> ticker de Yahoo Finance`
/// junto con su último precio válido (siempre normalizado a EUR), divisa original, histórico y splits.
public struct ActivoMapeo: Identifiable, Codable, Hashable, Sendable {
    public var id: String { simbolo }
    /// ISIN de 12 caracteres (ej. `IE00B5BMR087`) o símbolo cripto (ej. `BTC`).
    public let simbolo: String
    public var tickerYahoo: String
    public var bolsa: String
    /// Divisa en la que están almacenados `ultimoPrecio` e históricos (siempre `EUR`).
    public var divisa: String
    /// Divisa real devuelta por Yahoo Finance (`EUR`, `USD`, `HKD`, `GBP`, etc.).
    public var divisaOriginal: String
    /// Tipo de cambio aplicado hacia EUR si `divisaOriginal != "EUR"` (ej. `0.855` para `USDEUR=X`).
    public var tasaCambioAplicada: Double?
    public var nombre: String
    public var ultimoPrecio: Double?
    public var precioManual: Double?
    public var fechaCierre: String?
    public var fechaIntradia: String?
    public var ultimaActualizacion: Date?
    public var historicoDiario: [String: Double]
    public var historicoIntradia: [String: Double]
    public var splits: [SplitEvento]

    public var precioEfectivo: Double? {
        if let manual = precioManual, manual.isFinite, manual > 0 {
            return manual
        }
        if let market = ultimoPrecio, market.isFinite, market > 0 {
            return market
        }
        return nil
    }

    /// Etiqueta discreta cuando el precio se ha convertido automáticamente a EUR (ej. `USD→EUR`, `HKD→EUR`).
    public var conversionDivisaEtiqueta: String? {
        let orig = divisaOriginal.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard !orig.isEmpty, orig != "EUR" else { return nil }
        return "\(orig)→EUR"
    }

    public init(
        simbolo: String,
        tickerYahoo: String,
        bolsa: String = "",
        divisa: String = "EUR",
        divisaOriginal: String? = nil,
        tasaCambioAplicada: Double? = nil,
        nombre: String = "",
        ultimoPrecio: Double? = nil,
        precioManual: Double? = nil,
        fechaCierre: String? = nil,
        fechaIntradia: String? = nil,
        ultimaActualizacion: Date? = nil,
        historicoDiario: [String: Double] = [:],
        historicoIntradia: [String: Double] = [:],
        splits: [SplitEvento] = []
    ) {
        self.simbolo = simbolo.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        self.tickerYahoo = tickerYahoo.trimmingCharacters(in: .whitespacesAndNewlines)
        self.bolsa = bolsa
        self.divisa = divisa.uppercased()
        self.divisaOriginal = (divisaOriginal ?? divisa).uppercased()
        self.tasaCambioAplicada = tasaCambioAplicada
        self.nombre = nombre
        self.ultimoPrecio = ultimoPrecio
        self.precioManual = precioManual
        self.fechaCierre = fechaCierre
        self.fechaIntradia = fechaIntradia
        self.ultimaActualizacion = ultimaActualizacion
        self.historicoDiario = historicoDiario
        self.historicoIntradia = historicoIntradia
        self.splits = splits
    }

    private enum CodingKeys: String, CodingKey {
        case simbolo, tickerYahoo, bolsa, divisa, divisaOriginal, tasaCambioAplicada
        case nombre, ultimoPrecio, precioManual, fechaCierre, fechaIntradia, ultimaActualizacion
        case historicoDiario, historicoIntradia, splits
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.simbolo = try c.decode(String.self, forKey: .simbolo)
        self.tickerYahoo = try c.decode(String.self, forKey: .tickerYahoo)
        self.bolsa = try c.decodeIfPresent(String.self, forKey: .bolsa) ?? ""
        let decodedDivisa = try c.decodeIfPresent(String.self, forKey: .divisa) ?? "EUR"
        self.divisa = decodedDivisa
        self.divisaOriginal = try c.decodeIfPresent(String.self, forKey: .divisaOriginal) ?? decodedDivisa
        self.tasaCambioAplicada = try c.decodeIfPresent(Double.self, forKey: .tasaCambioAplicada)
        self.nombre = try c.decodeIfPresent(String.self, forKey: .nombre) ?? ""
        self.ultimoPrecio = try c.decodeIfPresent(Double.self, forKey: .ultimoPrecio)
        self.precioManual = try c.decodeIfPresent(Double.self, forKey: .precioManual)
        self.fechaCierre = try c.decodeIfPresent(String.self, forKey: .fechaCierre)
        self.fechaIntradia = try c.decodeIfPresent(String.self, forKey: .fechaIntradia)
        self.ultimaActualizacion = try c.decodeIfPresent(Date.self, forKey: .ultimaActualizacion)
        self.historicoDiario = try c.decodeIfPresent([String: Double].self, forKey: .historicoDiario) ?? [:]
        self.historicoIntradia = try c.decodeIfPresent([String: Double].self, forKey: .historicoIntradia) ?? [:]
        self.splits = try c.decodeIfPresent([SplitEvento].self, forKey: .splits) ?? []
    }
}
