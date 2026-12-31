import Foundation

/// Entrada ligera de transacción para cálculos puros del motor financiero (independiente de SwiftData).
public struct TxSnapshot: Sendable {
    public let fechaISO: String
    public let fecha: Date
    public let tipo: TipoTransaccion
    public let claseActivo: String
    public let simbolo: String
    public let nombre: String
    public let shares: Double
    public let price: Double
    public let amount: Double
    public let fee: Double
    public let tax: Double

    public init(
        fechaISO: String,
        fecha: Date,
        tipo: TipoTransaccion,
        claseActivo: String = "OTHER",
        simbolo: String,
        nombre: String,
        shares: Double,
        price: Double,
        amount: Double,
        fee: Double,
        tax: Double = 0
    ) {
        self.fechaISO = fechaISO
        self.fecha = fecha
        self.tipo = tipo
        self.claseActivo = claseActivo
        self.simbolo = simbolo.uppercased()
        self.nombre = nombre
        self.shares = abs(shares)
        self.price = abs(price)
        self.amount = abs(amount)
        self.fee = abs(fee)
        self.tax = abs(tax)
    }

    public init(from tx: Transaccion) {
        self.init(
            fechaISO: tx.fechaISO,
            fecha: tx.fecha,
            tipo: tx.tipo,
            claseActivo: tx.claseActivo,
            simbolo: tx.simbolo,
            nombre: tx.nombre,
            shares: tx.shares,
            price: tx.price,
            amount: tx.amount,
            fee: tx.fee,
            tax: tx.tax
        )
    }
}

/// Posición agregada calculada con criterio FIFO, splits y valoración actual en EUR.
public struct PosicionAgregada: Identifiable, Sendable {
    public var id: String { simbolo }
    public let simbolo: String
    public let nombre: String
    public let tickerYahoo: String
    public let claseActivo: String
    public let participaciones: Double
    public let precioMedioCompra: Double
    public let capitalInvertido: Double
    public let comisiones: Double
    public let precioActual: Double?
    public let fechaCierre: String?
    public let divisaOriginal: String
    public let tasaCambioAplicada: Double?
    public let valorActual: Double?
    public let rentabilidadEur: Double?
    public let rentabilidadPct: Double?
    public let pesoCarteraPct: Double
    public let factorSplitCombinado: Double
    public let costeAjustadoManual: Bool
    public let costeOriginalSinAjuste: Double
    public let tieneTransferenciaSinImporte: Bool

    public var conversionDivisaEtiqueta: String? {
        let orig = divisaOriginal.uppercased()
        guard !orig.isEmpty, orig != "EUR" else { return nil }
        return "\(orig)→EUR"
    }
}

/// Columnas ordenables en la vista de Posiciones agregadas.
public enum PositionSortColumn: String, CaseIterable, Identifiable, Sendable {
    case activo
    case participaciones
    case precioActual
    case capitalInvertido
    case valorActual
    case rentabilidad

    public var id: String { rawValue }

    public var titulo: String { titulo(lang: .es) }

    public func titulo(lang: ResolvedLanguage) -> String {
        switch self {
        case .activo: return L10n.tr(.colAsset, lang: lang)
        case .participaciones: return L10n.tr(.colSharesAvg, lang: lang)
        case .precioActual: return L10n.tr(.colCurrentPrice, lang: lang)
        case .capitalInvertido: return L10n.tr(.colInvested, lang: lang)
        case .valorActual: return L10n.tr(.colCurrentValue, lang: lang)
        case .rentabilidad: return L10n.tr(.colReturn, lang: lang)
        }
    }

    /// Dirección por defecto al seleccionar una columna nueva: ascendente para Activo, descendente para numéricas.
    public var defaultAscending: Bool {
        self == .activo
    }
}

/// Ordena una lista de posiciones manteniendo siempre los valores `nil` al final.
public extension PortfolioEngine {
    static func ordenarPosiciones(
        _ posiciones: [PosicionAgregada],
        por columna: PositionSortColumn,
        ascendente: Bool
    ) -> [PosicionAgregada] {
        func compareOptional(_ lhs: Double?, _ rhs: Double?) -> Bool {
            switch (lhs, rhs) {
            case (nil, nil): return false
            case (nil, _): return false // nil siempre al final
            case (_, nil): return true
            case let (a?, b?):
                return ascendente ? (a < b) : (a > b)
            }
        }

        return posiciones.sorted { lhs, rhs in
            switch columna {
            case .activo:
                let cmp = lhs.nombre.localizedCaseInsensitiveCompare(rhs.nombre)
                if cmp == .orderedSame { return lhs.simbolo < rhs.simbolo }
                return ascendente ? (cmp == .orderedAscending) : (cmp == .orderedDescending)
            case .participaciones:
                if lhs.participaciones == rhs.participaciones { return lhs.nombre < rhs.nombre }
                return ascendente ? (lhs.participaciones < rhs.participaciones) : (lhs.participaciones > rhs.participaciones)
            case .precioActual:
                if lhs.precioActual == rhs.precioActual { return lhs.nombre < rhs.nombre }
                return compareOptional(lhs.precioActual, rhs.precioActual)
            case .capitalInvertido:
                if lhs.capitalInvertido == rhs.capitalInvertido { return lhs.nombre < rhs.nombre }
                return ascendente ? (lhs.capitalInvertido < rhs.capitalInvertido) : (lhs.capitalInvertido > rhs.capitalInvertido)
            case .valorActual:
                let a = lhs.valorActual
                let b = rhs.valorActual
                if a == b { return lhs.capitalInvertido > rhs.capitalInvertido }
                return compareOptional(a, b)
            case .rentabilidad:
                if lhs.rentabilidadEur == rhs.rentabilidadEur { return lhs.nombre < rhs.nombre }
                return compareOptional(lhs.rentabilidadEur, rhs.rentabilidadEur)
            }
        }
    }
}

/// Resumen agregado de cartera para la vista principal.
public struct ResumenCartera: Sendable {
    public let posiciones: [PosicionAgregada]
    public let capitalInvertidoTotal: Double
    public let valorActualTotal: Double?
    public let rentabilidadNoRealizadaEur: Double?
    public let rentabilidadNoRealizadaPct: Double?
    public let comisionesTotales: Double
    public let dividendosTotales: Double
    public let dividendosYTD: Double
    public let interesesTotales: Double
    public let activosConPrecio: Int
    public let totalOperaciones: Int
    public let numeroCompras: Int
    public let xirr: XIRRResult
    public let twr: TWRResult
    public let drawdown: DrawdownMetrics
}

/// Motor financiero base: aplicación de splits (sin mutar datos originales), FIFO y valoración.
public enum PortfolioEngine {
    private static let eps = 1e-8

    /// Calcula el factor multiplicador combinado de todos los splits posteriores a la operación.
    public static func splitFactorAplicable(
        fechaOperacionISO: String,
        tipo: TipoTransaccion,
        splits: [SplitEvento]
    ) -> Double {
        guard tipo.afectaParticipaciones, !splits.isEmpty else { return 1.0 }
        var factor = 1.0
        for split in splits {
            if split.factor.isFinite && split.factor > 0 && split.factor != 1 && fechaOperacionISO < split.fecha {
                factor *= split.factor
            }
        }
        return factor
    }

    /// Información de mercado resumida para valorar un símbolo en `PortfolioEngine`.
    public struct MapeoValoracion: Sendable {
        public let ticker: String
        public let precio: Double?
        public let fechaCierre: String?
        public let divisaOriginal: String
        public let tasaCambioAplicada: Double?
        public let splits: [SplitEvento]
        public let historicoDiario: [String: Double]

        public init(
            ticker: String,
            precio: Double?,
            fechaCierre: String?,
            divisaOriginal: String = "EUR",
            tasaCambioAplicada: Double? = nil,
            splits: [SplitEvento] = [],
            historicoDiario: [String: Double] = [:]
        ) {
            self.ticker = ticker
            self.precio = precio
            self.fechaCierre = fechaCierre
            self.divisaOriginal = divisaOriginal
            self.tasaCambioAplicada = tasaCambioAplicada
            self.splits = splits
            self.historicoDiario = historicoDiario
        }
    }

    /// Normaliza las transacciones antes de cualquier cálculo financiero (posiciones, FIFO, XIRR, TWR, series temporales):
    /// 1. Neutraliza pares compensatorios `TRANSFER_OUT` + `TRANSFER_IN` del mismo activo en la misma fecha con `amount == 0`
    ///    y participaciones idénticas (ej. migraciones internas de custodia / cambio de IBAN en Trade Republic),
    ///    evitando alterar fechas FIFO o costes históricos.
    /// 2. Detecta y evita el doble conteo de acciones gratuitas de splits (`amount == 0 && price == 0`, tipo `TRANSFER_IN`)
    ///    entregadas físicamente en el CSV dentro de la ventana de liquidación `[-14d, +90d]` de un split automático/manual
    ///    cuando su suma coincide con `participacionesPrevias * (factor - 1)` (ej. bonus/capitalización 3:1 de BYD).
    /// Las transferencias reales de activos externos (como BTC con `price > 0` o sin split equivalente) se conservan intactas.
    public static func normalizeTransactionsForCalculation(
        _ transacciones: [TxSnapshot],
        splitsBySymbol: [String: [SplitEvento]]
    ) -> [TxSnapshot] {
        guard !transacciones.isEmpty else { return [] }

        let df = DateFormatter()
        df.locale = Locale(identifier: "en_US_POSIX")
        df.timeZone = TimeZone(identifier: "UTC")
        df.dateFormat = "yyyy-MM-dd"

        func daysBetween(_ isoA: String, _ isoB: String) -> Int? {
            guard let dA = df.date(from: isoA), let dB = df.date(from: isoB) else { return nil }
            return Int((dB.timeIntervalSince(dA) / 86_400.0).rounded())
        }

        // Paso 1: Emparejar y cancelar traspasos internos compensatorios en el mismo día (amount == 0, mismas shares)
        var excludedIndices = Set<Int>()
        var zeroAmountInByKey: [String: [Int]] = [:]
        var zeroAmountOutByKey: [String: [Int]] = [:]

        for (idx, tx) in transacciones.enumerated() where tx.amount <= eps && tx.shares > eps {
            let key = "\(tx.simbolo)|\(tx.fechaISO)"
            if tx.tipo == .transferIn {
                zeroAmountInByKey[key, default: []].append(idx)
            } else if tx.tipo == .transferOut {
                zeroAmountOutByKey[key, default: []].append(idx)
            }
        }

        for (key, outIndices) in zeroAmountOutByKey {
            guard var inIndices = zeroAmountInByKey[key], !inIndices.isEmpty else { continue }
            for outIdx in outIndices {
                let outShares = transacciones[outIdx].shares
                if let matchPos = inIndices.firstIndex(where: { abs(transacciones[$0].shares - outShares) <= 1e-6 }) {
                    let inIdx = inIndices.remove(at: matchPos)
                    excludedIndices.insert(outIdx)
                    excludedIndices.insert(inIdx)
                }
            }
        }

        // Paso 2: Evitar doble conteo de splits ya entregados como TRANSFER_IN de coste cero (amount == 0 && price == 0)
        for (sym, rawSplits) in splitsBySymbol {
            let validSplits = rawSplits
                .filter { $0.factor.isFinite && $0.factor > 1.0 + 1e-6 }
                .sorted { $0.fecha < $1.fecha }
            guard !validSplits.isEmpty else { continue }

            for split in validSplits {
                // Participaciones acumuladas estrictamente antes de la fecha del split
                // (ya ajustadas por posibles splits anteriores al actual, pero sin aplicar este split todavía)
                let earlierSplits = validSplits.filter { $0.fecha < split.fecha }
                var preSplitShares = 0.0
                for (idx, tx) in transacciones.enumerated() where !excludedIndices.contains(idx) && tx.simbolo == sym {
                    guard tx.tipo.afectaParticipaciones, tx.fechaISO < split.fecha else { continue }
                    let priorFactor = splitFactorAplicable(
                        fechaOperacionISO: tx.fechaISO,
                        tipo: tx.tipo,
                        splits: earlierSplits
                    )
                    let adj = tx.shares * priorFactor
                    if tx.tipo.esEntradaParticipaciones {
                        preSplitShares += adj
                    } else {
                        preSplitShares = max(0, preSplitShares - adj)
                    }
                }

                guard preSplitShares > eps else { continue }
                let expectedBonusShares = preSplitShares * (split.factor - 1.0)

                // Buscar entregas físicas sin coste (amount == 0 && price == 0) dentro de [-14d, +90d] del split
                var candidateIndices: [Int] = []
                var deliveredBonusShares = 0.0
                for (idx, tx) in transacciones.enumerated() where !excludedIndices.contains(idx) && tx.simbolo == sym {
                    guard tx.tipo == .transferIn, tx.amount <= eps, tx.price <= eps, tx.shares > eps else { continue }
                    guard let deltaDays = daysBetween(split.fecha, tx.fechaISO),
                          deltaDays >= -14 && deltaDays <= 90 else { continue }
                    candidateIndices.append(idx)
                    deliveredBonusShares += tx.shares
                }

                guard !candidateIndices.isEmpty else { continue }
                let tolerance = max(1e-4, expectedBonusShares * 0.02)
                if abs(deliveredBonusShares - expectedBonusShares) <= tolerance {
                    for idx in candidateIndices {
                        excludedIndices.insert(idx)
                    }
                }
            }
        }

        if excludedIndices.isEmpty { return transacciones }
        return transacciones.enumerated().compactMap { excludedIndices.contains($0.offset) ? nil : $0.element }
    }

    /// Calcula las posiciones agregadas abiertas y KPIs principales de un perfil.
    public static func calcularResumen(
        transacciones: [TxSnapshot],
        mapeosPorSimbolo: [String: MapeoValoracion],
        ajustesPorSimbolo: [String: (modo: ModoAjusteCoste, importeEur: Double)] = [:],
        incluirPerksComoInvertido: Bool = false,
        referenceDate: Date = Date()
    ) -> ResumenCartera {
        let splitsBySymbol = mapeosPorSimbolo.mapValues(\.splits)
        let normalizedTxs = normalizeTransactionsForCalculation(transacciones, splitsBySymbol: splitsBySymbol)
        struct Lote {
            var shares: Double
            var cost: Double
        }
        struct Acum {
            var nombre: String
            var claseActivo: String
            var lotes: [Lote] = []
            var comisiones: Double = 0
            var splitFactorMax: Double = 1.0
            var costeAjustado: Bool = false
            var tieneTransferenciaSinImporte: Bool = false
            var shares: Double { lotes.reduce(0) { $0 + $1.shares } }
            var costBasis: Double { lotes.reduce(0) { $0 + $1.cost } }
        }

        let sorted = normalizedTxs.sorted { lhs, rhs in
            if lhs.fechaISO != rhs.fechaISO { return lhs.fechaISO < rhs.fechaISO }
            if lhs.tipo.esEntradaParticipaciones != rhs.tipo.esEntradaParticipaciones {
                return lhs.tipo.esEntradaParticipaciones
            }
            return lhs.fecha < rhs.fecha
        }

        // Precalcular total de participaciones en transferencias con amount == 0
        var emptyTransferShares: [String: Double] = [:]
        for tx in sorted where (tx.tipo == .buy || tx.tipo == .transferIn) && tx.amount == 0 && tx.shares > eps {
            let splits = mapeosPorSimbolo[tx.simbolo]?.splits ?? []
            let f = splitFactorAplicable(fechaOperacionISO: tx.fechaISO, tipo: tx.tipo, splits: splits)
            emptyTransferShares[tx.simbolo, default: 0] += tx.shares * f
        }

        var map: [String: Acum] = [:]
        var comisionesTotales = 0.0
        var dividendosTotales = 0.0
        var dividendosYTD = 0.0
        var interesesTotales = 0.0
        var numeroCompras = 0
        let currentYearPrefix = "\(Calendar(identifier: .gregorian).component(.year, from: referenceDate))-"

        for tx in sorted {
            comisionesTotales += tx.fee
            switch tx.tipo {
            case .dividend:
                dividendosTotales += tx.amount
                if tx.fechaISO.hasPrefix(currentYearPrefix) {
                    dividendosYTD += tx.amount
                }
                continue
            case .interestPayment:
                interesesTotales += tx.amount
                continue
            default:
                break
            }

            let sym = tx.simbolo
            var acc = map[sym] ?? Acum(nombre: tx.nombre, claseActivo: tx.claseActivo)
            if acc.nombre.isEmpty || acc.nombre == sym { acc.nombre = tx.nombre }
            acc.comisiones += tx.fee

            let splits = mapeosPorSimbolo[sym]?.splits ?? []
            let factor = splitFactorAplicable(fechaOperacionISO: tx.fechaISO, tipo: tx.tipo, splits: splits)
            if factor != 1 { acc.splitFactorMax = max(acc.splitFactorMax, factor) }

            let adjustedShares = tx.shares * factor

            if tx.tipo == .buy || tx.tipo == .transferIn {
                numeroCompras += 1
                let unitPrice = tx.price > 0
                    ? tx.price / factor
                    : (adjustedShares > eps ? tx.amount / adjustedShares : 0)
                let isEmptyTransfer = tx.amount == 0 && adjustedShares > eps
                if isEmptyTransfer {
                    acc.tieneTransferenciaSinImporte = true
                }
                let adj = ajustesPorSimbolo[sym]

                let effectiveCost: Double
                if isEmptyTransfer, let adj, adj.modo == .soloTransferencia {
                    let totalTr = emptyTransferShares[sym] ?? adjustedShares
                    let ratio = totalTr > eps ? adjustedShares / totalTr : 1
                    effectiveCost = adj.importeEur * ratio
                    acc.costeAjustado = true
                } else if isEmptyTransfer && unitPrice > 0 {
                    effectiveCost = adjustedShares * unitPrice
                } else {
                    effectiveCost = tx.amount
                }

                if adjustedShares > eps {
                    acc.lotes.append(Lote(shares: adjustedShares, cost: max(0, effectiveCost)))
                }
            } else if tx.tipo == .benefitsSaveback || tx.tipo == .stockperk {
                if adjustedShares > eps {
                    let perkCost = incluirPerksComoInvertido
                        ? (tx.amount > 0 ? tx.amount : adjustedShares * (tx.price / factor))
                        : 0
                    acc.lotes.append(Lote(shares: adjustedShares, cost: max(0, perkCost)))
                }
            } else if tx.tipo == .sell || tx.tipo == .transferOut {
                var remaining = min(adjustedShares, acc.shares)
                while remaining > eps && !acc.lotes.isEmpty {
                    if acc.lotes[0].shares <= remaining + eps {
                        remaining = max(0, remaining - acc.lotes[0].shares)
                        acc.lotes.removeFirst()
                    } else {
                        let ratio = remaining / acc.lotes[0].shares
                        acc.lotes[0].shares -= remaining
                        acc.lotes[0].cost -= acc.lotes[0].cost * ratio
                        remaining = 0
                    }
                }
            }

            map[sym] = acc
        }

        // Construir posiciones abiertas
        var prelim: [(sym: String, acc: Acum, invested: Double, price: Double?, mv: Double?, ticker: String, fechaCierre: String?, divisaOriginal: String, tasaCambio: Double?)] = []
        var totalValorActual = 0.0
        var totalInvertidoConPrecio = 0.0
        var totalInvertidoGlobal = 0.0
        var activosConPrecio = 0

        for (sym, rawAcc) in map {
            var acc = rawAcc
            let sh = acc.shares
            guard sh > eps else { continue }

            var invested = acc.costBasis
            if let adj = ajustesPorSimbolo[sym], adj.modo == .capitalTotal {
                invested = adj.importeEur
                acc.costeAjustado = true
            }
            totalInvertidoGlobal += invested

            let info = mapeosPorSimbolo[sym]
            let price = info?.precio
            let mv: Double?
            if let p = price, p.isFinite, p > 0 {
                let val = (sh * p * 100).rounded() / 100
                mv = val
                totalValorActual += val
                totalInvertidoConPrecio += invested
                activosConPrecio += 1
            } else {
                mv = nil
            }

            prelim.append((
                sym,
                acc,
                invested,
                price,
                mv,
                info?.ticker ?? "",
                info?.fechaCierre,
                info?.divisaOriginal ?? "EUR",
                info?.tasaCambioAplicada
            ))
        }

        let pesoBase = totalValorActual > eps ? totalValorActual : totalInvertidoGlobal

        let posiciones: [PosicionAgregada] = prelim.map { item in
            let sh = item.acc.shares
            let avg = sh > eps ? item.invested / sh : 0
            let pnlEur: Double? = item.mv.map { $0 - item.invested }
            let pnlPct: Double? = (pnlEur != nil && item.invested > eps)
                ? (pnlEur! / item.invested) * 100
                : nil
            let baseVal = item.mv ?? item.invested
            let peso = pesoBase > eps ? (baseVal / pesoBase) * 100 : 0

            return PosicionAgregada(
                simbolo: item.sym,
                nombre: item.acc.nombre,
                tickerYahoo: item.ticker,
                claseActivo: item.acc.claseActivo,
                participaciones: sh,
                precioMedioCompra: avg,
                capitalInvertido: item.invested,
                comisiones: item.acc.comisiones,
                precioActual: item.price,
                fechaCierre: item.fechaCierre,
                divisaOriginal: item.divisaOriginal,
                tasaCambioAplicada: item.tasaCambio,
                valorActual: item.mv,
                rentabilidadEur: pnlEur,
                rentabilidadPct: pnlPct,
                pesoCarteraPct: peso,
                factorSplitCombinado: item.acc.splitFactorMax,
                costeAjustadoManual: item.acc.costeAjustado,
                costeOriginalSinAjuste: item.acc.costBasis,
                tieneTransferenciaSinImporte: item.acc.tieneTransferenciaSinImporte
            )
        }
        .sorted { ($0.valorActual ?? $0.capitalInvertido) > ($1.valorActual ?? $1.capitalInvertido) }

        let valorTotalFinal: Double? = activosConPrecio > 0 ? totalValorActual : nil
        let pnlTotalEur: Double? = activosConPrecio > 0 ? (totalValorActual - totalInvertidoConPrecio) : nil
        let pnlTotalPct: Double? = (pnlTotalEur != nil && totalInvertidoConPrecio > eps)
            ? (pnlTotalEur! / totalInvertidoConPrecio) * 100
            : nil

        let xirr = XIRRCalculator.computePortfolioXIRR(
            transacciones: sorted,
            posiciones: posiciones,
            valorActualTotal: valorTotalFinal,
            mapeosPorSimbolo: mapeosPorSimbolo,
            ajustesPorSimbolo: ajustesPorSimbolo,
            incluirPerksComoInvertido: incluirPerksComoInvertido
        )

        let twr = TWRCalculator.computePortfolioTWR(
            transacciones: sorted,
            mapeosPorSimbolo: mapeosPorSimbolo,
            ajustesPorSimbolo: ajustesPorSimbolo,
            incluirPerksComoInvertido: incluirPerksComoInvertido
        )

        let drawdown = DrawdownEngine.computePortfolioDrawdown(
            transacciones: sorted,
            mapeosPorSimbolo: mapeosPorSimbolo,
            ajustesPorSimbolo: ajustesPorSimbolo,
            incluirPerksComoInvertido: incluirPerksComoInvertido
        )

        return ResumenCartera(
            posiciones: posiciones,
            capitalInvertidoTotal: totalInvertidoGlobal,
            valorActualTotal: valorTotalFinal,
            rentabilidadNoRealizadaEur: pnlTotalEur,
            rentabilidadNoRealizadaPct: pnlTotalPct,
            comisionesTotales: comisionesTotales,
            dividendosTotales: dividendosTotales,
            dividendosYTD: (dividendosYTD * 100.0).rounded() / 100.0,
            interesesTotales: interesesTotales,
            activosConPrecio: activosConPrecio,
            totalOperaciones: normalizedTxs.count,
            numeroCompras: numeroCompras,
            xirr: xirr,
            twr: twr,
            drawdown: drawdown
        )
    }
}
