import Charts
import SwiftUI
import TRPortfolioCore

struct DividendosView: View {
    @Environment(PortfolioCoordinator.self) private var coordinator
    @Environment(\.colorScheme) private var colorScheme

    let perfil: Perfil

    @ViewState private var filter: PassiveIncomeFilter = .todos

    private var yearColors: [Color] {
        colorScheme == .dark
            ? [
                Color(red: 0.45, green: 0.45, blue: 0.48),
                Color(red: 0.85, green: 0.87, blue: 0.90),
                Color(red: 0.0, green: 0.706, blue: 0.392),
                Color.blue,
                Color.orange
            ]
            : [
                Color(red: 0.62, green: 0.65, blue: 0.69),
                Color(red: 0.22, green: 0.25, blue: 0.30),
                Color(red: 0.0, green: 0.600, blue: 0.333),
                Color.blue,
                Color.orange
            ]
    }

    var body: some View {
        let report = coordinator.calcularIngresosPasivos(perfil: perfil)

        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                HStack {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Dividendos e intereses por mes")
                            .font(.title3.bold())
                        Text("Comparativa mensual (Ene–Dic) agrupada por año")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }

                    Spacer()

                    HStack(spacing: 2) {
                        ForEach(PassiveIncomeFilter.allCases) { item in
                            let active = filter == item
                            Button {
                                filter = item
                            } label: {
                                Text(item.rawValue)
                                    .font(.caption.weight(.semibold))
                                    .padding(.horizontal, 11)
                                    .padding(.vertical, 5)
                                    .background(active ? Color.primary : Color.clear, in: Capsule())
                                    .foregroundStyle(active ? Color(nsColor: .windowBackgroundColor) : .secondary)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(3)
                    .background(Color.primary.opacity(0.06), in: Capsule())
                }

                if !report.hasData {
                    VStack(spacing: 10) {
                        Image(systemName: "banknote")
                            .font(.system(size: 36, weight: .light))
                            .foregroundStyle(.secondary)
                        Text("Sin dividendos ni intereses registrados")
                            .font(.headline)
                        Text("Cuando tu perfil contenga operaciones DIVIDEND o INTEREST_PAYMENT aparecerá aquí la comparativa mensual por años.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                            .frame(maxWidth: 440)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(44)
                    .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 14))
                    .overlay(
                        RoundedRectangle(cornerRadius: 14)
                            .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
                    )
                } else {
                    let yearLabels = report.years.map { String($0.year) }
                    let paletteRange = yearLabels.enumerated().map { idx, _ in
                        yearColors[idx % yearColors.count]
                    }

                    // Gráfico de barras agrupadas en Swift Charts
                    VStack(alignment: .leading, spacing: 14) {
                        Chart(report.bars) { bar in
                            BarMark(
                                x: .value("Mes", bar.monthLabel),
                                y: .value("Importe", bar.value(for: filter))
                            )
                            .foregroundStyle(by: .value("Año", String(bar.year)))
                            .position(by: .value("Año", String(bar.year)))
                            .cornerRadius(4)
                        }
                        .chartForegroundStyleScale(domain: yearLabels, range: paletteRange)
                        .chartLegend(position: .top, alignment: .trailing)
                        .chartYAxis {
                            AxisMarks(position: .leading) { value in
                                AxisGridLine(stroke: StrokeStyle(lineWidth: 0.6))
                                    .foregroundStyle(Color.primary.opacity(0.06))
                                AxisValueLabel {
                                    if let v = value.as(Double.self) {
                                        Text(TRFormatters.formatEUR(v))
                                            .font(.caption2)
                                            .monospacedDigit()
                                    }
                                }
                            }
                        }
                        .frame(height: 290)

                        Divider()

                        // Resumen anual: Total acumulado + Media mensual (€/mes)
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 220), spacing: 12)], spacing: 12) {
                            ForEach(Array(report.years.enumerated()), id: \.element.id) { idx, yr in
                                let dotColor = yearColors[idx % yearColors.count]
                                VStack(alignment: .leading, spacing: 5) {
                                    HStack(spacing: 6) {
                                        Circle()
                                            .fill(dotColor)
                                            .frame(width: 8, height: 8)
                                        Text(String(yr.year))
                                            .font(.subheadline.bold())
                                        Spacer()
                                        Text("\(yr.monthsDivisor) meses")
                                            .font(.caption2)
                                            .foregroundStyle(.secondary)
                                    }
                                    Text(TRFormatters.formatEUR(yr.totalValue(for: filter)))
                                        .font(.title3.bold())
                                        .monospacedDigit()
                                    Text("Media mensual: \(TRFormatters.formatEUR(yr.avgValue(for: filter)))/mes")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                        .monospacedDigit()
                                }
                                .padding(14)
                                .background(Color.primary.opacity(0.03), in: RoundedRectangle(cornerRadius: 10))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 10)
                                        .strokeBorder(Color.primary.opacity(0.06), lineWidth: 1)
                                )
                            }
                        }
                    }
                    .padding(18)
                    .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 14))
                    .overlay(
                        RoundedRectangle(cornerRadius: 14)
                            .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
                    )
                }
            }
            .padding(24)
        }
        .navigationTitle("Dividendos e intereses · \(perfil.nombre)")
    }
}
