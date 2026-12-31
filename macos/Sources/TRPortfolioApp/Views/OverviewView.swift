import Charts
import SwiftUI
import TRPortfolioCore

struct OverviewView: View {
    @Environment(PortfolioCoordinator.self) private var coordinator
    @Environment(LocalizationManager.self) private var l10n
    @Environment(\.colorScheme) private var colorScheme

    let perfil: Perfil
    let resumen: ResumenCartera
    let series: PortfolioEvolutionSeries
    let onImportTap: () -> Void

    @ViewState private var hoveredIndex: Int?

    private var privacy: Bool { coordinator.privacyMode }

    private var benchmarkOverlay: BenchmarkOverlaySeries? {
        coordinator.calcularOverlayBenchmark(para: series)
    }

    private var trendPositive: Bool {
        if series.hasHistory, let d = series.deltaEur {
            return d >= 0
        }
        return (resumen.rentabilidadNoRealizadaEur ?? 0) >= 0
    }

    private var trendColor: Color {
        trendPositive ? TRTheme.positive(colorScheme) : TRTheme.negative(colorScheme)
    }

    private var investedLineColor: Color {
        TRTheme.investedLine(colorScheme)
    }

    private var hoveredPoint: PortfolioChartPoint? {
        guard let idx = hoveredIndex, series.points.indices.contains(idx) else { return nil }
        return series.points[idx]
    }

    private var yDomain: ClosedRange<Double> {
        let isPerf = coordinator.heroChartMode == .rendimiento
        var vals: [Double]
        if isPerf {
            vals = series.points.map(\.gananciaPeriodo) + [0.0]
            if let bench = benchmarkOverlay {
                vals += bench.points.map(\.equivalentGainEur)
            }
        } else if !series.isIntraday {
            vals = series.points.map(\.valorCartera) + series.points.map(\.capitalInvertido)
            if let bench = benchmarkOverlay {
                vals += bench.points.map(\.equivalentTotalEur)
            }
        } else {
            vals = series.points.map(\.valorCartera)
        }

        let minVal = vals.min() ?? 0
        let maxVal = vals.max() ?? 100
        let span = maxVal - minVal
        let pad = span > 0 ? span * 0.14 : max(10.0, abs(maxVal) * 0.05)
        let lower = isPerf ? (minVal - pad) : max(0, minVal - pad)
        let upper = maxVal + pad
        return lower < upper ? (lower...upper) : (lower...(lower + 10))
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                if resumen.totalOperaciones == 0 {
                    emptyPortfolioCard
                } else {
                    heroCard
                    quickControlsBar
                    secondaryKPIGrid
                    exposureSection
                }
            }
            .padding(24)
        }
        .navigationTitle(l10n.t(.navResumenFmt, perfil.nombre))
    }

    // MARK: - Hero Card

    private var heroCard: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(alignment: .top, spacing: 24) {
                VStack(alignment: .leading, spacing: 5) {
                    Text(l10n.t(.overviewTotalWealth))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)

                    Text(resumen.valorActualTotal.map { l10n.eur($0, privacy: privacy) } ?? "—")
                        .font(.system(size: 40, weight: .bold))
                        .tracking(-0.8)
                        .monospacedDigit()

                    if series.hasHistory, let deltaEur = series.deltaEur {
                        HStack(spacing: 6) {
                            Image(systemName: deltaEur >= 0 ? "arrow.up.right" : "arrow.down.right")
                                .font(.caption.bold())
                            Text(l10n.signedEur(deltaEur, privacy: privacy))
                                .font(.title3.weight(.bold))
                                .monospacedDigit()
                            if let pct = series.deltaPct {
                                Text("(\(l10n.pct(pct, signed: true)))")
                                    .font(.headline.weight(.semibold))
                                    .monospacedDigit()
                            }
                            Text("· \(series.range.descripcion(lang: l10n.resolved))")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                        .foregroundStyle(trendColor)
                        .padding(.top, 2)
                    } else if let pnl = resumen.rentabilidadNoRealizadaEur {
                        HStack(spacing: 6) {
                            Image(systemName: pnl >= 0 ? "arrow.up.right" : "arrow.down.right")
                                .font(.caption.bold())
                            Text(l10n.signedEur(pnl, privacy: privacy))
                                .font(.title3.weight(.bold))
                                .monospacedDigit()
                            if let pct = resumen.rentabilidadNoRealizadaPct {
                                Text("(\(l10n.pct(pct, signed: true)))")
                                    .font(.headline.weight(.semibold))
                                    .monospacedDigit()
                            }
                        }
                        .foregroundStyle(trendColor)
                        .padding(.top, 2)
                    } else {
                        Text(l10n.t(.overviewPressRefreshToValue))
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .padding(.top, 2)
                    }

                    if let totalPnL = resumen.rentabilidadNoRealizadaEur {
                        let totCol = totalPnL >= 0 ? TRTheme.positive(colorScheme) : TRTheme.negative(colorScheme)
                        HStack(spacing: 5) {
                            Text(l10n.t(.overviewHistoricalTotal))
                                .foregroundStyle(.secondary)
                            Text(l10n.signedEur(totalPnL, privacy: privacy))
                                .fontWeight(.semibold)
                                .foregroundStyle(totCol)
                                .monospacedDigit()
                            if let totPct = resumen.rentabilidadNoRealizadaPct {
                                Text("(\(l10n.pct(totPct, signed: true)))")
                                    .foregroundStyle(totCol)
                                    .monospacedDigit()
                            }
                        }
                        .font(.caption)
                        .padding(.top, 2)
                    }
                }

                Spacer()

                VStack(alignment: .trailing, spacing: 6) {
                    Text(l10n.t(.overviewInvestedCapital))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text(l10n.eur(resumen.capitalInvertidoTotal, privacy: privacy))
                        .font(.title2.bold())
                        .monospacedDigit()
                    let buyWord = resumen.numeroCompras == 1 ? l10n.t(.overviewBuySingular) : l10n.t(.overviewBuyPlural)
                    Text(l10n.t(.overviewAssetsCountFmt, resumen.numeroCompras, buyWord, resumen.posiciones.count))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .monospacedDigit()

                    HStack(spacing: 6) {
                        drawdownBadgeView
                        twrBadgeView
                        xirrBadgeView
                    }
                    .padding(.top, 2)
                }
            }

            heroChartSection

            HStack(spacing: 12) {
                HStack(spacing: 4) {
                    ForEach(HeroChartRange.allCases) { range in
                        let isSelected = coordinator.heroRange == range
                        Button {
                            hoveredIndex = nil
                            coordinator.heroRange = range
                        } label: {
                            Text(range.pillLabel(lang: l10n.resolved))
                                .font(.caption.weight(.semibold))
                                .padding(.horizontal, 11)
                                .padding(.vertical, 5)
                                .background(
                                    isSelected ? Color.primary : Color.clear,
                                    in: Capsule()
                                )
                                .foregroundStyle(isSelected ? Color(nsColor: .windowBackgroundColor) : .secondary)
                        }
                        .buttonStyle(.plain)
                    }
                }

                Spacer()

                HStack(spacing: 10) {
                    if series.hasHistory {
                        if let bench = benchmarkOverlay {
                            HStack(spacing: 5) {
                                Rectangle()
                                    .fill(Color.secondary.opacity(0.6))
                                    .frame(width: 12, height: 1.5)
                                Text("\(bench.option.titulo(lang: l10n.resolved)) (\(l10n.pct(bench.totalReturnPct, signed: true)))")
                                    .font(.caption2.weight(.medium))
                                    .foregroundStyle(.secondary)
                                    .monospacedDigit()
                            }
                        }

                        if !series.isIntraday {
                            Menu {
                                ForEach(BenchmarkOption.allCases) { opt in
                                    Button {
                                        coordinator.seleccionarBenchmark(opt)
                                    } label: {
                                        if coordinator.selectedBenchmark == opt {
                                            Label(opt.titulo(lang: l10n.resolved), systemImage: "checkmark")
                                        } else {
                                            Text(opt.titulo(lang: l10n.resolved))
                                        }
                                    }
                                }
                            } label: {
                                HStack(spacing: 4) {
                                    if coordinator.isLoadingBenchmark {
                                        ProgressView()
                                            .controlSize(.mini)
                                    } else {
                                        Image(systemName: "chart.xyaxis.line")
                                            .font(.caption2)
                                    }
                                    Text(coordinator.selectedBenchmark == .none
                                         ? l10n.t(.benchSelectorLabel)
                                         : "vs \(coordinator.selectedBenchmark.titulo(lang: l10n.resolved))")
                                        .font(.caption.weight(.medium))
                                }
                                .padding(.horizontal, 9)
                                .padding(.vertical, 4)
                                .background(Color.primary.opacity(0.06), in: Capsule())
                                .foregroundStyle(.secondary)
                            }
                            .menuStyle(.borderlessButton)
                            .fixedSize()
                            .help(l10n.t(.benchSelectorHelp))
                        }
                    }

                    HStack(spacing: 2) {
                        ForEach(HeroChartMode.allCases) { mode in
                            let active = coordinator.heroChartMode == mode
                            Button {
                                hoveredIndex = nil
                                coordinator.heroChartMode = mode
                            } label: {
                                Text(mode.titulo(lang: l10n.resolved))
                                    .font(.caption.weight(.semibold))
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 4)
                                    .background(
                                        active ? Color.primary : Color.clear,
                                        in: Capsule()
                                    )
                                    .foregroundStyle(active ? Color(nsColor: .windowBackgroundColor) : .secondary)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(3)
                    .background(Color.primary.opacity(0.06), in: Capsule())
                }
            }
        }
        .padding(22)
        .trCard(cornerRadius: 16)
    }

    @ViewBuilder
    private var xirrBadgeView: some View {
        let xirr = resumen.xirr
        if let rate = xirr.ratePct, rate.isFinite {
            let col = rate >= 0 ? TRTheme.positive(colorScheme) : TRTheme.negative(colorScheme)
            TRBadgePill(
                text: l10n.t(.overviewXIRRBadgeFmt, l10n.pct(rate, signed: true)),
                color: col,
                font: .caption.weight(.semibold),
                horizontalPadding: 10,
                verticalPadding: 4
            )
            .help(l10n.t(.overviewXIRRHelpFmt, xirr.spanDays))
        } else if xirr.reason == "short_history" && resumen.valorActualTotal != nil {
            TRBadgePill(
                text: l10n.t(.overviewXIRRShortBadge),
                color: .secondary,
                font: .caption.weight(.medium),
                horizontalPadding: 10,
                verticalPadding: 4
            )
            .help(l10n.t(.overviewXIRRShortHelp))
        }
    }

    @ViewBuilder
    private var drawdownBadgeView: some View {
        let dd = resumen.drawdown
        if dd.hasData, let maxDD = dd.maxDrawdownPct, maxDD.isFinite {
            let curDD = dd.currentDrawdownPct ?? 0
            let statusPart = dd.isAtAllTimeHigh
                ? l10n.t(.overviewDDAtATH)
                : l10n.t(.overviewDDCurrentFmt, l10n.pct(curDD))
            let badgeText = l10n.t(.overviewDDBadgeFmt, l10n.pct(maxDD), statusPart)
            let badgeColor: Color = dd.isAtAllTimeHigh
                ? TRTheme.positive(colorScheme)
                : (abs(curDD) >= 10.0 ? TRTheme.negative(colorScheme) : .orange)
            let rangeInfo: String = {
                if let p = dd.peakDateISO, let t = dd.troughDateISO {
                    return l10n.t(.overviewDDPeakTroughFmt, l10n.date(p), l10n.date(t))
                }
                return ""
            }()
            let recoveryInfo = dd.isAtAllTimeHigh
                ? l10n.t(.overviewDDAtATHNote)
                : l10n.t(.overviewDDFromATHNoteFmt, l10n.pct(curDD))

            TRBadgePill(
                text: badgeText,
                color: badgeColor,
                font: .caption.weight(.semibold),
                horizontalPadding: 10,
                verticalPadding: 4
            )
            .help(l10n.t(.overviewDDHelpFmt, l10n.pct(maxDD), rangeInfo, recoveryInfo))
        }
    }

    @ViewBuilder
    private var twrBadgeView: some View {
        let twr = resumen.twr
        if let cum = twr.cumulativePct, cum.isFinite {
            let col = cum >= 0 ? TRTheme.positive(colorScheme) : TRTheme.negative(colorScheme)
            let annDetail: String = {
                if let ann = twr.annualizedPct, ann.isFinite {
                    return l10n.t(.overviewTWRAnnualizedFmt, l10n.pct(ann, signed: true))
                }
                return ""
            }()
            TRBadgePill(
                text: l10n.t(.overviewTWRBadgeFmt, l10n.pct(cum, signed: true)),
                color: col,
                font: .caption.weight(.semibold),
                horizontalPadding: 10,
                verticalPadding: 4
            )
            .help(l10n.t(.overviewTWRHelpFmt, annDetail))
        }
    }

    // MARK: - Swift Charts + Hover Tooltip

    @ViewBuilder
    private var heroChartSection: some View {
        if !series.hasHistory || series.points.isEmpty {
            VStack(spacing: 8) {
                Text(series.note)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 205)
            .background(Color.primary.opacity(0.03), in: RoundedRectangle(cornerRadius: 12))
        } else {
            let isPerf = coordinator.heroChartMode == .rendimiento
            let maxIdx = max(1, series.points.count - 1)

            ZStack(alignment: .topLeading) {
                Chart {
                    if isPerf {
                        RuleMark(y: .value("Zero", 0.0))
                            .foregroundStyle(TRTheme.referenceLine)
                            .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
                    } else if series.isIntraday, let startV = series.startValue {
                        RuleMark(y: .value("Open", startV))
                            .foregroundStyle(TRTheme.referenceLine)
                            .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
                    }

                    if let bench = benchmarkOverlay {
                        ForEach(bench.points) { bPt in
                            let byVal = isPerf ? bPt.equivalentGainEur : bPt.equivalentTotalEur
                            LineMark(
                                x: .value("Index", bPt.index),
                                y: .value("Benchmark", byVal),
                                series: .value("Series", "Benchmark")
                            )
                            .foregroundStyle(Color.secondary.opacity(0.55))
                            .lineStyle(StrokeStyle(lineWidth: 1.4, dash: [3, 3]))
                        }
                    }

                    if !isPerf && !series.isIntraday {
                        ForEach(series.points) { pt in
                            LineMark(
                                x: .value("Index", pt.index),
                                y: .value("Invested", pt.capitalInvertido),
                                series: .value("Series", "Invested")
                            )
                            .foregroundStyle(investedLineColor)
                            .lineStyle(StrokeStyle(lineWidth: 1.4, dash: [4, 4]))
                            .interpolationMethod(.stepStart)
                        }
                    }

                    ForEach(series.points) { pt in
                        let yVal = isPerf ? pt.gananciaPeriodo : pt.valorCartera
                        LineMark(
                            x: .value("Index", pt.index),
                            y: .value("Value", yVal),
                            series: .value("Series", "Main")
                        )
                        .foregroundStyle(trendColor)
                        .lineStyle(StrokeStyle(lineWidth: isPerf ? 2.25 : 2.0, lineCap: .round, lineJoin: .round))

                        AreaMark(
                            x: .value("Index", pt.index),
                            yStart: .value("Base", isPerf ? 0.0 : yDomain.lowerBound),
                            yEnd: .value("Value", yVal)
                        )
                        .foregroundStyle(
                            LinearGradient(
                                colors: [trendColor.opacity(isPerf ? 0.09 : 0.16), trendColor.opacity(0.0)],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                    }

                    if let hp = hoveredPoint {
                        let yHover = isPerf ? hp.gananciaPeriodo : hp.valorCartera
                        RuleMark(x: .value("Hover", hp.index))
                            .foregroundStyle(Color.primary.opacity(0.22))
                            .lineStyle(StrokeStyle(lineWidth: 1))

                        PointMark(
                            x: .value("Hover", hp.index),
                            y: .value("HoverVal", yHover)
                        )
                        .symbolSize(46)
                        .foregroundStyle(trendColor)
                    }
                }
                .chartXScale(domain: 0...maxIdx)
                .chartYScale(domain: yDomain)
                .chartXAxis(.hidden)
                .chartYAxis(.hidden)
                .chartLegend(.hidden)
                .chartOverlay { proxy in
                    GeometryReader { geo in
                        Rectangle()
                            .fill(.clear)
                            .contentShape(Rectangle())
                            .onContinuousHover { phase in
                                switch phase {
                                case .active(let location):
                                    guard let plotFrame = proxy.plotFrame else { return }
                                    let origin = geo[plotFrame].origin
                                    let xInPlot = location.x - origin.x
                                    if let rawIdx: Double = proxy.value(atX: xInPlot) {
                                        let clamped = min(max(0, Int(rawIdx.rounded())), series.points.count - 1)
                                        hoveredIndex = clamped
                                    }
                                case .ended:
                                    hoveredIndex = nil
                                }
                            }
                    }
                }
                .frame(height: 215)

                if let hp = hoveredPoint {
                    hoverTooltipView(for: hp, isPerf: isPerf)
                        .padding(8)
                        .allowsHitTesting(false)
                }
            }
        }
    }

    private func hoverTooltipView(for pt: PortfolioChartPoint, isPerf: Bool) -> some View {
        let benchPt = benchmarkOverlay?.points.first { $0.index == pt.index }
        return VStack(alignment: .leading, spacing: 3) {
            Text(pt.tooltipLabel)
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.secondary)

            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 1) {
                    Text(isPerf ? l10n.t(.overviewTooltipPerformance) : l10n.t(.overviewTooltipGain))
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                    let val = isPerf ? pt.gananciaPeriodo : pt.gananciaAcumulada
                    Text(l10n.signedEur(val, privacy: privacy))
                        .font(.caption.bold())
                        .foregroundStyle(val >= 0 ? TRTheme.positive(colorScheme) : TRTheme.negative(colorScheme))
                        .monospacedDigit()
                }

                VStack(alignment: .leading, spacing: 1) {
                    Text(l10n.t(.overviewTooltipTotalValue))
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                    Text(l10n.eur(pt.valorCartera, privacy: privacy))
                        .font(.caption.bold())
                        .monospacedDigit()
                }

                VStack(alignment: .leading, spacing: 1) {
                    Text(l10n.t(.overviewTooltipInvested))
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                    Text(l10n.eur(pt.capitalInvertido, privacy: privacy))
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                }

                if let bPt = benchPt, let bench = benchmarkOverlay {
                    VStack(alignment: .leading, spacing: 1) {
                        Text(bench.option.titulo(lang: l10n.resolved))
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                        Text(l10n.pct(bPt.returnPct, signed: true))
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                            .monospacedDigit()
                    }
                }
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 10))
        .overlay(
            RoundedRectangle(cornerRadius: 10)
                .strokeBorder(Color.primary.opacity(0.1), lineWidth: 1)
        )
    }

    // MARK: - Quick Controls

    private var quickControlsBar: some View {
        @Bindable var bindableCoordinator = coordinator
        return HStack {
            Toggle(isOn: $bindableCoordinator.incluirPerksComoInvertido) {
                Text(l10n.t(.overviewPerksToggle))
                    .font(.subheadline)
            }
            .toggleStyle(.checkbox)
            .help(l10n.t(.overviewPerksToggleHelp))

            Spacer()

            if let updated = coordinator.ultimaActualizacionPrecios {
                let formattedDate = updated.formatted(Date.FormatStyle(date: .abbreviated, time: .shortened).locale(l10n.locale))
                Text(l10n.t(.overviewUpdatedFmt, formattedDate))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .trCard(cornerRadius: 12, thin: true)
    }

    // MARK: - Secondary KPIs

    private var secondaryKPIGrid: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 200), spacing: 14)], spacing: 14) {
            kpiCard(title: l10n.t(.overviewFeesTotal), value: l10n.eur(resumen.comisionesTotales, privacy: privacy))
            kpiCard(title: l10n.t(.overviewDividendsTotal), value: l10n.eur(resumen.dividendosTotales, privacy: privacy))
            kpiCard(title: l10n.t(.overviewInterestTotal), value: l10n.eur(resumen.interesesTotales, privacy: privacy))
            kpiCard(title: l10n.t(.overviewValuedAssets), value: "\(resumen.activosConPrecio) / \(resumen.posiciones.count)")
        }
    }

    // MARK: - Exposición por Divisa y Tipo de Activo

    @ViewBuilder
    private var exposureSection: some View {
        let exposure = coordinator.calcularExposicion(resumen: resumen, lang: l10n.resolved)
        if !exposure.byCurrency.isEmpty || !exposure.byAssetType.isEmpty {
            HStack(alignment: .top, spacing: 14) {
                exposureCard(
                    title: l10n.t(.overviewExposureCurrencyTitle),
                    subtitle: l10n.t(.overviewExposureCurrencySubtitle),
                    slices: exposure.byCurrency,
                    palette: currencyBarColor(for:)
                )

                exposureCard(
                    title: l10n.t(.overviewExposureTypeTitle),
                    subtitle: l10n.t(.overviewExposureTypeSubtitle),
                    slices: exposure.byAssetType,
                    palette: assetTypeBarColor(for:)
                )
            }
        }
    }

    private func exposureCard(
        title: String,
        subtitle: String,
        slices: [ExposureSlice],
        palette: @escaping (String) -> Color
    ) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                Text(subtitle)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }

            VStack(spacing: 10) {
                ForEach(slices) { slice in
                    let barColor = palette(slice.id)
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(alignment: .firstTextBaseline, spacing: 8) {
                            HStack(spacing: 6) {
                                Circle()
                                    .fill(barColor)
                                    .frame(width: 7, height: 7)
                                Text(slice.label)
                                    .font(.caption.weight(.semibold))
                                Text("(\(slice.assetCount))")
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                                    .monospacedDigit()
                            }
                            Spacer()
                            Text(l10n.eur(slice.amountEur, privacy: privacy))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .monospacedDigit()
                            Text(l10n.pct(slice.percentage))
                                .font(.caption.weight(.bold))
                                .monospacedDigit()
                                .frame(width: 54, alignment: .trailing)
                        }

                        GeometryReader { geo in
                            let ratio = min(1.0, max(0.02, slice.percentage / 100.0))
                            ZStack(alignment: .leading) {
                                Capsule()
                                    .fill(Color.primary.opacity(0.07))
                                Capsule()
                                    .fill(barColor.opacity(colorScheme == .dark ? 0.85 : 0.82))
                                    .frame(width: geo.size.width * ratio)
                            }
                        }
                        .frame(height: 6)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .trCard(cornerRadius: 14, thin: true)
    }

    private func currencyBarColor(for currency: String) -> Color {
        switch currency.uppercased() {
        case "EUR": return TRTheme.positive(colorScheme)
        case "USD": return .blue
        case "HKD": return .orange
        case "GBP": return .purple
        case "CHF": return .teal
        default: return .secondary
        }
    }

    private func assetTypeBarColor(for typeRaw: String) -> Color {
        switch typeRaw {
        case TipoActivoExposicion.etf.rawValue: return TRTheme.positive(colorScheme)
        case TipoActivoExposicion.acciones.rawValue: return .blue
        case TipoActivoExposicion.cripto.rawValue: return .orange
        case TipoActivoExposicion.materiasPrimas.rawValue: return .yellow
        default: return .secondary
        }
    }

    private func kpiCard(title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.title3.bold())
                .monospacedDigit()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .trCard(cornerRadius: 12, thin: true)
    }

    private var emptyPortfolioCard: some View {
        VStack(spacing: 14) {
            Image(systemName: "doc.badge.plus")
                .font(.system(size: 38, weight: .light))
                .foregroundStyle(.secondary)
            Text(l10n.t(.overviewEmptyTitleFmt, perfil.nombre))
                .font(.title3.bold())
            Text(l10n.t(.overviewEmptySubtitle))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 420)
            Button(l10n.t(.overviewImportCSVButton)) {
                onImportTap()
            }
            .buttonStyle(.borderedProminent)
        }
        .frame(maxWidth: .infinity)
        .padding(44)
        .trCard(cornerRadius: 16)
    }
}
