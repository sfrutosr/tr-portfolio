import Charts
import SwiftUI
import TRPortfolioCore

struct SimuladorView: View {
    @Environment(PortfolioCoordinator.self) private var coordinator
    @Environment(\.colorScheme) private var colorScheme

    let perfil: Perfil
    let resumen: ResumenCartera

    @ViewState private var loadedProfileID: UUID?
    @ViewState private var initialCapital: Double = 0
    @ViewState private var monthlyContribution: Double = 200
    @ViewState private var annualRatePct: Double = 7.0
    @ViewState private var years: Double = 15
    @ViewState private var hoveredYearIdx: Int?

    private var accentGreen: Color {
        colorScheme == .dark
            ? Color(red: 0.0, green: 0.706, blue: 0.392)
            : Color(red: 0.0, green: 0.600, blue: 0.333)
    }

    private var contributedLineColor: Color {
        colorScheme == .dark
            ? Color.white.opacity(0.48)
            : Color.black.opacity(0.38)
    }

    private var baseline: SimulatorBaseline {
        coordinator.calcularBaselineSimulador(perfil: perfil, resumen: resumen)
    }

    private var projection: SimulatorProjection {
        SimulatorEngine.computeProjection(
            initialCapital: initialCapital,
            monthlyContribution: monthlyContribution,
            annualRatePct: annualRatePct,
            years: Int(years.rounded())
        )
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

    var body: some View {
        let proj = projection
        let base = baseline
        let initSliderMax = max(100_000.0, (max(initialCapital, base.initialCapital) * 3.0 / 5000.0).rounded(.up) * 5000.0)
        let monthlySliderMax = max(3000.0, (max(monthlyContribution, base.monthlyContribution) * 3.0 / 100.0).rounded(.up) * 100.0)

        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                // Cabecera y escenarios rápidos
                HStack(alignment: .center) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Simulador y proyección de cartera (1 a 60 años)")
                            .font(.title3.bold())
                        Text(base.realReturnNote)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }

                    Spacer()

                    HStack(spacing: 6) {
                        scenarioButton("Conservador 5 %", rate: 5.0)
                        scenarioButton("Moderado 7 %", rate: 7.0)
                        if base.hasEnoughHistory, let realRate = base.realAnnualizedPct {
                            let clamped = min(30.0, max(-10.0, (realRate * 2).rounded() / 2))
                            scenarioButton("Histórico (\(TRFormatters.formatPercent(realRate, signed: true)))", rate: clamped)
                        }
                        Button("Restablecer") {
                            applyBaseline(base)
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                    }
                }

                // Grid principal: controles a la izquierda, KPIs + Swift Charts a la derecha
                HStack(alignment: .top, spacing: 18) {
                    // Panel de controles
                    VStack(alignment: .leading, spacing: 16) {
                        controlBlock(
                            title: "Capital inicial (€)",
                            valueText: TRFormatters.formatEUR(initialCapital),
                            subtitle: "Precargado con el patrimonio actual del perfil"
                        ) {
                            HStack(spacing: 8) {
                                Slider(value: $initialCapital, in: 0...initSliderMax, step: 100)
                                TextField("0", value: $initialCapital, format: .number.precision(.fractionLength(0...2)))
                                    .textFieldStyle(.roundedBorder)
                                    .monospacedDigit()
                                    .frame(width: 92)
                            }
                        }

                        controlBlock(
                            title: "Aportación mensual (€)",
                            valueText: "\(TRFormatters.formatEUR(monthlyContribution))/mes",
                            subtitle: "\(TRFormatters.formatEUR(monthlyContribution * 12))/año · \(base.contributionSourceLabel)"
                        ) {
                            HStack(spacing: 8) {
                                Slider(value: $monthlyContribution, in: 0...monthlySliderMax, step: 25)
                                TextField("200", value: $monthlyContribution, format: .number.precision(.fractionLength(0...2)))
                                    .textFieldStyle(.roundedBorder)
                                    .monospacedDigit()
                                    .frame(width: 92)
                            }
                        }

                        controlBlock(
                            title: "Rentabilidad anual esperada (%)",
                            valueText: TRFormatters.formatPercent(annualRatePct),
                            subtitle: "Capitalización mensual compuesta"
                        ) {
                            HStack(spacing: 8) {
                                Slider(value: $annualRatePct, in: -10...30, step: 0.5)
                                Stepper("", value: $annualRatePct, in: -10...30, step: 0.5)
                                    .labelsHidden()
                            }
                        }

                        controlBlock(
                            title: "Horizonte temporal (1–60 años)",
                            valueText: "\(proj.horizon) \(proj.horizon == 1 ? "año" : "años") (hasta \(proj.points.last?.calendarYear ?? 2040))",
                            subtitle: "Ajusta el horizonte hasta 60 años"
                        ) {
                            HStack(spacing: 8) {
                                Slider(value: $years, in: 1...60, step: 1)
                                Stepper("", value: $years, in: 1...60, step: 1)
                                    .labelsHidden()
                            }
                        }
                    }
                    .padding(18)
                    .frame(width: 335)
                    .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 14))
                    .overlay(
                        RoundedRectangle(cornerRadius: 14)
                            .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
                    )

                    // Panel derecho: KPIs + Gráfico Swift Charts
                    VStack(alignment: .leading, spacing: 14) {
                        HStack(spacing: 12) {
                            simKPICard(
                                title: "Valor final estimado",
                                value: TRFormatters.formatEUR(proj.finalValue),
                                color: .primary,
                                subtitle: "al cabo de \(proj.horizon) \(proj.horizon == 1 ? "año" : "años") (\(proj.points.last?.calendarYear ?? 0))"
                            )
                            simKPICard(
                                title: "Total aportado",
                                value: TRFormatters.formatEUR(proj.finalContributed),
                                color: .primary,
                                subtitle: "Inicial + \(TRFormatters.formatEUR(max(0, proj.finalContributed - initialCapital)))"
                            )
                            simKPICard(
                                title: "Beneficio interés compuesto",
                                value: TRFormatters.formatSignedEUR(proj.compoundGain),
                                color: proj.compoundGain >= 0 ? accentGreen : Color.red,
                                subtitle: "\(TRFormatters.formatPercent(proj.compoundGainPct, signed: true)) sobre aportado"
                            )
                        }

                        // Gráfico Swift Charts interactivo
                        ZStack(alignment: .topLeading) {
                            Chart {
                                ForEach(proj.points) { pt in
                                    LineMark(
                                        x: .value("Año", pt.calendarYear),
                                        y: .value("Proyectado", pt.valorProyectado),
                                        series: .value("Serie", "Valor proyectado")
                                    )
                                    .foregroundStyle(accentGreen)
                                    .lineStyle(StrokeStyle(lineWidth: 2.4))

                                    AreaMark(
                                        x: .value("Año", pt.calendarYear),
                                        y: .value("Proyectado", pt.valorProyectado)
                                    )
                                    .foregroundStyle(
                                        LinearGradient(
                                            colors: [accentGreen.opacity(0.16), .clear],
                                            startPoint: .top,
                                            endPoint: .bottom
                                        )
                                    )

                                    LineMark(
                                        x: .value("Año", pt.calendarYear),
                                        y: .value("Aportado", pt.capitalAportado),
                                        series: .value("Serie", "Capital aportado")
                                    )
                                    .foregroundStyle(contributedLineColor)
                                    .lineStyle(StrokeStyle(lineWidth: 1.6, dash: [5, 4]))
                                }

                                if let idx = hoveredYearIdx, proj.points.indices.contains(idx) {
                                    let hp = proj.points[idx]
                                    RuleMark(x: .value("Hover", hp.calendarYear))
                                        .foregroundStyle(Color.primary.opacity(0.22))
                                        .lineStyle(StrokeStyle(lineWidth: 1))

                                    PointMark(
                                        x: .value("Hover", hp.calendarYear),
                                        y: .value("ValorHover", hp.valorProyectado)
                                    )
                                    .symbolSize(46)
                                    .foregroundStyle(accentGreen)
                                }
                            }
                            .chartXScale(domain: (proj.points.first?.calendarYear ?? 2026)...(proj.points.last?.calendarYear ?? 2041))
                            .chartXAxis {
                                AxisMarks(values: xTickYears) { value in
                                    AxisValueLabel {
                                        if let yr = value.as(Int.self) {
                                            Text(String(yr))
                                                .font(.caption2)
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
                                                .monospacedDigit()
                                        }
                                    }
                                }
                            }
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
                            .frame(height: 280)

                            if let idx = hoveredYearIdx, proj.points.indices.contains(idx) {
                                let hp = proj.points[idx]
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(hp.yearIndex == 0 ? "\(hp.calendarYear) (Hoy)" : "\(hp.calendarYear) · Año \(hp.yearIndex)")
                                        .font(.caption2.weight(.semibold))
                                        .foregroundStyle(.secondary)
                                    Text("Proyectado: \(TRFormatters.formatEUR(hp.valorProyectado))")
                                        .font(.caption.bold())
                                        .monospacedDigit()
                                    Text("Aportado: \(TRFormatters.formatEUR(hp.capitalAportado))")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                        .monospacedDigit()
                                    Text("Interés compuesto: \(TRFormatters.formatSignedEUR(hp.beneficioCompuesto))")
                                        .font(.caption.weight(.semibold))
                                        .foregroundStyle(hp.beneficioCompuesto >= 0 ? accentGreen : .red)
                                        .monospacedDigit()
                                }
                                .padding(10)
                                .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 10))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 10)
                                        .strokeBorder(Color.primary.opacity(0.1), lineWidth: 1)
                                )
                                .padding(8)
                                .allowsHitTesting(false)
                            }
                        }
                        .padding(16)
                        .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 14))
                        .overlay(
                            RoundedRectangle(cornerRadius: 14)
                                .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
                        )

                        Text("Simulación teórica basada en rentabilidad anual constante con capitalización mensual. No incluye impuestos ni inflación.")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            .padding(24)
        }
        .navigationTitle("Simulador · \(perfil.nombre)")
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

    private func applyBaseline(_ base: SimulatorBaseline) {
        initialCapital = base.initialCapital
        monthlyContribution = base.monthlyContribution
        annualRatePct = base.defaultRatePct
        years = Double(base.defaultYears)
        hoveredYearIdx = nil
    }

    private func scenarioButton(_ title: String, rate: Double) -> some View {
        let isActive = abs(annualRatePct - rate) < 0.05
        return Button(title) {
            annualRatePct = rate
        }
        .buttonStyle(.bordered)
        .tint(isActive ? accentGreen : nil)
        .controlSize(.small)
    }

    private func controlBlock<Content: View>(
        title: String,
        valueText: String,
        subtitle: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(title)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                Spacer()
                Text(valueText)
                    .font(.caption.bold())
                    .monospacedDigit()
            }
            content()
            Text(subtitle)
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
    }

    private func simKPICard(title: String, value: String, color: Color, subtitle: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.title3.bold())
                .foregroundStyle(color)
                .monospacedDigit()
            Text(subtitle)
                .font(.caption2)
                .foregroundStyle(.secondary)
                .monospacedDigit()
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 12))
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
        )
    }

    private func compactAxisEUR(_ v: Double) -> String {
        let absV = abs(v)
        if absV >= 1_000_000 {
            return "\(String(format: "%.1f", v / 1_000_000).replacingOccurrences(of: ".", with: ",")) M€"
        }
        if absV >= 1_000 {
            return "\(String(format: absV >= 10_000 ? "%.0f" : "%.1f", v / 1_000).replacingOccurrences(of: ".", with: ",")) k€"
        }
        return "\(Int(v.rounded())) €"
    }
}
