import Charts
import SwiftUI
import TRPortfolioCore

struct OverviewView: View {
    @Environment(PortfolioCoordinator.self) private var coordinator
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
        .navigationTitle("Resumen · \(perfil.nombre)")
    }

    // MARK: - Hero Card (Trade Republic Minimalist)

    private var heroCard: some View {
        VStack(alignment: .leading, spacing: 18) {
            // Cabecera KPI superior
            HStack(alignment: .top, spacing: 24) {
                VStack(alignment: .leading, spacing: 5) {
                    Text("Patrimonio total · Valor actual")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)

                    Text(resumen.valorActualTotal.map { TRFormatters.formatEUR($0, privacy: privacy) } ?? "—")
                        .font(.system(size: 40, weight: .bold))
                        .tracking(-0.8)
                        .monospacedDigit()

                    // Variación real del rango seleccionado (descontando aportaciones DCA)
                    if series.hasHistory, let deltaEur = series.deltaEur {
                        HStack(spacing: 6) {
                            Image(systemName: deltaEur >= 0 ? "arrow.up.right" : "arrow.down.right")
                                .font(.caption.bold())
                            Text(TRFormatters.formatSignedEUR(deltaEur, privacy: privacy))
                                .font(.title3.weight(.bold))
                                .monospacedDigit()
                            if let pct = series.deltaPct {
                                Text("(\(TRFormatters.formatPercent(pct, signed: true)))")
                                    .font(.headline.weight(.semibold))
                                    .monospacedDigit()
                            }
                            Text("· \(series.range.descripcion)")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                        .foregroundStyle(trendColor)
                        .padding(.top, 2)
                    } else if let pnl = resumen.rentabilidadNoRealizadaEur {
                        HStack(spacing: 6) {
                            Image(systemName: pnl >= 0 ? "arrow.up.right" : "arrow.down.right")
                                .font(.caption.bold())
                            Text(TRFormatters.formatSignedEUR(pnl, privacy: privacy))
                                .font(.title3.weight(.bold))
                                .monospacedDigit()
                            if let pct = resumen.rentabilidadNoRealizadaPct {
                                Text("(\(TRFormatters.formatPercent(pct, signed: true)))")
                                    .font(.headline.weight(.semibold))
                                    .monospacedDigit()
                            }
                        }
                        .foregroundStyle(trendColor)
                        .padding(.top, 2)
                    } else {
                        Text("Pulsa «Actualizar precios» para valorar tu cartera")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .padding(.top, 2)
                    }

                    // Línea discreta con rentabilidad histórica total
                    if let totalPnL = resumen.rentabilidadNoRealizadaEur {
                        let totCol = totalPnL >= 0 ? TRTheme.positive(colorScheme) : TRTheme.negative(colorScheme)
                        HStack(spacing: 5) {
                            Text("Total histórico:")
                                .foregroundStyle(.secondary)
                            Text(TRFormatters.formatSignedEUR(totalPnL, privacy: privacy))
                                .fontWeight(.semibold)
                                .foregroundStyle(totCol)
                                .monospacedDigit()
                            if let totPct = resumen.rentabilidadNoRealizadaPct {
                                Text("(\(TRFormatters.formatPercent(totPct, signed: true)))")
                                    .foregroundStyle(totCol)
                                    .monospacedDigit()
                            }
                        }
                        .font(.caption)
                        .padding(.top, 2)
                    }
                }

                Spacer()

                // Bloque derecho: Capital invertido + compras + badge XIRR
                VStack(alignment: .trailing, spacing: 6) {
                    Text("Capital invertido")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text(TRFormatters.formatEUR(resumen.capitalInvertidoTotal, privacy: privacy))
                        .font(.title2.bold())
                        .monospacedDigit()
                    Text("\(resumen.numeroCompras) \(resumen.numeroCompras == 1 ? "compra" : "compras") · \(resumen.posiciones.count) activos")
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

            // Gráfico Swift Charts interactivo
            heroChartSection

            // Pie del gráfico: Rangos a la izquierda, leyenda + selector Rendimiento / Valor total a la derecha
            HStack(spacing: 12) {
                HStack(spacing: 4) {
                    ForEach(HeroChartRange.allCases) { range in
                        let isSelected = coordinator.heroRange == range
                        Button {
                            hoveredIndex = nil
                            coordinator.heroRange = range
                        } label: {
                            Text(range.pillLabel)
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
                                Text("\(bench.option.titulo) (\(TRFormatters.formatPercent(bench.totalReturnPct, signed: true)))")
                                    .font(.caption2.weight(.medium))
                                    .foregroundStyle(.secondary)
                                    .monospacedDigit()
                            }
                        }

                        // Selector discreto de benchmark (solo rangos diarios)
                        if !series.isIntraday {
                            Menu {
                                ForEach(BenchmarkOption.allCases) { opt in
                                    Button {
                                        coordinator.seleccionarBenchmark(opt)
                                    } label: {
                                        if coordinator.selectedBenchmark == opt {
                                            Label(opt.titulo, systemImage: "checkmark")
                                        } else {
                                            Text(opt.titulo)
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
                                         ? "Benchmark"
                                         : "vs \(coordinator.selectedBenchmark.titulo)")
                                        .font(.caption.weight(.medium))
                                }
                                .padding(.horizontal, 9)
                                .padding(.vertical, 4)
                                .background(Color.primary.opacity(0.06), in: Capsule())
                                .foregroundStyle(.secondary)
                            }
                            .menuStyle(.borderlessButton)
                            .fixedSize()
                            .help("Superponer un índice de referencia normalizado al inicio del rango")
                        }
                    }

                    HStack(spacing: 2) {
                        ForEach(HeroChartMode.allCases) { mode in
                            let active = coordinator.heroChartMode == mode
                            Button {
                                hoveredIndex = nil
                                coordinator.heroChartMode = mode
                            } label: {
                                Text(mode.titulo)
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
                text: "TIR (XIRR): \(TRFormatters.formatPercent(rate, signed: true)) anual",
                color: col,
                font: .caption.weight(.semibold),
                horizontalPadding: 10,
                verticalPadding: 4
            )
            .help("XIRR: rentabilidad anualizada personal ponderada por dinero sobre tus flujos de caja (\(xirr.spanDays) días de histórico).")
        } else if xirr.reason == "short_history" && resumen.valorActualTotal != nil {
            TRBadgePill(
                text: "TIR (XIRR): < 30 días",
                color: .secondary,
                font: .caption.weight(.medium),
                horizontalPadding: 10,
                verticalPadding: 4
            )
            .help("Se necesitan al menos 30 días de histórico para anualizar la rentabilidad (XIRR).")
        }
    }

    @ViewBuilder
    private var drawdownBadgeView: some View {
        let dd = resumen.drawdown
        if dd.hasData, let maxDD = dd.maxDrawdownPct, maxDD.isFinite {
            let curDD = dd.currentDrawdownPct ?? 0
            let statusPart = dd.isAtAllTimeHigh
                ? "ATH"
                : "Actual \(TRFormatters.formatPercent(curDD))"
            let badgeText = "Max DD: \(TRFormatters.formatPercent(maxDD)) · \(statusPart)"
            let badgeColor: Color = dd.isAtAllTimeHigh
                ? TRTheme.positive(colorScheme)
                : (abs(curDD) >= 10.0 ? TRTheme.negative(colorScheme) : .orange)
            let rangeInfo: String = {
                if let p = dd.peakDateISO, let t = dd.troughDateISO {
                    return " (pico \(TRFormatters.formatISODateToES(p)) → valle \(TRFormatters.formatISODateToES(t)))"
                }
                return ""
            }()
            let recoveryInfo = dd.isAtAllTimeHigh
                ? "Tu cartera está actualmente en máximos históricos (ATH)."
                : "Caída actual desde el máximo histórico (ATH): \(TRFormatters.formatPercent(curDD))."

            TRBadgePill(
                text: badgeText,
                color: badgeColor,
                font: .caption.weight(.semibold),
                horizontalPadding: 10,
                verticalPadding: 4
            )
            .help("Drawdown máximo histórico: \(TRFormatters.formatPercent(maxDD))\(rangeInfo) calculado sobre la curva TWR sin efecto DCA. \(recoveryInfo)")
        }
    }

    @ViewBuilder
    private var twrBadgeView: some View {
        let twr = resumen.twr
        if let cum = twr.cumulativePct, cum.isFinite {
            let col = cum >= 0 ? TRTheme.positive(colorScheme) : TRTheme.negative(colorScheme)
            let annDetail: String = {
                if let ann = twr.annualizedPct, ann.isFinite {
                    return " (\(TRFormatters.formatPercent(ann, signed: true)) anualizado)"
                }
                return ""
            }()
            TRBadgePill(
                text: "TWR: \(TRFormatters.formatPercent(cum, signed: true))",
                color: col,
                font: .caption.weight(.semibold),
                horizontalPadding: 10,
                verticalPadding: 4
            )
            .help("TWR (Time-Weighted Return)\(annDetail): rendimiento real de tus activos independiente del ritmo de tus aportaciones. A diferencia de la XIRR (ponderada por dinero), elimina el efecto del calendario de compras.")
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
                    // Línea de referencia horizontal punteada (0 € en Rendimiento; apertura en 1D Valor total)
                    if isPerf {
                        RuleMark(y: .value("Cero", 0.0))
                            .foregroundStyle(TRTheme.referenceLine)
                            .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
                    } else if series.isIntraday, let startV = series.startValue {
                        RuleMark(y: .value("Apertura", startV))
                            .foregroundStyle(TRTheme.referenceLine)
                            .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
                    }

                    // Línea gris sutil del benchmark normalizado al inicio del rango
                    if let bench = benchmarkOverlay {
                        ForEach(bench.points) { bPt in
                            let byVal = isPerf ? bPt.equivalentGainEur : bPt.equivalentTotalEur
                            LineMark(
                                x: .value("Índice", bPt.index),
                                y: .value("Benchmark", byVal),
                                series: .value("Serie", "Benchmark")
                            )
                            .foregroundStyle(Color.secondary.opacity(0.55))
                            .lineStyle(StrokeStyle(lineWidth: 1.4, dash: [3, 3]))
                        }
                    }

                    // Segunda línea gris discontinua: Capital invertido acumulado (solo en Valor total diario)
                    if !isPerf && !series.isIntraday {
                        ForEach(series.points) { pt in
                            LineMark(
                                x: .value("Índice", pt.index),
                                y: .value("Invertido", pt.capitalInvertido),
                                series: .value("Serie", "Invertido")
                            )
                            .foregroundStyle(investedLineColor)
                            .lineStyle(StrokeStyle(lineWidth: 1.4, dash: [4, 4]))
                            .interpolationMethod(.stepStart)
                        }
                    }

                    // Curva principal
                    ForEach(series.points) { pt in
                        let yVal = isPerf ? pt.gananciaPeriodo : pt.valorCartera
                        LineMark(
                            x: .value("Índice", pt.index),
                            y: .value("Valor", yVal),
                            series: .value("Serie", "Principal")
                        )
                        .foregroundStyle(trendColor)
                        .lineStyle(StrokeStyle(lineWidth: isPerf ? 2.25 : 2.0, lineCap: .round, lineJoin: .round))

                        AreaMark(
                            x: .value("Índice", pt.index),
                            yStart: .value("Base", isPerf ? 0.0 : yDomain.lowerBound),
                            yEnd: .value("Valor", yVal)
                        )
                        .foregroundStyle(
                            LinearGradient(
                                colors: [trendColor.opacity(isPerf ? 0.09 : 0.16), trendColor.opacity(0.0)],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                    }

                    // Guía vertical y punto activo al hacer hover
                    if let hp = hoveredPoint {
                        let yHover = isPerf ? hp.gananciaPeriodo : hp.valorCartera
                        RuleMark(x: .value("Hover", hp.index))
                            .foregroundStyle(Color.primary.opacity(0.22))
                            .lineStyle(StrokeStyle(lineWidth: 1))

                        PointMark(
                            x: .value("Hover", hp.index),
                            y: .value("ValorHover", yHover)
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

                // Tooltip limpio flotante al pasar el ratón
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
                    Text(isPerf ? "Rendimiento" : "Ganancia")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                    let val = isPerf ? pt.gananciaPeriodo : pt.gananciaAcumulada
                    Text(TRFormatters.formatSignedEUR(val, privacy: privacy))
                        .font(.caption.bold())
                        .foregroundStyle(val >= 0 ? TRTheme.positive(colorScheme) : TRTheme.negative(colorScheme))
                        .monospacedDigit()
                }

                VStack(alignment: .leading, spacing: 1) {
                    Text("Valor total")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                    Text(TRFormatters.formatEUR(pt.valorCartera, privacy: privacy))
                        .font(.caption.bold())
                        .monospacedDigit()
                }

                VStack(alignment: .leading, spacing: 1) {
                    Text("Invertido")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                    Text(TRFormatters.formatEUR(pt.capitalInvertido, privacy: privacy))
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                }

                if let bPt = benchPt, let bench = benchmarkOverlay {
                    VStack(alignment: .leading, spacing: 1) {
                        Text(bench.option.titulo)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                        Text(TRFormatters.formatPercent(bPt.returnPct, signed: true))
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

    // MARK: - Controles rápidos (Saveback / Stockperk)

    private var quickControlsBar: some View {
        @Bindable var bindableCoordinator = coordinator
        return HStack {
            Toggle(isOn: $bindableCoordinator.incluirPerksComoInvertido) {
                Text("Incluir Saveback / Stockperk como capital invertido")
                    .font(.subheadline)
            }
            .toggleStyle(.checkbox)
            .help("Las participaciones de Saveback y Stockperk siempre se suman a tu patrimonio. Activa esta casilla para sumar también su importe al capital invertido.")

            Spacer()

            if let updated = coordinator.ultimaActualizacionPrecios {
                Text("Actualizado: \(updated.formatted(date: .abbreviated, time: .shortened))")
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
            kpiCard(title: "Comisiones totales", value: TRFormatters.formatEUR(resumen.comisionesTotales, privacy: privacy))
            kpiCard(title: "Dividendos cobrados", value: TRFormatters.formatEUR(resumen.dividendosTotales, privacy: privacy))
            kpiCard(title: "Intereses de liquidez", value: TRFormatters.formatEUR(resumen.interesesTotales, privacy: privacy))
            kpiCard(title: "Activos valorados", value: "\(resumen.activosConPrecio) / \(resumen.posiciones.count)")
        }
    }

    // MARK: - Exposición por Divisa y Tipo de Activo (v1.3.0)

    @ViewBuilder
    private var exposureSection: some View {
        let exposure = coordinator.calcularExposicion(resumen: resumen)
        if !exposure.byCurrency.isEmpty || !exposure.byAssetType.isEmpty {
            HStack(alignment: .top, spacing: 14) {
                exposureCard(
                    title: "Exposición por divisa de cotización",
                    subtitle: "Divisa original detectada en mercado",
                    slices: exposure.byCurrency,
                    palette: currencyBarColor(for:)
                )

                exposureCard(
                    title: "Exposición por tipo de activo",
                    subtitle: "Clasificación automática (editable en detalle de activo)",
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
                            Text(TRFormatters.formatEUR(slice.amountEur, privacy: privacy))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .monospacedDigit()
                            Text(TRFormatters.formatPercent(slice.percentage))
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
            Text("Sin operaciones en «\(perfil.nombre)»")
                .font(.title3.bold())
            Text("Arrastra aquí uno o varios CSV de Trade Republic o pulsa el botón inferior para importarlos.")
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 420)
            Button("Importar archivo CSV") {
                onImportTap()
            }
            .buttonStyle(.borderedProminent)
        }
        .frame(maxWidth: .infinity)
        .padding(44)
        .trCard(cornerRadius: 16)
    }
}
