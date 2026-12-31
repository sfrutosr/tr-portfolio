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

    public var etiqueta: String { etiqueta(lang: .es) }

    public func etiqueta(lang: ResolvedLanguage) -> String {
        switch self {
        case .buy: return L10n.tr(.txBuy, lang: lang)
        case .sell: return L10n.tr(.txSell, lang: lang)
        case .dividend: return L10n.tr(.txDividend, lang: lang)
        case .interestPayment: return L10n.tr(.txInterest, lang: lang)
        case .benefitsSaveback: return L10n.tr(.txSaveback, lang: lang)
        case .stockperk: return L10n.tr(.txStockperk, lang: lang)
        case .transferIn: return L10n.tr(.txTransferIn, lang: lang)
        case .transferOut: return L10n.tr(.txTransferOut, lang: lang)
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
