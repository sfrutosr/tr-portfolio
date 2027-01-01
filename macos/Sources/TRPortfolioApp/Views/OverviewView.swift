import AppKit
import Charts
import SwiftUI
import TRPortfolioCore

private enum AllocationTab: String, CaseIterable, Identifiable {
    case type
    case currency

    var id: String { rawValue }

    func title(lang: ResolvedLanguage) -> String {
        switch self {
        case .type: return L10n.tr(.dashboardAllocationTabType, lang: lang)
        case .currency: return L10n.tr(.dashboardAllocationTabCurrency, lang: lang)
        }
    }
}

struct OverviewView: View {
    @Environment(PortfolioCoordinator.self) private var coordinator
    @Environment(LocalizationManager.self) private var l10n
    @Environment(\.colorScheme) private var colorScheme

    let perfil: Perfil
    let resumen: ResumenCartera
    let series: PortfolioEvolutionSeries
    let onImportTap: () -> Void

    @AppStorage(PortfolioCoordinator.selectedChartRangeKey) private var storedChartRangeRaw: String = HeroChartRange.oneMonth.rawValue
    @AppStorage(PortfolioCoordinator.selectedChartModeKey) private var storedChartModeRaw: String = HeroChartMode.rendimiento.rawValue
    @AppStorage(PortfolioCoordinator.selectedChartBenchmarkKey) private var storedChartBenchmarkRaw: String = BenchmarkOption.none.rawValue

    @ViewState private var containerWidth: CGFloat = 1120
    @ViewState private var selectedDetailPosition: PosicionAgregada?
    @ViewState private var showingGoalEditor: Bool = false

    private var activeRange: HeroChartRange {
        HeroChartRange(rawValue: storedChartRangeRaw) ?? coordinator.heroRange
    }

    private var activeChartMode: HeroChartMode {
        HeroChartMode(rawValue: storedChartModeRaw) ?? coordinator.heroChartMode
    }

    private var activeBenchmark: BenchmarkOption {
        BenchmarkOption(rawValue: storedChartBenchmarkRaw) ?? coordinator.selectedBenchmark
    }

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

    private var yDomain: ClosedRange<Double> {
        let isPerf = activeChartMode == .rendimiento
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
        let pad: CGFloat = 20
        let isWide = containerWidth >= 980
        let innerWidth = max(0, containerWidth - pad * 2)
        let rightColWidth = min(380, max(315, (innerWidth * 0.335).rounded()))

        VStack(spacing: 0) {
            if coordinator.showMarketTicker {
                marketTickerBar
                Divider().opacity(TRTheme.subtleDividerOpacity)
            }

            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    if resumen.totalOperaciones == 0 {
                        emptyPortfolioCard
                    } else if isWide {
                        HStack(alignment: .top, spacing: 18) {
                            leftColumnContent
                                .frame(maxWidth: .infinity, alignment: .topLeading)

                            rightColumnContent
                                .frame(width: rightColWidth, alignment: .topLeading)
                        }
                    } else {
                        VStack(alignment: .leading, spacing: 16) {
                            leftColumnContent
                            rightColumnContent
                        }
                    }
                }
                .padding(pad)
            }
            .background(
                GeometryReader { proxy in
                    Color.clear
                        .onAppear {
                            let w = proxy.size.width.rounded()
                            if w > 0, abs(w - containerWidth) >= 2 {
                                containerWidth = w
                            }
                        }
                        .onChange(of: proxy.size.width) { _, newW in
                            let w = newW.rounded()
                            if w > 0, abs(w - containerWidth) >= 2 {
                                containerWidth = w
                            }
                        }
                }
            )
        }
        .navigationTitle(l10n.t(.navResumenFmt, perfil.nombre))
        .onAppear {
            if coordinator.heroRange != activeRange {
                coordinator.heroRange = activeRange
            }
            if coordinator.heroChartMode != activeChartMode {
                coordinator.heroChartMode = activeChartMode
            }
            if coordinator.selectedBenchmark != activeBenchmark {
                coordinator.seleccionarBenchmark(activeBenchmark)
            }
        }
        .task {
            if coordinator.showMarketTicker {
                await coordinator.refreshMarketTicker(force: false)
            }
        }
        .sheet(item: $selectedDetailPosition) { pos in
            AssetDetailSheet(perfil: perfil, position: pos)
        }
        .sheet(isPresented: $showingGoalEditor) {
            PortfolioGoalEditorSheet()
        }
    }

    // MARK: - 1. Market Ticker Bar

    private var marketTickerBar: some View {
        HStack(spacing: 10) {
            if coordinator.marketTickerQuotes.isEmpty {
                HStack(spacing: 8) {
                    if coordinator.isLoadingMarketTicker {
                        ProgressView().controlSize(.mini)
                    } else {
                        Image(systemName: "chart.line.uptrend.xyaxis")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                    Text(l10n.t(.tickerRefreshing))
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                Spacer()
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 18) {
                        ForEach(coordinator.marketTickerQuotes) { quote in
                            marketTickerItem(quote)
                        }
                    }
                    .padding(.vertical, 1)
                }
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 7)
        .background(
            colorScheme == .dark
                ? Color(nsColor: .controlBackgroundColor).opacity(0.45)
                : Color.white.opacity(0.60)
        )
    }

    private func marketTickerItem(_ quote: MarketTickerQuote) -> some View {
        HStack(spacing: 6) {
            Text(quote.instrument.label(lang: l10n.resolved))
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.secondary)

            Text(quote.formattedPrice(lang: l10n.resolved))
                .font(.caption2.weight(.bold))
                .monospacedDigit()

            if let pct = quote.changePct, pct.isFinite {
                let col = pct >= 0 ? TRTheme.positive(colorScheme) : TRTheme.negative(colorScheme)
                Text(l10n.pct(pct, signed: true))
                    .font(.caption2.weight(.semibold))
                    .monospacedDigit()
                    .foregroundStyle(col)
                    .padding(.horizontal, 5)
                    .padding(.vertical, 1.5)
                    .background(col.opacity(0.12), in: Capsule())
            }
        }
        .help("\(quote.instrument.label(lang: l10n.resolved)) (\(quote.tickerUsed))")
    }

    // MARK: - 2. Left Column (Hero Chart + Mini-Positions)

    private var leftColumnContent: some View {
        VStack(alignment: .leading, spacing: 16) {
            heroCard
            OverviewMiniPositionsCard(
                perfil: perfil,
                posiciones: resumen.posiciones,
                privacy: privacy,
                onSelectPosition: { pos in
                    selectedDetailPosition = pos
                }
            )
        }
    }

    private var heroCard: some View {
        @Bindable var bindableCoordinator = coordinator

        return VStack(alignment: .leading, spacing: 16) {
            // Cabecera: Patrimonio total + selector Valor | Rendimiento
            HStack(alignment: .top, spacing: 16) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(l10n.t(.overviewTotalWealth))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)

                    Text(resumen.valorActualTotal.map { l10n.eur($0, privacy: privacy) } ?? "—")
                        .font(.system(size: 38, weight: .bold))
                        .tracking(-0.8)
                        .monospacedDigit()

                    if series.hasHistory, let deltaEur = series.deltaEur {
                        HStack(spacing: 6) {
                            Image(systemName: deltaEur >= 0 ? "arrow.up.right" : "arrow.down.right")
                                .font(.caption.bold())
                            Text(l10n.signedEur(deltaEur, privacy: privacy))
                                .font(.headline.weight(.bold))
                                .monospacedDigit()
                            if let pct = series.deltaPct {
                                Text("(\(l10n.pct(pct, signed: true)))")
                                    .font(.subheadline.weight(.semibold))
                                    .monospacedDigit()
                            }
                            Text("· \(series.range.descripcion(lang: l10n.resolved))")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        .foregroundStyle(trendColor)
                        .padding(.top, 1)
                    } else if let pnl = resumen.rentabilidadNoRealizadaEur {
                        HStack(spacing: 6) {
                            Image(systemName: pnl >= 0 ? "arrow.up.right" : "arrow.down.right")
                                .font(.caption.bold())
                            Text(l10n.signedEur(pnl, privacy: privacy))
                                .font(.headline.weight(.bold))
                                .monospacedDigit()
                            if let pct = resumen.rentabilidadNoRealizadaPct {
                                Text("(\(l10n.pct(pct, signed: true)))")
                                    .font(.subheadline.weight(.semibold))
                                    .monospacedDigit()
                            }
                        }
                        .foregroundStyle(trendColor)
                        .padding(.top, 1)
                    } else {
                        Text(l10n.t(.overviewPressRefreshToValue))
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .padding(.top, 1)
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
                        .padding(.top, 1)
                    }
                }

                Spacer(minLength: 8)

                // Selector Valor | Rendimiento
                HStack(spacing: 2) {
                    ForEach(HeroChartMode.allCases) { mode in
                        let active = activeChartMode == mode
                        Button {
                            storedChartModeRaw = mode.rawValue
                            coordinator.heroChartMode = mode
                        } label: {
                            Text(mode.titulo(lang: l10n.resolved))
                                .font(.caption.weight(.semibold))
                                .padding(.horizontal, 10)
                                .padding(.vertical, 5)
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

            OverviewHeroChartSection(
                series: series,
                isPerf: activeChartMode == .rendimiento,
                yDomain: yDomain,
                trendColor: trendColor,
                investedLineColor: investedLineColor,
                benchmarkOverlay: benchmarkOverlay,
                privacy: privacy
            )

            // Barra de rangos + selector de Benchmark
            HStack(spacing: 10) {
                HStack(spacing: 3) {
                    ForEach(HeroChartRange.allCases) { range in
                        let isSelected = activeRange == range
                        Button {
                            storedChartRangeRaw = range.rawValue
                            coordinator.heroRange = range
                        } label: {
                            Text(range.pillLabel(lang: l10n.resolved))
                                .font(.caption.weight(.semibold))
                                .padding(.horizontal, 10)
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

                Spacer(minLength: 8)

                if series.hasHistory {
                    HStack(spacing: 8) {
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
                                        storedChartBenchmarkRaw = opt.rawValue
                                        coordinator.seleccionarBenchmark(opt)
                                    } label: {
                                        if activeBenchmark == opt {
                                            Label(opt.titulo(lang: l10n.resolved), systemImage: "checkmark")
                                        } else {
                                            Text(opt.titulo(lang: l10n.resolved))
                                        }
                                    }
                                }
                            } label: {
                                HStack(spacing: 4) {
                                    if coordinator.isLoadingBenchmark {
                                        ProgressView().controlSize(.mini)
                                    } else {
                                        Image(systemName: "chart.xyaxis.line")
                                            .font(.caption2)
                                    }
                                    Text(activeBenchmark == .none
                                         ? l10n.t(.benchSelectorLabel)
                                         : "vs \(activeBenchmark.titulo(lang: l10n.resolved))")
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
                }
            }

            Divider().opacity(TRTheme.subtleDividerOpacity)

            // Pie discreto del gráfico: timestamp en esquina inferior izquierda + toggle Saveback/Stockperk
            HStack(spacing: 12) {
                if let updated = coordinator.ultimaActualizacionPrecios {
                    let formattedDate = updated.formatted(
                        Date.FormatStyle(date: .abbreviated, time: .shortened).locale(l10n.locale)
                    )
                    HStack(spacing: 4) {
                        Image(systemName: "clock")
                            .font(.caption2)
                        Text(l10n.t(.dashboardLastSyncFmt, formattedDate))
                            .font(.caption2)
                    }
                    .foregroundStyle(.secondary)
                }

                Spacer()

                Toggle(isOn: $bindableCoordinator.incluirPerksComoInvertido) {
                    Text(l10n.t(.overviewPerksToggle))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .toggleStyle(.checkbox)
                .controlSize(.small)
                .help(l10n.t(.overviewPerksToggleHelp))
            }
        }
        .padding(20)
        .trCard(cornerRadius: 16)
    }

    // MARK: - 3. Right Column (Goal + 2x3 KPI Grid + Allocation Donut)

    private var rightColumnContent: some View {
        VStack(alignment: .leading, spacing: 16) {
            goalCard
            compactKPIGrid
            OverviewAllocationCard(
                resumen: resumen,
                exposure: coordinator.calcularExposicion(resumen: resumen, lang: l10n.resolved),
                privacy: privacy
            )
        }
    }

    // MARK: - Tarjeta de Objetivo (My Goal)

    private var goalCard: some View {
        let progress = PortfolioGoalEngine.computeProgress(
            currentValue: resumen.valorActualTotal ?? resumen.capitalInvertidoTotal,
            targetAmount: coordinator.portfolioGoalAmount
        )
        let customName = coordinator.portfolioGoalName.trimmingCharacters(in: .whitespacesAndNewlines)
        let title = customName.isEmpty ? l10n.t(.dashboardGoalDefaultTitle) : customName
        let emerald = TRTheme.positive(colorScheme)

        return VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Image(systemName: "target")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(emerald)

                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(1)
                    .truncationMode(.tail)

                Spacer()

                Button {
                    showingGoalEditor = true
                } label: {
                    Image(systemName: "pencil")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .padding(5)
                        .background(Color.primary.opacity(0.06), in: Circle())
                }
                .buttonStyle(.plain)
                .help(l10n.t(.dashboardGoalEditHelp))
                .onHover { hovering in
                    if hovering { NSCursor.pointingHand.push() } else { NSCursor.pop() }
                }
            }

            if progress.isConfigured {
                HStack(alignment: .firstTextBaseline) {
                    Text(l10n.pct(progress.progressPct))
                        .font(.title2.bold())
                        .foregroundStyle(emerald)
                        .monospacedDigit()

                    Spacer()

                    if progress.isReached {
                        TRBadgePill(text: l10n.t(.dashboardGoalReached), color: emerald)
                    } else {
                        Text(l10n.t(.dashboardGoalRemainingFmt, l10n.eur(progress.remainingEur, privacy: privacy)))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .monospacedDigit()
                    }
                }

                GeometryReader { geo in
                    let fillWidth = max(progress.clampedRatio > 0 ? 6 : 0, geo.size.width * progress.clampedRatio)
                    ZStack(alignment: .leading) {
                        Capsule()
                            .fill(Color.primary.opacity(0.08))
                        Capsule()
                            .fill(
                                LinearGradient(
                                    colors: [emerald.opacity(0.85), emerald],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                )
                            )
                            .frame(width: min(geo.size.width, fillWidth))
                    }
                }
                .frame(height: 8)

                HStack {
                    Text(l10n.eur(progress.currentValueEur, privacy: privacy))
                        .font(.caption.weight(.semibold))
                        .monospacedDigit()
                    Spacer()
                    Text(l10n.eur(progress.targetAmountEur, privacy: privacy))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                }
            } else {
                Capsule()
                    .fill(Color.primary.opacity(0.08))
                    .frame(height: 7)

                HStack(spacing: 10) {
                    Text(l10n.t(.dashboardGoalUnsetHint))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer()
                    Button(l10n.t(.dashboardGoalConfigure)) {
                        showingGoalEditor = true
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                }
            }
        }
        .padding(16)
        .trCard(cornerRadius: 14, thin: true)
    }

    // MARK: - Grid compacto de KPIs (2x3)

    private var compactKPIGrid: some View {
        let columns = [
            GridItem(.flexible(), spacing: 10),
            GridItem(.flexible(), spacing: 10)
        ]

        return LazyVGrid(columns: columns, spacing: 10) {
            // 1. Coste (Invertido)
            let buyWord = resumen.numeroCompras == 1 ? l10n.t(.overviewBuySingular) : l10n.t(.overviewBuyPlural)
            miniKPITile(
                title: l10n.t(.dashboardKPICost),
                value: l10n.eur(resumen.capitalInvertidoTotal, privacy: privacy),
                valueColor: .primary,
                subtitle: l10n.t(.overviewAssetsCountFmt, resumen.numeroCompras, buyWord, resumen.posiciones.count)
            )

            // 2. Ganancia / Pérdida
            let pnlEur = resumen.rentabilidadNoRealizadaEur
            let pnlColor: Color = {
                guard let v = pnlEur else { return .secondary }
                return v >= 0 ? TRTheme.positive(colorScheme) : TRTheme.negative(colorScheme)
            }()
            miniKPITile(
                title: l10n.t(.dashboardKPIGainLoss),
                value: pnlEur.map { l10n.signedEur($0, privacy: privacy) } ?? "—",
                valueColor: pnlColor,
                subtitle: resumen.rentabilidadNoRealizadaPct.map { l10n.pct($0, signed: true) } ?? "—",
                subtitleColor: pnlColor
            )

            // 3. XIRR (TIR)
            let xirr = resumen.xirr
            let xirrVal: String = {
                if let r = xirr.ratePct, r.isFinite { return l10n.pct(r, signed: true) }
                return "—"
            }()
            let xirrColor: Color = {
                guard let r = xirr.ratePct, r.isFinite else { return .secondary }
                return r >= 0 ? TRTheme.positive(colorScheme) : TRTheme.negative(colorScheme)
            }()
            let xirrHelp = (xirr.ratePct != nil)
                ? l10n.t(.overviewXIRRHelpFmt, xirr.spanDays)
                : l10n.t(.overviewXIRRShortHelp)
            miniKPITile(
                title: l10n.t(.dashboardKPIXIRR),
                value: xirrVal,
                valueColor: xirrColor,
                subtitle: xirr.ratePct != nil ? l10n.t(.simulatorPerYearSuffix).replacingOccurrences(of: "/", with: "") : l10n.t(.overviewXIRRShortBadge),
                helpText: xirrHelp
            )

            // 4. TWR
            let twr = resumen.twr
            let twrVal: String = {
                if let c = twr.cumulativePct, c.isFinite { return l10n.pct(c, signed: true) }
                return "—"
            }()
            let twrColor: Color = {
                guard let c = twr.cumulativePct, c.isFinite else { return .secondary }
                return c >= 0 ? TRTheme.positive(colorScheme) : TRTheme.negative(colorScheme)
            }()
            let twrAnnDetail: String = {
                if let ann = twr.annualizedPct, ann.isFinite {
                    return l10n.t(.overviewTWRAnnualizedFmt, l10n.pct(ann, signed: true))
                }
                return ""
            }()
            miniKPITile(
                title: l10n.t(.dashboardKPITWR),
                value: twrVal,
                valueColor: twrColor,
                subtitle: twr.annualizedPct.map { "\(l10n.pct($0, signed: true))\(l10n.t(.simulatorPerYearSuffix))" } ?? "—",
                helpText: l10n.t(.overviewTWRHelpFmt, twrAnnDetail)
            )

            // 5. Drawdown máx.
            let dd = resumen.drawdown
            let ddVal: String = (dd.hasData && dd.maxDrawdownPct != nil)
                ? l10n.pct(dd.maxDrawdownPct!)
                : "—"
            let ddCur = dd.currentDrawdownPct ?? 0
            let ddStatus = dd.hasData
                ? (dd.isAtAllTimeHigh ? l10n.t(.overviewDDAtATH) : l10n.t(.overviewDDCurrentFmt, l10n.pct(ddCur)))
                : "—"
            let ddColor: Color = {
                guard dd.hasData else { return .secondary }
                return dd.isAtAllTimeHigh
                    ? TRTheme.positive(colorScheme)
                    : (abs(ddCur) >= 10.0 ? TRTheme.negative(colorScheme) : .orange)
            }()
            let ddHelp: String = {
                guard dd.hasData, let maxDD = dd.maxDrawdownPct else { return "" }
                let rangeInfo = (dd.peakDateISO != nil && dd.troughDateISO != nil)
                    ? l10n.t(.overviewDDPeakTroughFmt, l10n.date(dd.peakDateISO), l10n.date(dd.troughDateISO))
                    : ""
                let recoveryInfo = dd.isAtAllTimeHigh
                    ? l10n.t(.overviewDDAtATHNote)
                    : l10n.t(.overviewDDFromATHNoteFmt, l10n.pct(ddCur))
                return l10n.t(.overviewDDHelpFmt, l10n.pct(maxDD), rangeInfo, recoveryInfo)
            }()
            miniKPITile(
                title: l10n.t(.dashboardKPIDrawdown),
                value: ddVal,
                valueColor: ddColor,
                subtitle: ddStatus,
                helpText: ddHelp
            )

            // 6. Dividendos YTD
            miniKPITile(
                title: l10n.t(.dashboardKPIDividendsYTD),
                value: l10n.eur(resumen.dividendosYTD, privacy: privacy),
                valueColor: resumen.dividendosYTD > 0 ? TRTheme.positive(colorScheme) : .primary,
                subtitle: l10n.t(.dashboardKPIDividendsAllFmt, l10n.eur(resumen.dividendosTotales, privacy: privacy))
            )
        }
    }

    private func miniKPITile(
        title: String,
        value: String,
        valueColor: Color,
        subtitle: String,
        subtitleColor: Color = .secondary,
        helpText: String = ""
    ) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.caption2.weight(.medium))
                .foregroundStyle(.secondary)
                .lineLimit(1)

            Text(value)
                .font(.headline.bold())
                .foregroundStyle(valueColor)
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.8)

            Text(subtitle)
                .font(.caption2)
                .foregroundStyle(subtitleColor)
                .monospacedDigit()
                .lineLimit(1)
                .truncationMode(.tail)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 12)
        .padding(.vertical, 11)
        .trCard(cornerRadius: 12, thin: true, shadow: false)
        .help(helpText)
    }

    // MARK: - Empty State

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
            HStack(spacing: 10) {
                Button(l10n.t(.overviewImportCSVButton)) {
                    onImportTap()
                }
                .buttonStyle(.borderedProminent)

                if !coordinator.isDemoMode {
                    Button {
                        coordinator.solicitarModoDemo()
                    } label: {
                        Label(l10n.t(.demoLoadButton), systemImage: "sparkles.rectangle.stack")
                    }
                    .buttonStyle(.bordered)
                }
            }
        }
        .frame(maxWidth: .infinity)
        .padding(44)
        .trCard(cornerRadius: 16)
    }
}

// MARK: - Subvistas aisladas de alto rendimiento (evitan invalidaciones masivas al hacer scroll o hover)

/// Gráfico principal con capa base rasterizada en Metal (`.drawingGroup()`) separada de la capa ligera de hover/tooltip.
private struct OverviewHeroChartSection: View {
    @Environment(LocalizationManager.self) private var l10n
    @Environment(\.colorScheme) private var colorScheme

    let series: PortfolioEvolutionSeries
    let isPerf: Bool
    let yDomain: ClosedRange<Double>
    let trendColor: Color
    let investedLineColor: Color
    let benchmarkOverlay: BenchmarkOverlaySeries?
    let privacy: Bool

    @ViewState private var hoveredIndex: Int?

    private var hoveredPoint: PortfolioChartPoint? {
        guard let idx = hoveredIndex, series.points.indices.contains(idx) else { return nil }
        return series.points[idx]
    }

    var body: some View {
        if !series.hasHistory || series.points.isEmpty {
            VStack(spacing: 8) {
                Text(series.note)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 210)
            .background(Color.primary.opacity(0.03), in: RoundedRectangle(cornerRadius: 12))
        } else {
            let maxIdx = max(1, series.points.count - 1)

            ZStack(alignment: .topLeading) {
                // Capa 1 (estática): rasterizada una sola vez en GPU vía `.drawingGroup()` para scroll fluido
                OverviewStaticHeroChart(
                    series: series,
                    isPerf: isPerf,
                    maxIdx: maxIdx,
                    yDomain: yDomain,
                    trendColor: trendColor,
                    investedLineColor: investedLineColor,
                    benchmarkOverlay: benchmarkOverlay
                )
                .frame(height: 225)
                .drawingGroup()

                // Capa 2 (interactiva): solo 2 marcas (crosshair + punto) cuando hay hover, sin re-rasterizar la curva base
                Chart {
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
                                        if hoveredIndex != clamped {
                                            hoveredIndex = clamped
                                        }
                                    }
                                case .ended:
                                    if hoveredIndex != nil {
                                        hoveredIndex = nil
                                    }
                                }
                            }
                    }
                }
                .frame(height: 225)

                if let hp = hoveredPoint {
                    hoverTooltipView(for: hp)
                        .padding(8)
                        .allowsHitTesting(false)
                }
            }
            .onChange(of: series.range) { _, _ in hoveredIndex = nil }
            .onChange(of: isPerf) { _, _ in hoveredIndex = nil }
        }
    }

    private func hoverTooltipView(for pt: PortfolioChartPoint) -> some View {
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
        .background(
            colorScheme == .dark
                ? Color(nsColor: .windowBackgroundColor).opacity(0.92)
                : Color.white.opacity(0.94),
            in: RoundedRectangle(cornerRadius: 10)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 10)
                .strokeBorder(Color.primary.opacity(0.12), lineWidth: 1)
        )
    }
}

private struct OverviewStaticHeroChart: View {
    let series: PortfolioEvolutionSeries
    let isPerf: Bool
    let maxIdx: Int
    let yDomain: ClosedRange<Double>
    let trendColor: Color
    let investedLineColor: Color
    let benchmarkOverlay: BenchmarkOverlaySeries?

    var body: some View {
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
        }
        .chartXScale(domain: 0...maxIdx)
        .chartYScale(domain: yDomain)
        .chartXAxis(.hidden)
        .chartYAxis(.hidden)
        .chartLegend(.hidden)
    }
}

/// Mini-tabla de posiciones aislada con `LazyVStack` y estado de búsqueda/ordenación/hover local.
private struct OverviewMiniPositionsCard: View {
    @Environment(PortfolioCoordinator.self) private var coordinator
    @Environment(LocalizationManager.self) private var l10n

    let perfil: Perfil
    let posiciones: [PosicionAgregada]
    let privacy: Bool
    let onSelectPosition: (PosicionAgregada) -> Void

    @ViewState private var miniSearchText: String = ""
    @ViewState private var miniSortOption: DashboardPositionsSortOption = .weight

    private var filteredRows: [PosicionAgregada] {
        let q = miniSearchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let filtered: [PosicionAgregada]
        if q.isEmpty {
            filtered = posiciones
        } else {
            filtered = posiciones.filter {
                $0.nombre.lowercased().contains(q)
                    || $0.simbolo.lowercased().contains(q)
                    || $0.tickerYahoo.lowercased().contains(q)
            }
        }
        return DashboardPositionsSortOption.sort(filtered, by: miniSortOption) { pos in
            coordinator.variacionDiariaPct(para: pos.simbolo)
        }
    }

    var body: some View {
        let rows = filteredRows

        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                HStack(spacing: 6) {
                    Text(l10n.t(.dashboardPositionsTitle))
                        .font(.headline)
                    TRBadgePill(text: "\(posiciones.count)", color: .secondary)
                }

                Spacer()

                Button {
                    coordinator.openPositionsTable()
                } label: {
                    HStack(spacing: 3) {
                        Text(l10n.t(.dashboardPositionsViewAll))
                        Image(systemName: "chevron.right")
                            .font(.caption2.weight(.semibold))
                    }
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
                .onHover { hovering in
                    if hovering { NSCursor.pointingHand.push() } else { NSCursor.pop() }
                }
            }

            HStack(spacing: 10) {
                HStack(spacing: 6) {
                    Image(systemName: "magnifyingglass")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    TextField(l10n.t(.dashboardPositionsSearchPlaceholder), text: $miniSearchText)
                        .textFieldStyle(.plain)
                        .font(.subheadline)
                    if !miniSearchText.isEmpty {
                        Button {
                            miniSearchText = ""
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 8))

                Menu {
                    ForEach(DashboardPositionsSortOption.allCases) { opt in
                        Button {
                            miniSortOption = opt
                        } label: {
                            if miniSortOption == opt {
                                Label(opt.title(lang: l10n.resolved), systemImage: "checkmark")
                            } else {
                                Text(opt.title(lang: l10n.resolved))
                            }
                        }
                    }
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "arrow.up.arrow.down")
                            .font(.caption2)
                        Text(miniSortOption.title(lang: l10n.resolved))
                            .font(.caption.weight(.medium))
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 8))
                    .foregroundStyle(.secondary)
                }
                .menuStyle(.borderlessButton)
                .fixedSize()
            }

            // Cabeceras compactas
            HStack(spacing: 10) {
                Text(l10n.t(.colAsset))
                    .frame(maxWidth: .infinity, alignment: .leading)
                Text(l10n.t(.dashboardColDaily))
                    .frame(width: 66, alignment: .trailing)
                Text(l10n.t(.dashboardSortWeight))
                    .frame(width: 58, alignment: .trailing)
                Text(l10n.t(.colCurrentValue))
                    .frame(width: 96, alignment: .trailing)
                Text(l10n.t(.colReturn))
                    .frame(width: 102, alignment: .trailing)
            }
            .font(.caption2.weight(.semibold))
            .foregroundStyle(.secondary)
            .padding(.horizontal, 8)
            .padding(.top, 2)

            Divider().opacity(TRTheme.subtleDividerOpacity)

            if rows.isEmpty {
                Text(l10n.t(.dashboardPositionsNoMatches))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.vertical, 20)
            } else {
                LazyVStack(spacing: 0) {
                    ForEach(Array(rows.enumerated()), id: \.element.id) { idx, pos in
                        OverviewMiniPositionRow(
                            pos: pos,
                            dayPct: coordinator.variacionDiariaPct(para: pos.simbolo),
                            notePreview: coordinator.tieneNotaActivo(perfil: perfil, simbolo: pos.simbolo)
                                ? String(coordinator.notaActivo(perfil: perfil, simbolo: pos.simbolo)
                                    .trimmingCharacters(in: .whitespacesAndNewlines)
                                    .prefix(160))
                                : nil,
                            privacy: privacy,
                            onTap: { onSelectPosition(pos) }
                        )
                        if idx < rows.count - 1 {
                            Divider()
                                .opacity(TRTheme.subtleDividerOpacity)
                                .padding(.horizontal, 8)
                        }
                    }
                }
            }
        }
        .padding(18)
        .trCard(cornerRadius: 16, thin: true)
    }
}

/// Fila individual con estado de hover encapsulado para no re-renderizar la tabla completa al desplazar el cursor.
private struct OverviewMiniPositionRow: View {
    @Environment(LocalizationManager.self) private var l10n
    @Environment(\.colorScheme) private var colorScheme

    let pos: PosicionAgregada
    let dayPct: Double?
    let notePreview: String?
    let privacy: Bool
    let onTap: () -> Void

    @ViewState private var isHovered: Bool = false

    var body: some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 5) {
                    Text(pos.nombre)
                        .font(.subheadline.weight(.semibold))
                        .lineLimit(1)
                        .truncationMode(.tail)
                    if let notePreview {
                        Image(systemName: "note.text")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(TRTheme.emerald)
                            .help(l10n.t(.positionsHasNoteTooltipFmt, notePreview))
                    }
                }

                HStack(spacing: 5) {
                    Text(pos.tickerYahoo.isEmpty ? pos.simbolo : pos.tickerYahoo)
                        .font(.caption2.monospaced())
                        .foregroundStyle(.secondary)
                    if let fx = pos.conversionDivisaEtiqueta {
                        TRBadgePill(text: fx, color: .blue, font: .system(size: 9, weight: .semibold), horizontalPadding: 4, verticalPadding: 1)
                    }
                    if pos.factorSplitCombinado != 1 {
                        TRBadgePill(text: "Split", color: .orange, font: .system(size: 9, weight: .semibold), horizontalPadding: 4, verticalPadding: 1)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            Group {
                if let d = dayPct, d.isFinite {
                    let col = d >= 0 ? TRTheme.positive(colorScheme) : TRTheme.negative(colorScheme)
                    Text(l10n.pct(d, signed: true))
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(col)
                        .monospacedDigit()
                } else {
                    Text("—")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .frame(width: 66, alignment: .trailing)

            Text(l10n.pct(pos.pesoCarteraPct))
                .font(.caption)
                .foregroundStyle(.secondary)
                .monospacedDigit()
                .frame(width: 58, alignment: .trailing)

            Text(pos.valorActual.map { l10n.eur($0, privacy: privacy) } ?? "—")
                .font(.subheadline.weight(.semibold))
                .monospacedDigit()
                .frame(width: 96, alignment: .trailing)

            VStack(alignment: .trailing, spacing: 1) {
                if let pnl = pos.rentabilidadEur {
                    let col = pnl >= 0 ? TRTheme.positive(colorScheme) : TRTheme.negative(colorScheme)
                    Text(l10n.signedEur(pnl, privacy: privacy))
                        .font(.caption.weight(.bold))
                        .foregroundStyle(col)
                        .monospacedDigit()
                    if let pct = pos.rentabilidadPct {
                        Text(l10n.pct(pct, signed: true))
                            .font(.caption2.weight(.medium))
                            .foregroundStyle(col.opacity(0.9))
                            .monospacedDigit()
                    }
                } else {
                    Text("—")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .frame(width: 102, alignment: .trailing)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 9)
        .background(
            isHovered ? TRTheme.rowHover : Color.clear,
            in: RoundedRectangle(cornerRadius: 8)
        )
        .contentShape(Rectangle())
        .onHover { hovering in
            if isHovered != hovering {
                isHovered = hovering
            }
            if hovering { NSCursor.pointingHand.push() } else { NSCursor.pop() }
        }
        .onTapGesture {
            onTap()
        }
    }
}

/// Tarjeta de Asignación (Donut `SectorMark`) aislada y rasterizada en Metal (`.drawingGroup()`).
private struct OverviewAllocationCard: View {
    @Environment(PortfolioCoordinator.self) private var coordinator
    @Environment(LocalizationManager.self) private var l10n
    @Environment(\.colorScheme) private var colorScheme

    let resumen: ResumenCartera
    let exposure: PortfolioExposure
    let privacy: Bool

    @ViewState private var allocationTab: AllocationTab = .type

    var body: some View {
        let slices = allocationTab == .type ? exposure.byAssetType : exposure.byCurrency
        let colorFor: (String) -> Color = allocationTab == .type ? assetTypeColor(for:) : currencyColor(for:)

        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 8) {
                Text(l10n.t(.dashboardAllocationTitle))
                    .font(.subheadline.weight(.semibold))

                Spacer()

                HStack(spacing: 2) {
                    ForEach(AllocationTab.allCases) { tab in
                        let active = allocationTab == tab
                        Button {
                            allocationTab = tab
                        } label: {
                            Text(tab.title(lang: l10n.resolved))
                                .font(.caption2.weight(.semibold))
                                .padding(.horizontal, 9)
                                .padding(.vertical, 4)
                                .background(active ? Color.primary : Color.clear, in: Capsule())
                                .foregroundStyle(active ? Color(nsColor: .windowBackgroundColor) : .secondary)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(2)
                .background(Color.primary.opacity(0.06), in: Capsule())
            }

            if slices.isEmpty {
                Text(l10n.t(.dashboardAllocationEmpty))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.vertical, 32)
            } else {
                ZStack {
                    Chart(slices) { slice in
                        SectorMark(
                            angle: .value("Amount", max(0.01, slice.amountEur)),
                            innerRadius: .ratio(0.65),
                            angularInset: 1.5
                        )
                        .cornerRadius(4)
                        .foregroundStyle(colorFor(slice.id).opacity(colorScheme == .dark ? 0.9 : 0.86))
                    }
                    .chartLegend(.hidden)
                    .frame(height: 175)
                    .drawingGroup()

                    VStack(spacing: 2) {
                        Text(l10n.t(.overviewTotalWealth))
                            .font(.system(size: 10, weight: .medium))
                            .foregroundStyle(.secondary)
                        Text(resumen.valorActualTotal.map { l10n.eur($0, privacy: privacy) } ?? l10n.eur(exposure.totalValueEur, privacy: privacy))
                            .font(.subheadline.bold())
                            .monospacedDigit()
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)
                    }
                    .frame(maxWidth: 110)
                    .allowsHitTesting(false)
                }

                VStack(spacing: 7) {
                    ForEach(slices) { slice in
                        HStack(spacing: 7) {
                            Circle()
                                .fill(colorFor(slice.id))
                                .frame(width: 8, height: 8)

                            Text(slice.label)
                                .font(.caption.weight(.medium))
                                .lineLimit(1)

                            Text("(\(slice.assetCount))")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                                .monospacedDigit()

                            Spacer()

                            Text(l10n.eur(slice.amountEur, privacy: privacy))
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                                .monospacedDigit()

                            Text(l10n.pct(slice.percentage))
                                .font(.caption.weight(.bold))
                                .monospacedDigit()
                                .frame(width: 50, alignment: .trailing)
                        }
                    }
                }
            }

            Divider().opacity(TRTheme.subtleDividerOpacity)

            HStack {
                Spacer()
                Button {
                    coordinator.openPositionsMap()
                } label: {
                    HStack(spacing: 3) {
                        Text(l10n.t(.dashboardAllocationShowMore))
                        Image(systemName: "chevron.right")
                            .font(.caption2.weight(.semibold))
                    }
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
                .onHover { hovering in
                    if hovering { NSCursor.pointingHand.push() } else { NSCursor.pop() }
                }
            }
        }
        .padding(16)
        .trCard(cornerRadius: 14, thin: true)
    }

    private func currencyColor(for currency: String) -> Color {
        switch currency.uppercased() {
        case "EUR": return TRTheme.positive(colorScheme)
        case "USD": return .blue
        case "HKD": return .orange
        case "GBP": return .purple
        case "CHF": return .teal
        default: return .secondary
        }
    }

    private func assetTypeColor(for typeRaw: String) -> Color {
        switch typeRaw {
        case TipoActivoExposicion.etf.rawValue: return TRTheme.positive(colorScheme)
        case TipoActivoExposicion.acciones.rawValue: return .blue
        case TipoActivoExposicion.cripto.rawValue: return .orange
        case TipoActivoExposicion.materiasPrimas.rawValue: return .yellow
        default: return .secondary
        }
    }
}

// MARK: - Hoja de Edición Rápida de Objetivo

private struct PortfolioGoalEditorSheet: View {
    @Environment(PortfolioCoordinator.self) private var coordinator
    @Environment(LocalizationManager.self) private var l10n
    @Environment(\.dismiss) private var dismiss

    @ViewState private var nameText: String = ""
    @ViewState private var amountText: String = ""
    @ViewState private var initialized: Bool = false

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(l10n.t(.dashboardGoalSheetTitle))
                .font(.title3.bold())

            VStack(alignment: .leading, spacing: 6) {
                Text(l10n.t(.settingsGoalNameLabel))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                TextField(l10n.t(.settingsGoalNamePlaceholder), text: $nameText)
                    .textFieldStyle(.roundedBorder)
            }

            VStack(alignment: .leading, spacing: 6) {
                Text(l10n.t(.settingsGoalAmountLabel))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                HStack(spacing: 6) {
                    TextField("10000", text: $amountText)
                        .textFieldStyle(.roundedBorder)
                        .monospacedDigit()
                    Text("€")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(.secondary)
                }
            }

            Text(l10n.t(.settingsGoalHint))
                .font(.caption)
                .foregroundStyle(.secondary)

            HStack {
                if coordinator.portfolioGoalAmount > 0 {
                    Button(l10n.t(.dashboardGoalClear), role: .destructive) {
                        coordinator.portfolioGoalAmount = 0
                        coordinator.portfolioGoalName = ""
                        dismiss()
                    }
                    .buttonStyle(.bordered)
                }

                Spacer()

                Button(l10n.t(.commonCancel)) {
                    dismiss()
                }
                .keyboardShortcut(.cancelAction)

                Button(l10n.t(.commonSave)) {
                    coordinator.portfolioGoalName = nameText.trimmingCharacters(in: .whitespacesAndNewlines)
                    let trimmed = amountText.trimmingCharacters(in: .whitespacesAndNewlines)
                    if trimmed.isEmpty {
                        coordinator.portfolioGoalAmount = 0
                    } else {
                        let parsed = CSVImporter.parseNumber(trimmed)
                        coordinator.portfolioGoalAmount = (parsed.isFinite && parsed > 0) ? parsed : 0
                    }
                    dismiss()
                }
                .buttonStyle(.borderedProminent)
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(22)
        .frame(width: 390)
        .onAppear {
            if !initialized {
                initialized = true
                nameText = coordinator.portfolioGoalName
                amountText = coordinator.portfolioGoalAmount > 0
                    ? String(format: "%.0f", coordinator.portfolioGoalAmount)
                    : ""
            }
        }
    }
}
