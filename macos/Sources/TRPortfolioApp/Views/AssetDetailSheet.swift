import Charts
import SwiftUI
import TRPortfolioCore

/// Hoja modal nativa con diseño translúcido de macOS que muestra el detalle completo de un activo:
/// KPIs, gráfico individual en Swift Charts (1D..Todo) con línea horizontal punteada del precio medio
/// de compra, e historial completo de movimientos (compras, ventas, splits, dividendos y Saveback).
struct AssetDetailSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    @Environment(PortfolioCoordinator.self) private var coordinator

    let perfil: Perfil
    let position: PosicionAgregada

    @ViewState private var range: HeroChartRange = .oneYear
    @ViewState private var hoveredIdx: Int?
    @ViewState private var newAlertCondition: CondicionAlertaPrecio = .porDebajo
    @ViewState private var newAlertPriceText: String = ""
    @ViewState private var alertError: String?

    private var privacy: Bool { coordinator.privacyMode }

    private var mapeo: ActivoMapeo? {
        coordinator.mapeo(para: position.simbolo)
    }

    private var priceSeries: AssetPriceSeries {
        AssetDetailEngine.computePriceSeries(mapeo: mapeo, range: range)
    }

    private var movements: [AssetMovementRow] {
        coordinator.movimientosDeActivo(perfil: perfil, simbolo: position.simbolo)
    }

    private var isPositiveTrend: Bool {
        if let d = priceSeries.deltaEur { return d >= 0 }
        return (position.rentabilidadEur ?? 0) >= 0
    }

    private var trendColor: Color {
        isPositiveTrend ? TRTheme.positive(colorScheme) : TRTheme.negative(colorScheme)
    }

    private var yDomain: ClosedRange<Double> {
        var vals = priceSeries.points.map(\.priceEUR)
        if position.precioMedioCompra > 0 {
            vals.append(position.precioMedioCompra)
        }
        let minV = vals.min() ?? 0
        let maxV = vals.max() ?? 100
        let span = maxV - minV
        let pad = span > 0 ? span * 0.14 : max(1.0, abs(maxV) * 0.05)
        let lo = max(0, minV - pad)
        let hi = maxV + pad
        return lo < hi ? (lo...hi) : (lo...(lo + 10))
    }

    var body: some View {
        let series = priceSeries
        let movs = movements

        VStack(spacing: 0) {
            // Cabecera superior
            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(position.nombre)
                        .font(.title2.bold())
                        .lineLimit(2)

                    HStack(spacing: 6) {
                        Text(position.tickerYahoo.isEmpty ? position.simbolo : "\(position.simbolo) · \(position.tickerYahoo)")
                            .font(.caption.monospaced())
                            .foregroundStyle(.secondary)

                        TRBadgePill(text: position.claseActivo, color: .secondary)

                        if let fx = position.conversionDivisaEtiqueta {
                            TRBadgePill(text: fx, color: .blue)
                        }
                        if position.factorSplitCombinado != 1 {
                            TRBadgePill(text: "Split \(Int(position.factorSplitCombinado)):1", color: .orange)
                        }
                        if position.costeAjustadoManual {
                            TRBadgePill(text: "Coste ajustado", color: .purple)
                        }
                    }
                }

                Spacer()

                Button {
                    dismiss()
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.title2)
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
                .keyboardShortcut(.cancelAction)
            }
            .padding(.horizontal, 22)
            .padding(.top, 20)
            .padding(.bottom, 14)

            Divider().opacity(TRTheme.subtleDividerOpacity)

            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    // Tira de KPIs del activo
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 145), spacing: 12)], spacing: 12) {
                        miniKPI(
                            title: "Títulos",
                            value: TRFormatters.formatShares(position.participaciones),
                            sub: "Peso: \(TRFormatters.formatPercent(position.pesoCarteraPct))"
                        )
                        miniKPI(
                            title: "Precio medio",
                            value: TRFormatters.formatEUR(position.precioMedioCompra),
                            sub: "Invertido: \(TRFormatters.formatEUR(position.capitalInvertido, privacy: privacy))"
                        )
                        miniKPI(
                            title: "Valor actual",
                            value: position.valorActual.map { TRFormatters.formatEUR($0, privacy: privacy) } ?? "—",
                            sub: "Precio: \(position.precioActual.map { TRFormatters.formatEUR($0) } ?? "—")"
                        )
                        let pnlCol: Color = (position.rentabilidadEur ?? 0) >= 0
                            ? TRTheme.positive(colorScheme)
                            : TRTheme.negative(colorScheme)
                        miniKPI(
                            title: "Rentabilidad",
                            value: position.rentabilidadEur.map { TRFormatters.formatSignedEUR($0, privacy: privacy) } ?? "—",
                            valueColor: position.rentabilidadEur != nil ? pnlCol : .primary,
                            sub: position.rentabilidadPct.map { TRFormatters.formatPercent($0, signed: true) } ?? "—"
                        )
                    }

                    // Gráfico individual del activo en Swift Charts
                    VStack(alignment: .leading, spacing: 12) {
                        HStack(alignment: .firstTextBaseline) {
                            Text("Evolución del precio")
                                .font(.headline)
                            Spacer()
                            if series.hasHistory, let dEur = series.deltaEur {
                                let dPct = series.deltaPct.map { " (\(TRFormatters.formatPercent($0, signed: true)))" } ?? ""
                                Text("\(TRFormatters.formatSignedEUR(dEur))\(dPct) · \(range.descripcion)")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(trendColor)
                                    .monospacedDigit()
                            }
                        }

                        if !series.hasHistory || series.points.isEmpty {
                            Text(series.note)
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                                .frame(maxWidth: .infinity)
                                .frame(height: 185)
                        } else {
                            let maxIdx = max(1, series.points.count - 1)
                            ZStack(alignment: .topLeading) {
                                Chart {
                                    // Línea horizontal punteada con el precio medio de compra del usuario
                                    if position.precioMedioCompra > 0 {
                                        RuleMark(y: .value("Precio medio", position.precioMedioCompra))
                                            .foregroundStyle(Color.orange.opacity(0.65))
                                            .lineStyle(StrokeStyle(lineWidth: 1.2, dash: [5, 4]))
                                            .annotation(position: .top, alignment: .trailing) {
                                                Text("P. medio \(TRFormatters.formatEUR(position.precioMedioCompra))")
                                                    .font(.caption2.weight(.semibold))
                                                    .foregroundStyle(.orange)
                                                    .padding(.horizontal, 6)
                                                    .padding(.vertical, 2)
                                                    .background(.thinMaterial, in: Capsule())
                                            }
                                    }

                                    ForEach(series.points) { pt in
                                        LineMark(
                                            x: .value("Índice", pt.index),
                                            y: .value("Precio", pt.priceEUR)
                                        )
                                        .foregroundStyle(trendColor)
                                        .lineStyle(StrokeStyle(lineWidth: 2.2, lineCap: .round, lineJoin: .round))

                                        AreaMark(
                                            x: .value("Índice", pt.index),
                                            yStart: .value("Base", yDomain.lowerBound),
                                            yEnd: .value("Precio", pt.priceEUR)
                                        )
                                        .foregroundStyle(
                                            LinearGradient(
                                                colors: [trendColor.opacity(0.14), .clear],
                                                startPoint: .top,
                                                endPoint: .bottom
                                            )
                                        )
                                    }

                                    if let idx = hoveredIdx, series.points.indices.contains(idx) {
                                        let hp = series.points[idx]
                                        RuleMark(x: .value("Hover", hp.index))
                                            .foregroundStyle(Color.primary.opacity(0.22))
                                            .lineStyle(StrokeStyle(lineWidth: 1))
                                        PointMark(
                                            x: .value("Hover", hp.index),
                                            y: .value("PrecioHover", hp.priceEUR)
                                        )
                                        .symbolSize(44)
                                        .foregroundStyle(trendColor)
                                    }
                                }
                                .chartXScale(domain: 0...maxIdx)
                                .chartYScale(domain: yDomain)
                                .chartXAxis(.hidden)
                                .chartYAxis(.hidden)
                                .chartOverlay { proxy in
                                    GeometryReader { geo in
                                        Rectangle()
                                            .fill(.clear)
                                            .contentShape(Rectangle())
                                            .onContinuousHover { phase in
                                                switch phase {
                                                case .active(let loc):
                                                    guard let frame = proxy.plotFrame else { return }
                                                    let xPos = loc.x - geo[frame].origin.x
                                                    if let raw: Double = proxy.value(atX: xPos) {
                                                        hoveredIdx = min(max(0, Int(raw.rounded())), series.points.count - 1)
                                                    }
                                                case .ended:
                                                    hoveredIdx = nil
                                                }
                                            }
                                    }
                                }
                                .frame(height: 195)

                                if let idx = hoveredIdx, series.points.indices.contains(idx) {
                                    let hp = series.points[idx]
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(hp.tooltipLabel)
                                            .font(.caption2.weight(.semibold))
                                            .foregroundStyle(.secondary)
                                        Text(TRFormatters.formatEUR(hp.priceEUR))
                                            .font(.caption.bold())
                                            .monospacedDigit()
                                    }
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 6)
                                    .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 8))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 8)
                                            .strokeBorder(Color.primary.opacity(0.1), lineWidth: 1)
                                    )
                                    .padding(6)
                                    .allowsHitTesting(false)
                                }
                            }
                        }

                        // Selectores de rango 1D..Todo
                        HStack {
                            HStack(spacing: 4) {
                                ForEach(HeroChartRange.allCases) { item in
                                    let active = range == item
                                    Button {
                                        hoveredIdx = nil
                                        range = item
                                    } label: {
                                        Text(item.pillLabel)
                                            .font(.caption.weight(.semibold))
                                            .padding(.horizontal, 10)
                                            .padding(.vertical, 4)
                                            .background(active ? Color.primary : Color.clear, in: Capsule())
                                            .foregroundStyle(active ? Color(nsColor: .windowBackgroundColor) : .secondary)
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                            Spacer()
                            Text(series.note)
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                                .monospacedDigit()
                        }
                    }
                    .padding(16)
                    .trCard(cornerRadius: 14)

                    // Clasificación de tipo de activo y alertas locales de precio (v1.3.0)
                    assetTypeAndAlertsSection

                    // Historial de movimientos del activo
                    VStack(spacing: 0) {
                        HStack {
                            Text("Historial de movimientos (\(movs.count))")
                                .font(.headline)
                            Spacer()
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 12)

                        Divider().opacity(TRTheme.subtleDividerOpacity)

                        if movs.isEmpty {
                            Text("Sin movimientos registrados.")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                                .padding(24)
                        } else {
                            HStack(spacing: 10) {
                                Text("FECHA").frame(width: 84, alignment: .leading)
                                Text("TIPO").frame(width: 112, alignment: .leading)
                                Text("TÍTULOS").frame(maxWidth: .infinity, alignment: .trailing)
                                Text("PRECIO").frame(width: 96, alignment: .trailing)
                                Text("IMPORTE").frame(width: 106, alignment: .trailing)
                            }
                            .font(.caption2.weight(.semibold))
                            .tracking(0.4)
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 8)
                            .background(Color.primary.opacity(0.025))

                            Divider().opacity(TRTheme.subtleDividerOpacity)

                            LazyVStack(spacing: 0) {
                                ForEach(Array(movs.enumerated()), id: \.element.id) { idx, row in
                                    HStack(spacing: 10) {
                                        Text(TRFormatters.formatISODateToES(row.fechaISO))
                                            .font(.caption)
                                            .monospacedDigit()
                                            .frame(width: 84, alignment: .leading)

                                        TRBadgePill(text: row.tipo.etiqueta, color: badgeColor(for: row.tipo))
                                            .frame(width: 112, alignment: .leading)

                                        VStack(alignment: .trailing, spacing: 1) {
                                            if row.tipo.afectaParticipaciones {
                                                let prefix = row.sharesAplicadas > 0 ? "+" : ""
                                                Text("\(prefix)\(TRFormatters.formatShares(row.sharesAplicadas))")
                                                    .font(.caption.weight(.semibold))
                                                    .monospacedDigit()
                                                if row.splitFactor != 1 {
                                                    Text("CSV: \(TRFormatters.formatShares(row.sharesOriginal)) ×\(Int(row.splitFactor))")
                                                        .font(.caption2)
                                                        .foregroundStyle(.orange)
                                                        .monospacedDigit()
                                                }
                                            } else {
                                                Text("—").foregroundStyle(.secondary)
                                            }
                                        }
                                        .frame(maxWidth: .infinity, alignment: .trailing)

                                        Text(row.precioUnitario > 0 ? TRFormatters.formatEUR(row.precioUnitario) : "—")
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                            .monospacedDigit()
                                            .frame(width: 96, alignment: .trailing)

                                        VStack(alignment: .trailing, spacing: 1) {
                                            Text(TRFormatters.formatEUR(row.importeEur, privacy: privacy))
                                                .font(.caption.weight(.semibold))
                                                .monospacedDigit()
                                            if row.comisionEur > 0 {
                                                Text("Com: \(TRFormatters.formatEUR(row.comisionEur, privacy: privacy))")
                                                    .font(.caption2)
                                                    .foregroundStyle(.secondary)
                                                    .monospacedDigit()
                                            }
                                        }
                                        .frame(width: 106, alignment: .trailing)
                                    }
                                    .padding(.horizontal, 16)
                                    .padding(.vertical, 9)

                                    if idx < movs.count - 1 {
                                        Divider()
                                            .opacity(TRTheme.subtleDividerOpacity)
                                            .padding(.horizontal, 14)
                                    }
                                }
                            }
                        }
                    }
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .trCard(cornerRadius: 14)
                }
                .padding(22)
            }
        }
        .frame(minWidth: 740, idealWidth: 800, minHeight: 620, idealHeight: 690)
        .background(.ultraThinMaterial)
    }

    private var assetTypeAndAlertsSection: some View {
        let currentType = coordinator.tipoExposicion(para: position)
        let alerts = coordinator.alertasPrecio(para: position.simbolo)

        return HStack(alignment: .top, spacing: 14) {
            // Clasificación editable para el desglose de Exposición en Resumen
            VStack(alignment: .leading, spacing: 8) {
                Text("Tipo de activo (Exposición)")
                    .font(.subheadline.weight(.semibold))
                Text("Clasificación usada en el panel de exposición de Resumen.")
                    .font(.caption2)
                    .foregroundStyle(.secondary)

                Picker("Categoría", selection: Binding(
                    get: { currentType },
                    set: { newType in
                        coordinator.guardarClasificacionActivo(simbolo: position.simbolo, tipo: newType)
                    }
                )) {
                    ForEach(TipoActivoExposicion.allCases) { tipo in
                        Text(tipo.titulo).tag(tipo)
                    }
                }
                .labelsHidden()
                .pickerStyle(.menu)
            }
            .frame(width: 230, alignment: .leading)
            .padding(14)
            .trCard(cornerRadius: 12, thin: true)

            // Alertas locales de precio para este activo
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Label("Alertas de precio", systemImage: "bell")
                        .font(.subheadline.weight(.semibold))
                    Spacer()
                    Text("Notificación local al actualizar precios")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }

                HStack(spacing: 8) {
                    Picker("Condición", selection: $newAlertCondition) {
                        ForEach(CondicionAlertaPrecio.allCases) { cond in
                            Text(cond.etiqueta).tag(cond)
                        }
                    }
                    .labelsHidden()
                    .frame(width: 155)

                    TextField("Precio (€)", text: $newAlertPriceText)
                        .textFieldStyle(.roundedBorder)
                        .monospacedDigit()
                        .frame(width: 96)

                    Button("Añadir") {
                        let parsed = CSVImporter.parseNumber(newAlertPriceText)
                        guard parsed.isFinite, parsed > 0 else {
                            alertError = "Introduce un precio objetivo válido (> 0 €)."
                            return
                        }
                        alertError = nil
                        newAlertPriceText = ""
                        Task {
                            await coordinator.agregarAlertaPrecio(
                                simbolo: position.simbolo,
                                nombreActivo: position.nombre,
                                condicion: newAlertCondition,
                                precioObjetivoEur: parsed
                            )
                        }
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.small)
                }

                if let alertError {
                    Text(alertError)
                        .font(.caption2)
                        .foregroundStyle(.red)
                }

                if alerts.isEmpty {
                    Text("Sin alertas configuradas para este activo.")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                } else {
                    VStack(spacing: 5) {
                        ForEach(alerts) { alert in
                            HStack(spacing: 8) {
                                Text("\(alert.condicion.simboloCorto) \(TRFormatters.formatEUR(alert.precioObjetivoEur))")
                                    .font(.caption.weight(.semibold))
                                    .monospacedDigit()
                                if alert.disparada {
                                    TRBadgePill(text: "Disparada", color: .orange)
                                    Button("Re-armar") {
                                        coordinator.rearmarAlertaPrecio(id: alert.id)
                                    }
                                    .buttonStyle(.link)
                                    .font(.caption2)
                                } else {
                                    TRBadgePill(text: alert.activa ? "Activa" : "Pausada", color: alert.activa ? TRTheme.positive(colorScheme) : .secondary)
                                }
                                Spacer()
                                Button {
                                    coordinator.eliminarAlertaPrecio(id: alert.id)
                                } label: {
                                    Image(systemName: "trash")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                .buttonStyle(.plain)
                                .help("Eliminar alerta")
                            }
                            .padding(.horizontal, 8)
                            .padding(.vertical, 5)
                            .background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 7))
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(14)
            .trCard(cornerRadius: 12, thin: true)
        }
    }

    private func miniKPI(title: String, value: String, valueColor: Color = .primary, sub: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.headline.bold())
                .foregroundStyle(valueColor)
                .monospacedDigit()
            Text(sub)
                .font(.caption2)
                .foregroundStyle(.secondary)
                .monospacedDigit()
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .trCard(cornerRadius: 12, thin: true)
    }

    private func badgeColor(for tipo: TipoTransaccion) -> Color {
        switch tipo {
        case .buy: return TRTheme.positive(colorScheme)
        case .sell: return TRTheme.negative(colorScheme)
        case .dividend, .interestPayment: return .blue
        case .benefitsSaveback, .stockperk: return .purple
        case .transferIn, .transferOut: return .orange
        }
    }
}
