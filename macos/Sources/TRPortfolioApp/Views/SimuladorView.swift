import AppKit
import Charts
import SwiftUI
import TRPortfolioCore

private struct SimulatorScenarioPill: Identifiable, Equatable {
    let id: String
    let title: String
    let rate: Double
}

struct SimuladorView: View {
    @Environment(PortfolioCoordinator.self) private var coordinator
    @Environment(LocalizationManager.self) private var l10n
    @Environment(\.colorScheme) private var colorScheme
    @Namespace private var scenarioNamespace

    let perfil: Perfil
    let resumen: ResumenCartera

    @ViewState private var loadedProfileID: UUID?
    @ViewState private var initialCapital: Double = 0
    @ViewState private var monthlyContribution: Double = 200
    @ViewState private var annualRatePct: Double = 7.0
    @ViewState private var years: Double = 15
    @ViewState private var adjustForInflation: Bool = false
    @ViewState private var hoveredYearIdx: Int?

    private static let defaultInflationRatePct: Double = 2.5

    private var privacy: Bool { coordinator.privacyMode }
    private var emerald: Color { TRTheme.emerald }
    private var positiveColor: Color { TRTheme.positive(colorScheme) }
    private var negativeColor: Color { TRTheme.negative(colorScheme) }
    private var contributedSlate: Color { TRTheme.contributedSlate(colorScheme) }

    private var baseline: SimulatorBaseline {
        coordinator.calcularBaselineSimulador(perfil: perfil, resumen: resumen, lang: l10n.resolved)
    }

    private var projection: SimulatorProjection {
        SimulatorEngine.computeProjection(
            initialCapital: initialCapital,
            monthlyContribution: monthlyContribution,
            annualRatePct: annualRatePct,
            years: Int(years.rounded()),
            annualInflationPct: adjustForInflation ? Self.defaultInflationRatePct : 0.0
        )
    }

    private func scenarioPills(for base: SimulatorBaseline) -> [SimulatorScenarioPill] {
        var pills: [SimulatorScenarioPill] = [
            SimulatorScenarioPill(id: "conservative", title: l10n.t(.simulatorConservative), rate: 5.0),
            SimulatorScenarioPill(id: "moderate", title: l10n.t(.simulatorModerate), rate: 7.0)
        ]
        if base.hasEnoughHistory, let realRate = base.realAnnualizedPct {
            let clamped = min(30.0, max(-10.0, (realRate * 2).rounded() / 2))
            pills.append(
                SimulatorScenarioPill(
                    id: "historical",
                    title: l10n.t(.simulatorHistoricalFmt, l10n.pct(realRate, signed: true)),
                    rate: clamped
                )
            )
        }
        return pills
    }

    private var xAxisStep: Int {
        let h = projection.horizon
        if h <= 12 { return 1 }
        if h <= 20 { return 3 }
        if h <= 35 { return 5 }
        return 10
    }

    private var xTickYears: [Int] {
        let pts = projection.points
        guard let firstY = pts.first?.calendarYear, let lastY = pts.last?.calendarYear else { return [] }
        let step = xAxisStep
        var ticks: [Int] = []
        for pt in pts {
            if step == 1 || pt.yearIndex == 0 || pt.yearIndex == projection.horizon {
                ticks.append(pt.calendarYear)
            } else if pt.yearIndex % step == 0 && (projection.horizon - pt.yearIndex) >= max(2, step / 2) {
                ticks.append(pt.calendarYear)
            }
        }
        if !ticks.contains(firstY) { ticks.insert(firstY, at: 0) }
        if !ticks.contains(lastY) { ticks.append(lastY) }
        return ticks
    }

    private func formattedMultiplier(_ mult: Double) -> String {
        guard mult.isFinite, mult > 0 else { return "×0,0" }
        let sep = l10n.resolved == .es ? "," : "."
        return "×\(String(format: "%.1f", mult).replacingOccurrences(of: ".", with: sep))"
    }

    var body: some View {
        let proj = projection
        let base = baseline
        let initSliderMax = max(100_000.0, (max(initialCapital, base.initialCapital) * 3.0 / 5000.0).rounded(.up) * 5000.0)
        let monthlySliderMax = max(3_000.0, (max(monthlyContribution, base.monthlyContribution) * 3.0 / 100.0).rounded(.up) * 100.0)
        let yearUnit = proj.horizon == 1 ? l10n.t(.simulatorYearSingular) : l10n.t(.simulatorYearPlural)

        GeometryReader { proxy in
            let isWide = proxy.size.width >= 920

            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    topHeaderBar(base: base)

                    if isWide {
                        HStack(alignment: .top, spacing: 20) {
                            controlsPanel(
                                base: base,
                                proj: proj,
                                initSliderMax: initSliderMax,
                                monthlySliderMax: monthlySliderMax,
                                yearUnit: yearUnit
                            )
                            .frame(width: 345)

                            resultsColumn(proj: proj, yearUnit: yearUnit)
                                .frame(maxWidth: .infinity)
                        }
                    } else {
                        VStack(alignment: .leading, spacing: 18) {
                            resultsColumn(proj: proj, yearUnit: yearUnit)
                            controlsPanel(
                                base: base,
                                proj: proj,
                                initSliderMax: initSliderMax,
                                monthlySliderMax: monthlySliderMax,
                                yearUnit: yearUnit
                            )
                        }
                    }
                }
                .padding(24)
            }
        }
        .navigationTitle(l10n.t(.navSimuladorFmt, perfil.nombre))
        .onAppear {
            if loadedProfileID != perfil.id {
                loadedProfileID = perfil.id
                applyBaseline(baseline)
            }
        }
        .onChange(of: perfil.id) { _, newID in
            loadedProfileID = newID
            applyBaseline(baseline)
        }
    }

    // MARK: - 1. Cabecera y Selector de Escenarios (Cápsula animada)

    private func topHeaderBar(base: SimulatorBaseline) -> some View {
        let pills = scenarioPills(for: base)

        return HStack(alignment: .center, spacing: 16) {
            VStack(alignment: .leading, spacing: 4) {
                Text(l10n.t(.simulatorTitle))
                    .font(.title2.bold())
                Text(base.realReturnNote)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer(minLength: 12)

            HStack(spacing: 10) {
                HStack(spacing: 3) {
                    ForEach(pills) { pill in
                        let isActive = abs(annualRatePct - pill.rate) < 0.05
                        Button {
                            withAnimation(.spring(response: 0.28, dampingFraction: 0.84)) {
                                annualRatePct = pill.rate
                            }
                        } label: {
                            Text(pill.title)
                                .font(.caption.weight(.semibold))
                                .monospacedDigit()
                                .padding(.horizontal, 12)
                                .padding(.vertical, 6)
                                .background {
                                    if isActive {
                                        Capsule()
                                            .fill(emerald)
                                            .matchedGeometryEffect(id: "simScenarioActive", in: scenarioNamespace)
                                    }
                                }
                                .foregroundStyle(isActive ? Color.white : .secondary)
                        }
                        .buttonStyle(.plain)
                        .onHover { hovering in
                            if hovering { NSCursor.pointingHand.push() } else { NSCursor.pop() }
                        }
                    }
                }
                .padding(3)
                .background(.ultraThinMaterial, in: Capsule())
                .overlay(
                    Capsule()
                        .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
                )

                Button {
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) {
                        applyBaseline(base)
                    }
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "arrow.counterclockwise")
                            .font(.caption.weight(.semibold))
                        Text(l10n.t(.simulatorReset))
                            .font(.caption.weight(.semibold))
                    }
                    .padding(.horizontal, 11)
                    .padding(.vertical, 6)
                    .background(.ultraThinMaterial, in: Capsule())
                    .overlay(
                        Capsule()
                            .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
                    )
                    .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
                .onHover { hovering in
                    if hovering { NSCursor.pointingHand.push() } else { NSCursor.pop() }
                }
            }
        }
    }

    // MARK: - 2. Panel de Controles (ModernSlider + Toggle Inflación)

    private func controlsPanel(
        base: SimulatorBaseline,
        proj: SimulatorProjection,
        initSliderMax: Double,
        monthlySliderMax: Double,
        yearUnit: String
    ) -> some View {
        VStack(alignment: .leading, spacing: 20) {
            HStack(spacing: 7) {
                Image(systemName: "slider.horizontal.3")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(emerald)
                Text(l10n.t(.simulatorParametersTitle))
                    .font(.subheadline.weight(.semibold))
            }

            ModernSlider(
                title: l10n.t(.simulatorInitialCapital),
                subtitle: l10n.t(.simulatorInitialCapitalSub),
                value: $initialCapital,
                range: 0...initSliderMax,
                step: 100,
                formattedValue: l10n.eur(initialCapital, privacy: privacy),
                editSuffix: "€",
                allowsDirectEdit: !privacy,
                accentColor: emerald
            )

            ModernSlider(
                title: l10n.t(.simulatorMonthlyContrib),
                subtitle: "\(l10n.eur(monthlyContribution * 12, privacy: privacy))\(l10n.t(.simulatorPerYearSuffix)) · \(base.contributionSourceLabel)",
                value: $monthlyContribution,
                range: 0...monthlySliderMax,
                step: 25,
                formattedValue: "\(l10n.eur(monthlyContribution, privacy: privacy))\(l10n.t(.simulatorPerMonthSuffix))",
                editSuffix: "€",
                allowsDirectEdit: !privacy,
                accentColor: emerald
            )

            ModernSlider(
                title: l10n.t(.simulatorExpectedReturn),
                subtitle: l10n.t(.simulatorExpectedReturnSub),
                value: $annualRatePct,
                range: -10...30,
                step: 0.5,
                formattedValue: l10n.pct(annualRatePct),
                editSuffix: "%",
                allowsDirectEdit: true,
                accentColor: emerald
            )

            ModernSlider(
                title: l10n.t(.simulatorHorizonTitle),
                subtitle: "\(l10n.t(.simulatorUntilFmt, proj.points.last?.calendarYear ?? 2040)) · \(l10n.t(.simulatorHorizonSub))",
                value: $years,
                range: 1...60,
                step: 1,
                formattedValue: "\(proj.horizon) \(yearUnit)",
                editSuffix: yearUnit,
                allowsDirectEdit: true,
                accentColor: emerald
            )

            Divider().opacity(TRTheme.subtleDividerOpacity)

            Toggle(isOn: $adjustForInflation.animation(.easeInOut(duration: 0.2))) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(l10n.t(.simulatorInflationToggle))
                        .font(.subheadline.weight(.medium))
                    Text(l10n.t(.simulatorInflationSub))
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
            .toggleStyle(.switch)
            .controlSize(.small)
            .tint(emerald)
        }
        .padding(20)
        .trCard(cornerRadius: 14)
    }

    // MARK: - 3. Columna de Resultados (Hero KPI + Barra de Proporción + Gráfico)

    private func resultsColumn(proj: SimulatorProjection, yearUnit: String) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            heroKPICard(proj: proj, yearUnit: yearUnit)
            projectionChartCard(proj: proj)

            Text(adjustForInflation
                 ? l10n.t(.simulatorInflationActiveDisclaimer)
                 : l10n.t(.simulatorDisclaimer))
                .font(.caption2)
                .foregroundStyle(.secondary)
                .padding(.horizontal, 4)
        }
    }

    private func heroKPICard(proj: SimulatorProjection, yearUnit: String) -> some View {
        let isPositiveGain = proj.compoundGain >= 0
        let gainColor = isPositiveGain ? positiveColor : negativeColor

        return VStack(alignment: .leading, spacing: 18) {
            HStack(alignment: .top, spacing: 16) {
                VStack(alignment: .leading, spacing: 5) {
                    Text(proj.inflationAdjusted ? l10n.t(.simulatorRealFinalValue) : l10n.t(.simulatorFinalValue))
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.secondary)

                    HStack(alignment: .firstTextBaseline, spacing: 12) {
                        Text(l10n.eur(proj.finalValue, privacy: privacy))
                            .font(.system(size: 36, weight: .bold))
                            .tracking(-0.8)
                            .monospacedDigit()
                            .contentTransition(.numericText())

                        if proj.wealthMultiplier > 0 {
                            TRBadgePill(
                                text: formattedMultiplier(proj.wealthMultiplier),
                                color: proj.wealthMultiplier >= 1.0 ? positiveColor : negativeColor,
                                font: .subheadline.weight(.bold),
                                horizontalPadding: 10,
                                verticalPadding: 4
                            )
                        }
                    }

                    HStack(spacing: 10) {
                        Text(l10n.t(.simulatorAfterYearsFmt, proj.horizon, yearUnit, proj.points.last?.calendarYear ?? 0))
                            .font(.caption)
                            .foregroundStyle(.secondary)

                        if proj.inflationAdjusted {
                            TRBadgePill(
                                text: l10n.t(.simulatorNominalCompareFmt, l10n.eur(proj.finalNominalValue, privacy: privacy)),
                                color: .secondary,
                                font: .caption2.weight(.semibold),
                                horizontalPadding: 8,
                                verticalPadding: 3
                            )
                        }
                    }
                }

                Spacer()
            }

            // Barra de proporción horizontal integrada: Capital aportado vs Interés compuesto
            VStack(alignment: .leading, spacing: 10) {
                GeometryReader { geo in
                    let totalW = max(1, geo.size.width)
                    let contribRatio = min(1.0, max(0.0, proj.contributedSharePct / 100.0))
                    let interestRatio = min(1.0, max(0.0, proj.compoundSharePct / 100.0))
                    let hasBoth = contribRatio > 0.01 && interestRatio > 0.01

                    HStack(spacing: hasBoth ? 3 : 0) {
                        if contribRatio > 0 {
                            Capsule()
                                .fill(
                                    LinearGradient(
                                        colors: [contributedSlate.opacity(0.82), contributedSlate],
                                        startPoint: .leading,
                                        endPoint: .trailing
                                    )
                                )
                                .frame(width: max(6, totalW * contribRatio - (hasBoth ? 1.5 : 0)))
                        }
                        if interestRatio > 0 {
                            Capsule()
                                .fill(
                                    LinearGradient(
                                        colors: [emerald.opacity(0.86), emerald],
                                        startPoint: .leading,
                                        endPoint: .trailing
                                    )
                                )
                                .frame(width: max(6, totalW * interestRatio - (hasBoth ? 1.5 : 0)))
                        }
                    }
                    .animation(.easeInOut(duration: 0.25), value: contribRatio)
                }
                .frame(height: 10)
                .background(Color.primary.opacity(0.07), in: Capsule())

                HStack(alignment: .top, spacing: 20) {
                    // Desglose Capital aportado
                    VStack(alignment: .leading, spacing: 3) {
                        HStack(spacing: 6) {
                            Circle()
                                .fill(contributedSlate)
                                .frame(width: 8, height: 8)
                            Text(l10n.t(.simulatorTotalContributed))
                                .font(.caption.weight(.medium))
                                .foregroundStyle(.secondary)
                            Text("· \(l10n.pct(proj.contributedSharePct))")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(contributedSlate)
                                .monospacedDigit()
                        }
                        Text(l10n.eur(proj.finalContributed, privacy: privacy))
                            .font(.headline.bold())
                            .monospacedDigit()
                        Text(l10n.t(.simulatorInitialPlusFmt, l10n.eur(max(0, proj.finalContributed - initialCapital), privacy: privacy)))
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                            .monospacedDigit()
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)

                    // Desglose Interés compuesto
                    VStack(alignment: .leading, spacing: 3) {
                        HStack(spacing: 6) {
                            Circle()
                                .fill(gainColor)
                                .frame(width: 8, height: 8)
                            Text(l10n.t(.simulatorCompoundGain))
                                .font(.caption.weight(.medium))
                                .foregroundStyle(.secondary)
                            if proj.compoundSharePct > 0 {
                                Text("· \(l10n.pct(proj.compoundSharePct))")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(gainColor)
                                    .monospacedDigit()
                            }
                        }
                        Text(l10n.signedEur(proj.compoundGain, privacy: privacy))
                            .font(.headline.bold())
                            .foregroundStyle(gainColor)
                            .monospacedDigit()
                        Text(l10n.t(.simulatorOverContributedFmt, l10n.pct(proj.compoundGainPct, signed: true)))
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                            .monospacedDigit()
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
        .padding(20)
        .trCard(cornerRadius: 14)
    }

    // MARK: - 4. Gráfico de Proyección Interactivo (Swift Charts)

    private func projectionChartCard(proj: SimulatorProjection) -> some View {
        let isPositive = proj.compoundGain >= 0
        let topAccent = isPositive ? emerald : negativeColor

        return VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 14) {
                legendItem(color: contributedSlate, title: l10n.t(.simulatorLegendContributed))
                legendItem(color: topAccent, title: l10n.t(.simulatorLegendInterest))

                if proj.inflationAdjusted {
                    HStack(spacing: 6) {
                        Rectangle()
                            .fill(Color.secondary.opacity(0.65))
                            .frame(width: 14, height: 1.5)
                        Text(l10n.t(.simulatorLegendNominal))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }

                Spacer()
            }

            GeometryReader { outerGeo in
                let hoverOnRightHalf: Bool = {
                    guard let idx = hoveredYearIdx, proj.points.count > 1 else { return false }
                    return Double(idx) / Double(proj.points.count - 1) > 0.58
                }()

                ZStack(alignment: hoverOnRightHalf ? .topLeading : .topTrailing) {
                    Chart {
                        // 1. Área inferior: Capital aportado (azul-grisáceo sutil)
                        ForEach(proj.points) { pt in
                            AreaMark(
                                x: .value("Year", pt.calendarYear),
                                yStart: .value("Base", 0.0),
                                yEnd: .value("Contributed", pt.capitalAportado),
                                series: .value("Area", "Contributed")
                            )
                            .foregroundStyle(
                                LinearGradient(
                                    colors: [contributedSlate.opacity(colorScheme == .dark ? 0.30 : 0.24), contributedSlate.opacity(0.04)],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            )

                            LineMark(
                                x: .value("Year", pt.calendarYear),
                                y: .value("ContributedLine", pt.capitalAportado),
                                series: .value("Line", "Contributed")
                            )
                            .foregroundStyle(contributedSlate.opacity(0.85))
                            .lineStyle(StrokeStyle(lineWidth: 1.5, dash: [4, 3]))
                        }

                        // 2. Área superior: Beneficio por interés compuesto (verde esmeralda con degradado vertical suave)
                        ForEach(proj.points) { pt in
                            let lowY = min(pt.capitalAportado, pt.valorProyectado)
                            let highY = max(pt.capitalAportado, pt.valorProyectado)

                            AreaMark(
                                x: .value("Year", pt.calendarYear),
                                yStart: .value("InterestStart", lowY),
                                yEnd: .value("InterestEnd", highY),
                                series: .value("Area", "Interest")
                            )
                            .foregroundStyle(
                                LinearGradient(
                                    colors: [topAccent.opacity(colorScheme == .dark ? 0.36 : 0.28), topAccent.opacity(0.05)],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            )

                            LineMark(
                                x: .value("Year", pt.calendarYear),
                                y: .value("TotalLine", pt.valorProyectado),
                                series: .value("Line", "Projected")
                            )
                            .foregroundStyle(topAccent)
                            .lineStyle(StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
                        }

                        // 3. Línea nominal comparativa cuando el ajuste por inflación está activo
                        if proj.inflationAdjusted {
                            ForEach(proj.points) { pt in
                                LineMark(
                                    x: .value("Year", pt.calendarYear),
                                    y: .value("Nominal", pt.valorNominal),
                                    series: .value("Line", "Nominal")
                                )
                                .foregroundStyle(Color.secondary.opacity(0.6))
                                .lineStyle(StrokeStyle(lineWidth: 1.5, dash: [5, 4]))
                            }
                        }

                        // 4. Indicadores de hover interactivo (línea vertical punteada + puntos duales)
                        if let idx = hoveredYearIdx, proj.points.indices.contains(idx) {
                            let hp = proj.points[idx]
                            RuleMark(x: .value("Hover", hp.calendarYear))
                                .foregroundStyle(Color.primary.opacity(0.32))
                                .lineStyle(StrokeStyle(lineWidth: 1.1, dash: [4, 4]))

                            PointMark(
                                x: .value("Hover", hp.calendarYear),
                                y: .value("HoverContrib", hp.capitalAportado)
                            )
                            .symbolSize(38)
                            .foregroundStyle(contributedSlate)

                            PointMark(
                                x: .value("Hover", hp.calendarYear),
                                y: .value("HoverTotal", hp.valorProyectado)
                            )
                            .symbolSize(58)
                            .foregroundStyle(topAccent)
                        }
                    }
                    .chartXScale(domain: (proj.points.first?.calendarYear ?? 2027)...(proj.points.last?.calendarYear ?? 2042))
                    .chartXAxis {
                        AxisMarks(values: xTickYears) { value in
                            AxisValueLabel {
                                if let yr = value.as(Int.self) {
                                    Text(String(yr))
                                        .font(.caption2)
                                        .foregroundStyle(.secondary)
                                        .monospacedDigit()
                                }
                            }
                        }
                    }
                    .chartYAxis {
                        AxisMarks(position: .leading) { value in
                            AxisGridLine(stroke: StrokeStyle(lineWidth: 0.6))
                                .foregroundStyle(Color.primary.opacity(0.06))
                            AxisValueLabel {
                                if let v = value.as(Double.self) {
                                    Text(compactAxisEUR(v))
                                        .font(.caption2)
                                        .foregroundStyle(.secondary)
                                        .monospacedDigit()
                                }
                            }
                        }
                    }
                    .chartLegend(.hidden)
                    .chartOverlay { proxy in
                        GeometryReader { geo in
                            Rectangle()
                                .fill(.clear)
                                .contentShape(Rectangle())
                                .onContinuousHover { phase in
                                    switch phase {
                                    case .active(let loc):
                                        guard let frame = proxy.plotFrame, let startY = proj.points.first?.calendarYear else { return }
                                        let xPos = loc.x - geo[frame].origin.x
                                        if let rawYear: Double = proxy.value(atX: xPos) {
                                            let idx = min(max(0, Int(rawYear.rounded()) - startY), proj.points.count - 1)
                                            hoveredYearIdx = idx
                                        }
                                    case .ended:
                                        hoveredYearIdx = nil
                                    }
                                }
                        }
                    }

                    // Tooltip flotante cristalino con desglose exacto del año
                    if let idx = hoveredYearIdx, proj.points.indices.contains(idx) {
                        let hp = proj.points[idx]
                        hoverTooltipCard(for: hp, inflationAdjusted: proj.inflationAdjusted)
                            .padding(.top, 6)
                            .padding(.horizontal, 12)
                            .allowsHitTesting(false)
                    }
                }
                .frame(width: outerGeo.size.width, height: outerGeo.size.height)
            }
            .frame(height: 300)
        }
        .padding(20)
        .trCard(cornerRadius: 14)
    }

    private func hoverTooltipCard(for pt: SimulatorPoint, inflationAdjusted: Bool) -> some View {
        let gainColor = pt.beneficioCompuesto >= 0 ? positiveColor : negativeColor

        return VStack(alignment: .leading, spacing: 6) {
            Text(pt.yearIndex == 0
                 ? l10n.t(.simulatorTooltipTodayFmt, pt.calendarYear)
                 : l10n.t(.simulatorTooltipYearFmt, pt.calendarYear, pt.yearIndex))
                .font(.caption2.weight(.bold))
                .foregroundStyle(.secondary)

            VStack(spacing: 4) {
                tooltipRow(
                    dotColor: contributedSlate,
                    label: l10n.t(.simulatorTooltipColContributed),
                    value: l10n.eur(pt.capitalAportado, privacy: privacy),
                    valueColor: .primary
                )
                tooltipRow(
                    dotColor: gainColor,
                    label: l10n.t(.simulatorTooltipColInterest),
                    value: l10n.signedEur(pt.beneficioCompuesto, privacy: privacy),
                    valueColor: gainColor
                )

                Divider().opacity(TRTheme.subtleDividerOpacity)

                tooltipRow(
                    dotColor: nil,
                    label: l10n.t(.simulatorTooltipColTotal),
                    value: l10n.eur(pt.valorProyectado, privacy: privacy),
                    valueColor: .primary,
                    bold: true
                )

                if inflationAdjusted && pt.yearIndex > 0 {
                    tooltipRow(
                        dotColor: nil,
                        label: l10n.t(.simulatorTooltipColNominal),
                        value: l10n.eur(pt.valorNominal, privacy: privacy),
                        valueColor: .secondary
                    )
                }
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .frame(minWidth: 185)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 11, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .strokeBorder(
                    LinearGradient(
                        colors: [Color.white.opacity(colorScheme == .dark ? 0.16 : 0.7), Color.primary.opacity(0.06)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 1
                )
        )
        .shadow(color: Color.black.opacity(colorScheme == .dark ? 0.30 : 0.10), radius: 10, x: 0, y: 4)
    }

    private func tooltipRow(
        dotColor: Color?,
        label: String,
        value: String,
        valueColor: Color,
        bold: Bool = false
    ) -> some View {
        HStack(spacing: 8) {
            HStack(spacing: 5) {
                if let dotColor {
                    Circle()
                        .fill(dotColor)
                        .frame(width: 6, height: 6)
                }
                Text(label)
                    .font(.caption2.weight(bold ? .semibold : .regular))
                    .foregroundStyle(bold ? .primary : .secondary)
            }
            Spacer(minLength: 10)
            Text(value)
                .font(.caption.weight(bold ? .bold : .semibold))
                .foregroundStyle(valueColor)
                .monospacedDigit()
        }
    }

    private func legendItem(color: Color, title: String) -> some View {
        HStack(spacing: 6) {
            Circle()
                .fill(color)
                .frame(width: 8, height: 8)
            Text(title)
                .font(.caption.weight(.medium))
                .foregroundStyle(.secondary)
        }
    }

    private func applyBaseline(_ base: SimulatorBaseline) {
        initialCapital = base.initialCapital
        monthlyContribution = base.monthlyContribution
        annualRatePct = base.defaultRatePct
        years = Double(base.defaultYears)
        hoveredYearIdx = nil
    }

    private func compactAxisEUR(_ v: Double) -> String {
        if privacy { return "••• €" }
        let sep = l10n.resolved == .es ? "," : "."
        let absV = abs(v)
        if absV >= 1_000_000 {
            return "\(String(format: "%.1f", v / 1_000_000).replacingOccurrences(of: ".", with: sep)) M€"
        }
        if absV >= 1_000 {
            return "\(String(format: absV >= 10_000 ? "%.0f" : "%.1f", v / 1_000).replacingOccurrences(of: ".", with: sep)) k€"
        }
        return "\(Int(v.rounded())) €"
    }
}
