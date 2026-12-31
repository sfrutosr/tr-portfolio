import Foundation

/// Tipo normalizado de operación de inversión de Trade Republic.
public enum TipoTransaccion: String, Codable, CaseIterable, Sendable {
    case buy = "BUY"
    case sell = "SELL"
    case dividend = "DIVIDEND"
    case interestPayment = "INTEREST_PAYMENT"
    case benefitsSaveback = "BENEFITS_SAVEBACK"
    case stockperk = "STOCKPERK"
    case transferIn = "TRANSFER_IN"
    case transferOut = "TRANSFER_OUT"

    public var etiqueta: String {
        switch self {
        case .buy: return "Compra"
        case .sell: return "Venta"
        case .dividend: return "Dividendo"
        case .interestPayment: return "Intereses"
        case .benefitsSaveback: return "Saveback"
        case .stockperk: return "Stockperk"
        case .transferIn: return "Transferencia +"
        case .transferOut: return "Transferencia -"
        }
    }

    public var afectaParticipaciones: Bool {
        switch self {
        case .buy, .sell, .benefitsSaveback, .stockperk, .transferIn, .transferOut:
            return true
        case .dividend, .interestPayment:
            return false
        }
    }

    public var esEntradaParticipaciones: Bool {
        switch self {
        case .buy, .benefitsSaveback, .stockperk, .transferIn:
            return true
        case .sell, .transferOut, .dividend, .interestPayment:
            return false
        }
    }
}

/// Operación individual importada desde un CSV de Trade Republic.
public struct Transaccion: Identifiable, Codable, Hashable, Sendable {
    public var id: String { hashUnico }
    /// Clave única por perfil + operación para impedir duplicados al reimportar CSVs solapados.
    public let hashUnico: String
    public let perfilID: UUID
    public var transactionIdOriginal: String?
    public var fecha: Date
    public var fechaISO: String
    public var tipo: TipoTransaccion
    public var claseActivo: String
    public var simbolo: String
    public var nombre: String
    public var shares: Double
    public var price: Double
    public var amount: Double
    public var fee: Double
    public var tax: Double
    public var moneda: String

    public init(
        hashUnico: String,
        perfilID: UUID,
        transactionIdOriginal: String? = nil,
        fecha: Date,
        fechaISO: String,
        tipo: TipoTransaccion,
        claseActivo: String = "OTHER",
        simbolo: String,
        nombre: String,
        shares: Double,
        price: Double,
        amount: Double,
        fee: Double,
        tax: Double = 0,
        moneda: String = "EUR"
    ) {
        self.hashUnico = hashUnico
        self.perfilID = perfilID
        self.transactionIdOriginal = transactionIdOriginal
        self.fecha = fecha
        self.fechaISO = fechaISO
        self.tipo = tipo
        self.claseActivo = claseActivo.uppercased()
        self.simbolo = simbolo.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        self.nombre = nombre
        self.shares = abs(shares)
        self.price = abs(price)
        self.amount = abs(amount)
        self.fee = abs(fee)
        self.tax = abs(tax)
        self.moneda = moneda.uppercased()
    }
}
