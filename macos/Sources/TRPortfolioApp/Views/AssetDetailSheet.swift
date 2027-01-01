import Charts
import SwiftUI
import TRPortfolioCore

struct AssetDetailSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    @Environment(PortfolioCoordinator.self) private var coordinator
    @Environment(LocalizationManager.self) private var l10n

    let perfil: Perfil
    let position: PosicionAgregada

    @ViewState private var range: HeroChartRange = .oneYear
    @ViewState private var hoveredIdx: Int?
    @ViewState private var newAlertCondition: CondicionAlertaPrecio = .porDebajo
    @ViewState private var newAlertPriceText: String = ""
    @ViewState private var alertError: String?
    @ViewState private var noteText: String = ""
    @ViewState private var noteLoaded: Bool = false
    @ViewState private var showNoteSavedBadge: Bool = false
    @ViewState private var noteDebounceTask: Task<Void, Never>?
    @FocusState private var isNoteFocused: Bool

    private var privacy: Bool { coordinator.privacyMode }

    private var mapeo: ActivoMapeo? {
        coordinator.mapeo(para: position.simbolo)
    }

    private var priceSeries: AssetPriceSeries {
        AssetDetailEngine.computePriceSeries(mapeo: mapeo, range: range, lang: l10n.resolved)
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
                            TRBadgePill(text: l10n.t(.badgeSplitFmt, Int(position.factorSplitCombinado)), color: .orange)
                        }
                        if position.costeAjustadoManual {
                            TRBadgePill(text: l10n.t(.badgeCostAdjusted), color: .purple)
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
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 145), spacing: 12)], spacing: 12) {
                        miniKPI(
                            title: l10n.t(.detailShares),
                            value: l10n.shares(position.participaciones, privacy: privacy),
                            sub: l10n.t(.detailWeightFmt, l10n.pct(position.pesoCarteraPct))
                        )
                        miniKPI(
                            title: l10n.t(.detailAvgPrice),
                            value: l10n.eur(position.precioMedioCompra),
                            sub: l10n.t(.detailInvestedFmt, l10n.eur(position.capitalInvertido, privacy: privacy))
                        )
                        miniKPI(
                            title: l10n.t(.detailCurrentValue),
                            value: position.valorActual.map { l10n.eur($0, privacy: privacy) } ?? "—",
                            sub: l10n.t(.detailPriceFmt, position.precioActual.map { l10n.eur($0) } ?? "—")
                        )
                        let pnlCol: Color = (position.rentabilidadEur ?? 0) >= 0
                            ? TRTheme.positive(colorScheme)
                            : TRTheme.negative(colorScheme)
                        miniKPI(
                            title: l10n.t(.detailReturn),
                            value: position.rentabilidadEur.map { l10n.signedEur($0, privacy: privacy) } ?? "—",
                            valueColor: position.rentabilidadEur != nil ? pnlCol : .primary,
                            sub: position.rentabilidadPct.map { l10n.pct($0, signed: true) } ?? "—"
                        )
                    }

                    VStack(alignment: .leading, spacing: 12) {
                        HStack(alignment: .firstTextBaseline) {
                            Text(l10n.t(.detailPriceEvolution))
                                .font(.headline)
                            Spacer()
                            if series.hasHistory, let dEur = series.deltaEur {
                                let dPct = series.deltaPct.map { " (\(l10n.pct($0, signed: true)))" } ?? ""
                                Text("\(l10n.signedEur(dEur))\(dPct) · \(range.descripcion(lang: l10n.resolved))")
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
                                    if position.precioMedioCompra > 0 {
                                        RuleMark(y: .value("Avg", position.precioMedioCompra))
                                            .foregroundStyle(Color.orange.opacity(0.65))
                                            .lineStyle(StrokeStyle(lineWidth: 1.2, dash: [5, 4]))
                                            .annotation(position: .top, alignment: .trailing) {
                                                Text(l10n.t(.detailAvgPriceTagFmt, l10n.eur(position.precioMedioCompra)))
                                                    .font(.caption2.weight(.semibold))
                                                    .foregroundStyle(.orange)
                                                    .padding(.horizontal, 6)
                                                    .padding(.vertical, 2)
                                                    .background(.thinMaterial, in: Capsule())
                                            }
                                    }

                                    ForEach(series.points) { pt in
                                        LineMark(
                                            x: .value("Index", pt.index),
                                            y: .value("Price", pt.priceEUR)
                                        )
                                        .foregroundStyle(trendColor)
                                        .lineStyle(StrokeStyle(lineWidth: 2.2, lineCap: .round, lineJoin: .round))

                                        AreaMark(
                                            x: .value("Index", pt.index),
                                            yStart: .value("Base", yDomain.lowerBound),
                                            yEnd: .value("Price", pt.priceEUR)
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
                                            y: .value("HoverPrice", hp.priceEUR)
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
                                        Text(l10n.eur(hp.priceEUR))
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

                        HStack {
                            HStack(spacing: 4) {
                                ForEach(HeroChartRange.allCases) { item in
                                    let active = range == item
                                    Button {
                                        hoveredIdx = nil
                                        range = item
                                    } label: {
                                        Text(item.pillLabel(lang: l10n.resolved))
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

                    assetTypeAndAlertsSection

                    assetNotesSection

                    VStack(spacing: 0) {
                        HStack {
                            Text(l10n.t(.detailMovementsTitleFmt, movs.count))
                                .font(.headline)
                            Spacer()
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 12)

                        Divider().opacity(TRTheme.subtleDividerOpacity)

                        if movs.isEmpty {
                            Text(l10n.t(.detailNoMovements))
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                                .padding(24)
                        } else {
                            HStack(spacing: 10) {
                                Text(l10n.t(.detailColDate)).frame(width: 84, alignment: .leading)
                                Text(l10n.t(.detailColType)).frame(width: 112, alignment: .leading)
                                Text(l10n.t(.detailColShares)).frame(maxWidth: .infinity, alignment: .trailing)
                                Text(l10n.t(.detailColPrice)).frame(width: 96, alignment: .trailing)
                                Text(l10n.t(.detailColAmount)).frame(width: 106, alignment: .trailing)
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
                                        Text(l10n.date(row.fechaISO))
                                            .font(.caption)
                                            .monospacedDigit()
                                            .frame(width: 84, alignment: .leading)

                                        TRBadgePill(text: row.tipo.etiqueta(lang: l10n.resolved), color: badgeColor(for: row.tipo))
                                            .frame(width: 112, alignment: .leading)

                                        VStack(alignment: .trailing, spacing: 1) {
                                            if row.tipo.afectaParticipaciones {
                                                let prefix = (!privacy && row.sharesAplicadas > 0) ? "+" : ""
                                                Text("\(prefix)\(l10n.shares(row.sharesAplicadas, privacy: privacy))")
                                                    .font(.caption.weight(.semibold))
                                                    .monospacedDigit()
                                                if row.splitFactor != 1 {
                                                    Text("CSV: \(l10n.shares(row.sharesOriginal, privacy: privacy)) ×\(Int(row.splitFactor))")
                                                        .font(.caption2)
                                                        .foregroundStyle(.orange)
                                                        .monospacedDigit()
                                                }
                                            } else {
                                                Text("—").foregroundStyle(.secondary)
                                            }
                                        }
                                        .frame(maxWidth: .infinity, alignment: .trailing)

                                        Text(row.precioUnitario > 0 ? l10n.eur(row.precioUnitario) : "—")
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                            .monospacedDigit()
                                            .frame(width: 96, alignment: .trailing)

                                        VStack(alignment: .trailing, spacing: 1) {
                                            Text(l10n.eur(row.importeEur, privacy: privacy))
                                                .font(.caption.weight(.semibold))
                                                .monospacedDigit()
                                            if row.comisionEur > 0 {
                                                Text(l10n.t(.feesPrefixFmt, l10n.eur(row.comisionEur, privacy: privacy)))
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
        .onAppear {
            if !noteLoaded {
                noteLoaded = true
                noteText = coordinator.notaActivo(perfil: perfil, simbolo: position.simbolo)
            }
        }
        .onDisappear {
            noteDebounceTask?.cancel()
            if noteLoaded {
                coordinator.guardarNotaActivo(perfil: perfil, simbolo: position.simbolo, texto: noteText)
            }
        }
    }

    // MARK: - Notas / Tesis de Inversión (v1.6.0)

    private var assetNotesSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Label(l10n.t(.detailNotesTitle), systemImage: "note.text")
                    .font(.subheadline.weight(.semibold))

                Spacer()

                if showNoteSavedBadge {
                    TRBadgePill(text: l10n.t(.detailNotesSaved), color: TRTheme.positive(colorScheme))
                        .transition(.opacity)
                }

                if !noteText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    Button(l10n.t(.detailNotesClear)) {
                        noteDebounceTask?.cancel()
                        noteText = ""
                        coordinator.guardarNotaActivo(perfil: perfil, simbolo: position.simbolo, texto: "")
                        flashNoteSaved()
                    }
                    .buttonStyle(.link)
                    .font(.caption2)
                }
            }

            ZStack(alignment: .topLeading) {
                if noteText.isEmpty {
                    Text(l10n.t(.detailNotesPlaceholder))
                        .font(.subheadline)
                        .foregroundStyle(.secondary.opacity(0.7))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 9)
                        .allowsHitTesting(false)
                }

                TextEditor(text: $noteText)
                    .font(.subheadline)
                    .scrollContentBackground(.hidden)
                    .padding(6)
                    .frame(minHeight: 84, maxHeight: 140)
                    .focused($isNoteFocused)
                    .onChange(of: noteText) { _, newVal in
                        guard noteLoaded else { return }
                        scheduleNoteSave(newVal)
                    }
                    .onChange(of: isNoteFocused) { _, focused in
                        if !focused && noteLoaded {
                            noteDebounceTask?.cancel()
                            coordinator.guardarNotaActivo(perfil: perfil, simbolo: position.simbolo, texto: noteText)
                            flashNoteSaved()
                        }
                    }
            }
            .background(Color.primary.opacity(0.045), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .strokeBorder(
                        isNoteFocused ? TRTheme.emerald.opacity(0.6) : Color.primary.opacity(0.08),
                        lineWidth: 1
                    )
            )

            Text(l10n.t(.detailNotesSubtitle))
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .padding(14)
        .trCard(cornerRadius: 12, thin: true)
    }

    private func scheduleNoteSave(_ text: String) {
        noteDebounceTask?.cancel()
        noteDebounceTask = Task {
            try? await Task.sleep(nanoseconds: 450_000_000)
            guard !Task.isCancelled else { return }
            await MainActor.run {
                coordinator.guardarNotaActivo(perfil: perfil, simbolo: position.simbolo, texto: text)
                flashNoteSaved()
            }
        }
    }

    private func flashNoteSaved() {
        withAnimation(.easeInOut(duration: 0.2)) {
            showNoteSavedBadge = true
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.6) {
            withAnimation(.easeInOut(duration: 0.25)) {
                showNoteSavedBadge = false
            }
        }
    }

    private var assetTypeAndAlertsSection: some View {
        let currentType = coordinator.tipoExposicion(para: position)
        let alerts = coordinator.alertasPrecio(para: position.simbolo)

        return HStack(alignment: .top, spacing: 14) {
            VStack(alignment: .leading, spacing: 8) {
                Text(l10n.t(.detailAssetTypeTitle))
                    .font(.subheadline.weight(.semibold))
                Text(l10n.t(.detailAssetTypeSubtitle))
                    .font(.caption2)
                    .foregroundStyle(.secondary)

                Picker("", selection: Binding(
                    get: { currentType },
                    set: { newType in
                        coordinator.guardarClasificacionActivo(simbolo: position.simbolo, tipo: newType)
                    }
                )) {
                    ForEach(TipoActivoExposicion.allCases) { tipo in
                        Text(tipo.titulo(lang: l10n.resolved)).tag(tipo)
                    }
                }
                .labelsHidden()
                .pickerStyle(.menu)
            }
            .frame(width: 230, alignment: .leading)
            .padding(14)
            .trCard(cornerRadius: 12, thin: true)

            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Label(l10n.t(.detailPriceAlertsTitle), systemImage: "bell")
                        .font(.subheadline.weight(.semibold))
                    Spacer()
                    Text(l10n.t(.detailPriceAlertsSubtitle))
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }

                HStack(spacing: 8) {
                    Picker("", selection: $newAlertCondition) {
                        ForEach(CondicionAlertaPrecio.allCases) { cond in
                            Text(cond.etiqueta(lang: l10n.resolved)).tag(cond)
                        }
                    }
                    .labelsHidden()
                    .frame(width: 155)

                    TextField(l10n.t(.detailPricePlaceholder), text: $newAlertPriceText)
                        .textFieldStyle(.roundedBorder)
                        .monospacedDigit()
                        .frame(width: 96)

                    Button(l10n.t(.commonAdd)) {
                        let parsed = CSVImporter.parseNumber(newAlertPriceText)
                        guard parsed.isFinite, parsed > 0 else {
                            alertError = l10n.t(.detailPriceAlertInvalid)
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
                    Text(l10n.t(.detailNoAlertsForAsset))
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                } else {
                    VStack(spacing: 5) {
                        ForEach(alerts) { alert in
                            HStack(spacing: 8) {
                                Text("\(alert.condicion.simboloCorto) \(l10n.eur(alert.precioObjetivoEur))")
                                    .font(.caption.weight(.semibold))
                                    .monospacedDigit()
                                if alert.disparada {
                                    TRBadgePill(text: l10n.t(.detailAlertTriggered), color: .orange)
                                    Button(l10n.t(.detailAlertRearm)) {
                                        coordinator.rearmarAlertaPrecio(id: alert.id)
                                    }
                                    .buttonStyle(.link)
                                    .font(.caption2)
                                } else {
                                    TRBadgePill(
                                        text: alert.activa ? l10n.t(.detailAlertActive) : l10n.t(.detailAlertPaused),
                                        color: alert.activa ? TRTheme.positive(colorScheme) : .secondary
                                    )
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
                                .help(l10n.t(.detailAlertDeleteHelp))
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
