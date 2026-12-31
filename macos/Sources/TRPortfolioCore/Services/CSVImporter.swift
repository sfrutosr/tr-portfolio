import Foundation

/// Fila ya validada y normalizada extraída de un CSV de Trade Republic (antes de persistir).
public struct ParsedCSVTransaction: Hashable, Sendable {
    public let baseHash: String
    public let transactionIdOriginal: String?
    public let fecha: Date
    public let fechaISO: String
    public let tipo: TipoTransaccion
    public let claseActivo: String
    public let simbolo: String
    public let nombre: String
    public let shares: Double
    public let price: Double
    public let amount: Double
    public let fee: Double
    public let tax: Double
    public let moneda: String
}

/// Resultado puro del parseo de un CSV (sin efectos secundarios en base de datos).
public struct CSVParseResult: Sendable {
    public let transacciones: [ParsedCSVTransaction]
    public let totalFilasLeidas: Int
    public let filasIgnoradas: Int
    public let duplicadosInternos: Int
    public let simbolosInversionUnicos: [String]
}

/// Resultado de importar un CSV en SwiftData para un perfil concreto.
public struct CSVImportSummary: Sendable {
    public let insertadas: Int
    public let duplicadas: Int
    public let ignoradas: Int
    /// Lista ordenada de ISINs/símbolos únicos que todavía no tienen un `ActivoMapeo` válido.
    public let simbolosSinMapeo: [String]
    /// Mapa `simbolo -> nombre` para enriquecer los nuevos mapeos al resolverlos.
    public let nombresPorSimbolo: [String: String]
}

public enum CSVImportError: LocalizedError {
    case archivoVacio
    case columnasFaltantes

    public var errorDescription: String? {
        switch self {
        case .archivoVacio:
            return "El archivo CSV está vacío o no contiene operaciones."
        case .columnasFaltantes:
            return "El CSV no tiene las columnas esperadas de Trade Republic (se requiere al menos date y type/category)."
        }
    }
}

/// Servicio encargado de parsear archivos CSV exportados de Trade Republic e importarlos en SwiftData.
public enum CSVImporter {
    private static let alwaysIgnoredTypes: Set<String> = [
        "CARD_TRANSACTION",
        "CUSTOMER_INPAYMENT",
        "GIFT"
    ]

    private static let ignoredStatuses: Set<String> = [
        "CANCELED", "CANCELLED", "FAILED", "REJECTED", "DECLINED", "EXPIRED"
    ]

    private static let investmentAssetClasses: Set<String> = [
        "STOCK", "FUND", "ETF", "CRYPTO", "BOND"
    ]

    /// Parser CSV RFC-4180 (soporta comillas, comas internas, `""` escapadas, BOM UTF-8 y CRLF/LF).
    public static func parseCSVRows(_ text: String) -> [[String]] {
        let clean = text.hasPrefix("\u{FEFF}") ? String(text.dropFirst()) : text
        var rows: [[String]] = []
        var currentRow: [String] = []
        var currentField = ""
        var inQuotes = false

        let chars = Array(clean)
        var i = 0
        while i < chars.count {
            let ch = chars[i]
            let next: Character? = (i + 1 < chars.count) ? chars[i + 1] : nil

            if inQuotes {
                if ch == "\"" && next == "\"" {
                    currentField.append("\"")
                    i += 2
                    continue
                } else if ch == "\"" {
                    inQuotes = false
                } else {
                    currentField.append(ch)
                }
            } else if ch == "\"" && currentField.isEmpty {
                inQuotes = true
            } else if ch == "," {
                currentRow.append(currentField)
                currentField = ""
            } else if ch == "\r" && next == "\n" {
                currentRow.append(currentField)
                rows.append(currentRow)
                currentRow = []
                currentField = ""
                i += 2
                continue
            } else if ch == "\n" || ch == "\r" {
                currentRow.append(currentField)
                rows.append(currentRow)
                currentRow = []
                currentField = ""
            } else {
                currentField.append(ch)
            }
            i += 1
        }

        if !currentField.isEmpty || !currentRow.isEmpty {
            currentRow.append(currentField)
            rows.append(currentRow)
        }

        return rows.filter { row in
            row.contains { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
        }
    }

    /// Convierte de forma robusta números en formato europeo (`1.234,56`, `-15,00`) o anglosajón (`1,234.56`, `0.006666`).
    public static func parseNumber(_ raw: String) -> Double {
        var s = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !s.isEmpty else { return 0 }

        s = s
            .replacingOccurrences(of: "€", with: "")
            .replacingOccurrences(of: "$", with: "")
            .replacingOccurrences(of: "£", with: "")
            .replacingOccurrences(of: " ", with: "")
            .replacingOccurrences(of: "\u{00A0}", with: "")

        let hasComma = s.contains(",")
        let hasDot = s.contains(".")

        if hasComma && !hasDot {
            s = s.replacingOccurrences(of: ",", with: ".")
        } else if hasComma && hasDot {
            if let lastComma = s.lastIndex(of: ","), let lastDot = s.lastIndex(of: "."), lastComma > lastDot {
                s = s.replacingOccurrences(of: ".", with: "").replacingOccurrences(of: ",", with: ".")
            } else {
                s = s.replacingOccurrences(of: ",", with: "")
            }
        }

        guard let num = Double(s), num.isFinite else { return 0 }
        return num
    }

    /// Parsea fechas ISO 8601 (`2026-01-16T09:15:00+0100`, `2026-01-16`) o `DD/MM/YYYY`.
    public static func parseDate(_ raw: String) -> (date: Date, isoDate: String)? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        // Extraer YYYY-MM-DD directamente si empieza por fecha ISO
        if trimmed.count >= 10 {
            let prefix = String(trimmed.prefix(10))
            let parts = prefix.split(separator: "-")
            if parts.count == 3, parts[0].count == 4, parts[1].count == 2, parts[2].count == 2,
               let y = Int(parts[0]), let m = Int(parts[1]), let d = Int(parts[2]) {
                let isoFormatter = ISO8601DateFormatter()
                isoFormatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
                if let dt = isoFormatter.date(from: trimmed) {
                    return (dt, prefix)
                }
                isoFormatter.formatOptions = [.withInternetDateTime]
                if let dt = isoFormatter.date(from: trimmed) {
                    return (dt, prefix)
                }
                // Formatos tipo 2026-01-16T09:15:00+0100 (sin dos puntos en offset) o YYYY-MM-DD HH:mm:ss
                let fallbackFormats = [
                    "yyyy-MM-dd'T'HH:mm:ssZ",
                    "yyyy-MM-dd'T'HH:mm:ss.SSSZ",
                    "yyyy-MM-dd HH:mm:ss",
                    "yyyy-MM-dd"
                ]
                let df = DateFormatter()
                df.locale = Locale(identifier: "en_US_POSIX")
                df.timeZone = TimeZone(identifier: "Europe/Madrid") ?? .current
                for fmt in fallbackFormats {
                    df.dateFormat = fmt
                    if let dt = df.date(from: trimmed) {
                        return (dt, prefix)
                    }
                }
                var comps = DateComponents()
                comps.year = y
                comps.month = m
                comps.day = d
                if let dt = Calendar(identifier: .gregorian).date(from: comps) {
                    return (dt, prefix)
                }
            }
        }

        // Intento DD/MM/YYYY o DD.MM.YYYY
        let euroFormats = ["dd/MM/yyyy HH:mm:ss", "dd/MM/yyyy HH:mm", "dd/MM/yyyy", "dd.MM.yyyy"]
        let df = DateFormatter()
        df.locale = Locale(identifier: "en_US_POSIX")
        df.timeZone = TimeZone(identifier: "Europe/Madrid") ?? .current
        let isoOut = DateFormatter()
        isoOut.locale = Locale(identifier: "en_US_POSIX")
        isoOut.dateFormat = "yyyy-MM-dd"

        for fmt in euroFormats {
            df.dateFormat = fmt
            if let dt = df.date(from: trimmed) {
                return (dt, isoOut.string(from: dt))
            }
        }

        return nil
    }

    /// Parsea un texto CSV de Trade Republic de forma pura (sin depender de SwiftData).
    public static func parse(csvText: String) throws -> CSVParseResult {
        let rows = parseCSVRows(csvText)
        guard rows.count >= 2 else { throw CSVImportError.archivoVacio }

        let headers = rows[0].map { $0.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() }
        var colIndex: [String: Int] = [:]
        for (idx, h) in headers.enumerated() {
            colIndex[h] = idx
        }

        guard colIndex["date"] != nil, (colIndex["type"] != nil || colIndex["category"] != nil) else {
            throw CSVImportError.columnasFaltantes
        }

        func field(_ row: [String], _ name: String) -> String {
            guard let idx = colIndex[name], idx < row.count else { return "" }
            return row[idx].trimmingCharacters(in: .whitespacesAndNewlines)
        }

        var parsed: [ParsedCSVTransaction] = []
        var seenHashes: Set<String> = []
        var ignoredCount = 0
        var internalDups = 0
        var investmentSymbols: Set<String> = []

        for rowIdx in 1..<rows.count {
            let row = rows[rowIdx]
            let txId = field(row, "transaction_id")
            let dateRaw = field(row, "date")
            let category = field(row, "category").uppercased()
            let rawType = field(row, "type").uppercased()
            let status = field(row, "status").uppercased()

            if (!status.isEmpty && ignoredStatuses.contains(status))
                || alwaysIgnoredTypes.contains(rawType)
                || alwaysIgnoredTypes.contains(category) {
                ignoredCount += 1
                continue
            }

            let rawAmount = parseNumber(field(row, "amount"))
            let rawFee = parseNumber(field(row, "fee"))
            let rawTax = parseNumber(field(row, "tax"))
            let rawShares = parseNumber(field(row, "shares"))
            let rawPrice = parseNumber(field(row, "price"))
            let symbol = field(row, "symbol").uppercased()
            let rawAssetClass = field(row, "asset_class").uppercased()
            let assetClass = rawAssetClass.isEmpty
                ? (rawType == "INTEREST_PAYMENT" ? "CASH" : "OTHER")
                : rawAssetClass

            let resolvedType: TipoTransaccion
            if category == "TRADING" && rawType == "BUY" {
                resolvedType = .buy
            } else if category == "TRADING" && rawType == "SELL" {
                resolvedType = .sell
            } else if rawType == "DIVIDEND" {
                resolvedType = .dividend
            } else if rawType == "INTEREST_PAYMENT" {
                resolvedType = .interestPayment
            } else if rawType == "BENEFITS_SAVEBACK" {
                resolvedType = .benefitsSaveback
            } else if rawType == "STOCKPERK" {
                resolvedType = .stockperk
            } else if !symbol.isEmpty && abs(rawShares) > 0
                        && (investmentAssetClasses.contains(assetClass) || category == "TRADING" || category == "CRYPTO") {
                // Transferencias de activos (ej. BTC entrante desde exchange externo con amount vacío)
                let isOut = rawShares < 0
                    || rawType.contains("OUT")
                    || rawType.contains("WITHDRAW")
                    || rawType.contains("SEND")
                resolvedType = isOut ? .transferOut : .transferIn
            } else {
                ignoredCount += 1
                continue
            }

            guard let dateInfo = parseDate(dateRaw) else {
                ignoredCount += 1
                continue
            }

            let nameField = field(row, "name")
            let name = !nameField.isEmpty
                ? nameField
                : (resolvedType == .interestPayment ? "Intereses de liquidez" : (symbol.isEmpty ? "Activo" : symbol))
            let currencyField = field(row, "currency").uppercased()
            let currency = currencyField.isEmpty ? "EUR" : currencyField

            let baseHash: String
            if !txId.isEmpty {
                baseHash = "id:\(txId)"
            } else {
                let amtStr = String(format: "%.4f", rawAmount)
                let shStr = String(format: "%.8f", rawShares)
                baseHash = "cmp:\(dateRaw)|\(resolvedType.rawValue)|\(symbol)|\(amtStr)|\(shStr)"
            }

            if seenHashes.contains(baseHash) {
                internalDups += 1
                continue
            }
            seenHashes.insert(baseHash)

            if !symbol.isEmpty && resolvedType != .interestPayment {
                investmentSymbols.insert(symbol)
            }

            parsed.append(
                ParsedCSVTransaction(
                    baseHash: baseHash,
                    transactionIdOriginal: txId.isEmpty ? nil : txId,
                    fecha: dateInfo.date,
                    fechaISO: dateInfo.isoDate,
                    tipo: resolvedType,
                    claseActivo: assetClass,
                    simbolo: symbol,
                    nombre: name,
                    shares: abs(rawShares),
                    price: abs(rawPrice),
                    amount: abs(rawAmount),
                    fee: abs(rawFee),
                    tax: abs(rawTax),
                    moneda: currency
                )
            )
        }

        return CSVParseResult(
            transacciones: parsed,
            totalFilasLeidas: rows.count - 1,
            filasIgnoradas: ignoredCount,
            duplicadosInternos: internalDups,
            simbolosInversionUnicos: investmentSymbols.sorted()
        )
    }

    /// Importa un archivo CSV en el `PortfolioDatabase` local asociado al perfil activo,
    /// evitando duplicados y devolviendo los ISINs/símbolos que todavía no tienen un `ActivoMapeo` válido.
    public static func importIntoDatabase(
        csvText: String,
        perfilID: UUID,
        database: inout PortfolioDatabase
    ) throws -> CSVImportSummary {
        let parseResult = try parse(csvText: csvText)

        let existingHashes = Set(
            database.transacciones
                .filter { $0.perfilID == perfilID }
                .map { $0.hashUnico }
        )

        var inserted = 0
        var duplicated = parseResult.duplicadosInternos
        var namesBySymbol: [String: String] = [:]

        for item in parseResult.transacciones {
            if !item.simbolo.isEmpty && namesBySymbol[item.simbolo] == nil {
                namesBySymbol[item.simbolo] = item.nombre
            }

            let scopedHash = "\(perfilID.uuidString)|\(item.baseHash)"
            if existingHashes.contains(scopedHash) {
                duplicated += 1
                continue
            }

            let tx = Transaccion(
                hashUnico: scopedHash,
                perfilID: perfilID,
                transactionIdOriginal: item.transactionIdOriginal,
                fecha: item.fecha,
                fechaISO: item.fechaISO,
                tipo: item.tipo,
                claseActivo: item.claseActivo,
                simbolo: item.simbolo,
                nombre: item.nombre,
                shares: item.shares,
                price: item.price,
                amount: item.amount,
                fee: item.fee,
                tax: item.tax,
                moneda: item.moneda
            )
            database.transacciones.append(tx)
            inserted += 1
        }

        let validMappedSymbols = Set(
            database.mapeos
                .filter { !$0.tickerYahoo.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
                .map { $0.simbolo.uppercased() }
        )

        let unresolved = parseResult.simbolosInversionUnicos.filter { !validMappedSymbols.contains($0) }

        return CSVImportSummary(
            insertadas: inserted,
            duplicadas: duplicated,
            ignoradas: parseResult.filasIgnoradas,
            simbolosSinMapeo: unresolved,
            nombresPorSimbolo: namesBySymbol
        )
    }
}
