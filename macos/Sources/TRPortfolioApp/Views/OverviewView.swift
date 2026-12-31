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

    private var trendPositive: Bool {
        if series.hasHistory, let d = series.deltaEur {
            return d >= 0
        }
        return (resumen.rentabilidadNoRealizadaEur ?? 0) >= 0
    }

    private var trendColor: Color {
        if trendPositive {
            return colorScheme == .dark
                ? Color(red: 0.0, green: 0.706, blue: 0.392)   // #00B464
                : Color(red: 0.0, green: 0.600, blue: 0.333)   // #009955
        } else {
            return colorScheme == .dark
                ? Color(red: 1.0, green: 0.231, blue: 0.188)   // #FF3B30
                : Color(red: 0.882, green: 0.114, blue: 0.282) // #E11D48
        }
    }

    private var investedLineColor: Color {
        colorScheme == .dark
            ? Color(red: 0.322, green: 0.322, blue: 0.322)     // #525252
            : Color(red: 0.612, green: 0.639, blue: 0.686)     // #9CA3AF
    }

    private var hoveredPoint: PortfolioChartPoint? {
        guard let idx = hoveredIndex, series.points.indices.contains(idx) else { return nil }
        return series.points[idx]
    }

    private var yDomain: ClosedRange<Double> {
        let isPerf = coordinator.heroChartMode == .rendimiento
        let vals: [Double]
        if isPerf {
            vals = series.points.map(\.gananciaPeriodo) + [0.0]
        } else if !series.isIntraday {
            vals = series.points.map(\.valorCartera) + series.points.map(\.capitalInvertido)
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

                    Text(resumen.valorActualTotal.map(TRFormatters.formatEUR) ?? "—")
                        .font(.system(size: 40, weight: .bold))
                        .tracking(-0.8)
                        .monospacedDigit()

                    // Variación real del rango seleccionado (descontando aportaciones DCA)
                    if series.hasHistory, let deltaEur = series.deltaEur {
                        HStack(spacing: 6) {
                            Image(systemName: deltaEur >= 0 ? "arrow.up.right" : "arrow.down.right")
                                .font(.caption.bold())
                            Text(TRFormatters.formatSignedEUR(deltaEur))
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
                            Text(TRFormatters.formatSignedEUR(pnl))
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
                        let totPos = totalPnL >= 0
                        let totCol: Color = totPos
                            ? (colorScheme == .dark ? Color(red: 0.0, green: 0.706, blue: 0.392) : Color(red: 0.0, green: 0.600, blue: 0.333))
                            : (colorScheme == .dark ? Color(red: 1.0, green: 0.231, blue: 0.188) : Color(red: 0.882, green: 0.114, blue: 0.282))
                        HStack(spacing: 5) {
                            Text("Total histórico:")
                                .foregroundStyle(.secondary)
                            Text(TRFormatters.formatSignedEUR(totalPnL))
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
                    Text(TRFormatters.formatEUR(resumen.capitalInvertidoTotal))
                        .font(.title2.bold())
                        .monospacedDigit()
                    Text("\(resumen.numeroCompras) \(resumen.numeroCompras == 1 ? "compra" : "compras") · \(resumen.posiciones.count) activos")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .monospacedDigit()

                    xirrBadgeView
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

                HStack(spacing: 12) {
                    if series.hasHistory {
                        HStack(spacing: 6) {
                            Rectangle()
                                .fill(Color.clear)
                                .frame(width: 14, height: 1)
                                .overlay(
                                    Rectangle()
                                        .stroke(style: StrokeStyle(lineWidth: 1.5, dash: [3, 3]))
                                        .foregroundStyle(investedLineColor)
                                )
                            Text(coordinator.heroChartMode == .rendimiento ? "0 €" : (series.isIntraday ? "Apertura" : "Invertido"))
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }

                        Text(series.note)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                            .monospacedDigit()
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
        .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 16))
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
        )
    }

    @ViewBuilder
    private var xirrBadgeView: some View {
        let xirr = resumen.xirr
        if let rate = xirr.ratePct, rate.isFinite {
            let pos = rate >= 0
            let col: Color = pos
                ? (colorScheme == .dark ? Color(red: 0.0, green: 0.706, blue: 0.392) : Color(red: 0.0, green: 0.600, blue: 0.333))
                : (colorScheme == .dark ? Color(red: 1.0, green: 0.231, blue: 0.188) : Color(red: 0.882, green: 0.114, blue: 0.282))
            Text("TIR (XIRR): \(TRFormatters.formatPercent(rate, signed: true)) anual")
                .font(.caption.weight(.semibold))
                .monospacedDigit()
                .foregroundStyle(col)
                .padding(.horizontal, 9)
                .padding(.vertical, 4)
                .background(col.opacity(0.12), in: Capsule())
                .help("Rentabilidad anualizada real sobre tus flujos de caja (\(xirr.spanDays) días de histórico)")
        } else if xirr.reason == "short_history" && resumen.valorActualTotal != nil {
            Text("TIR (XIRR): < 30 días")
                .font(.caption.weight(.medium))
                .foregroundStyle(.secondary)
                .padding(.horizontal, 9)
                .padding(.vertical, 4)
                .background(Color.primary.opacity(0.06), in: Capsule())
                .help("Se necesitan al menos 30 días de histórico para anualizar la rentabilidad (XIRR)")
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
                            .foregroundStyle(Color.secondary.opacity(0.38))
                            .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
                    } else if series.isIntraday, let startV = series.startValue {
                        RuleMark(y: .value("Apertura", startV))
                            .foregroundStyle(Color.secondary.opacity(0.35))
                            .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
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
        VStack(alignment: .leading, spacing: 3) {
            Text(pt.tooltipLabel)
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.secondary)

            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 1) {
                    Text(isPerf ? "Rendimiento" : "Ganancia")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                    let val = isPerf ? pt.gananciaPeriodo : pt.gananciaAcumulada
                    Text(TRFormatters.formatSignedEUR(val))
                        .font(.caption.bold())
                        .foregroundStyle(val >= 0 ? Color(red: 0.0, green: 0.706, blue: 0.392) : Color(red: 1.0, green: 0.231, blue: 0.188))
                        .monospacedDigit()
                }

                VStack(alignment: .leading, spacing: 1) {
                    Text("Valor total")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                    Text(TRFormatters.formatEUR(pt.valorCartera))
                        .font(.caption.bold())
                        .monospacedDigit()
                }

                VStack(alignment: .leading, spacing: 1) {
                    Text("Invertido")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                    Text(TRFormatters.formatEUR(pt.capitalInvertido))
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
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
        .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 10))
        .overlay(
            RoundedRectangle(cornerRadius: 10)
                .strokeBorder(Color.primary.opacity(0.06), lineWidth: 1)
        )
    }

    // MARK: - Secondary KPIs

    private var secondaryKPIGrid: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 200), spacing: 14)], spacing: 14) {
            kpiCard(title: "Comisiones totales", value: TRFormatters.formatEUR(resumen.comisionesTotales))
            kpiCard(title: "Dividendos cobrados", value: TRFormatters.formatEUR(resumen.dividendosTotales))
            kpiCard(title: "Intereses de liquidez", value: TRFormatters.formatEUR(resumen.interesesTotales))
            kpiCard(title: "Activos valorados", value: "\(resumen.activosConPrecio) / \(resumen.posiciones.count)")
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
        .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 12))
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
        )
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
        .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 14))
        .overlay(
            RoundedRectangle(cornerRadius: 14)
                .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
        )
    }
}
