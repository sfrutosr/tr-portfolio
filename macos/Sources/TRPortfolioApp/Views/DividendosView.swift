import Charts
import SwiftUI
import TRPortfolioCore

struct DividendosView: View {
    @Environment(PortfolioCoordinator.self) private var coordinator
    @Environment(LocalizationManager.self) private var l10n
    @Environment(\.colorScheme) private var colorScheme

    let perfil: Perfil

    @ViewState private var filter: PassiveIncomeFilter = .todos

    private var privacy: Bool { coordinator.privacyMode }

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
        let report = coordinator.calcularIngresosPasivos(perfil: perfil, lang: l10n.resolved)

        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                HStack {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(l10n.t(.dividendsTitle))
                            .font(.title3.bold())
                        Text(l10n.t(.dividendsSubtitle))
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
                                Text(item.titulo(lang: l10n.resolved))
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
                        Text(l10n.t(.dividendsEmptyTitle))
                            .font(.headline)
                        Text(l10n.t(.dividendsEmptySubtitle))
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                            .frame(maxWidth: 440)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(44)
                    .trCard(cornerRadius: 16)
                } else {
                    let yearLabels = report.years.map { String($0.year) }
                    let paletteRange = yearLabels.enumerated().map { idx, _ in
                        yearColors[idx % yearColors.count]
                    }

                    VStack(alignment: .leading, spacing: 14) {
                        Chart(report.bars) { bar in
                            BarMark(
                                x: .value("Month", bar.monthLabel),
                                y: .value("Amount", bar.value(for: filter))
                            )
                            .foregroundStyle(by: .value("Year", String(bar.year)))
                            .position(by: .value("Year", String(bar.year)))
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
                                        Text(l10n.eur(v, privacy: privacy))
                                            .font(.caption2)
                                            .monospacedDigit()
                                    }
                                }
                            }
                        }
                        .frame(height: 290)

                        Divider().opacity(TRTheme.subtleDividerOpacity)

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
                                        Text(l10n.t(.dividendsMonthsFmt, yr.monthsDivisor))
                                            .font(.caption2)
                                            .foregroundStyle(.secondary)
                                    }
                                    Text(l10n.eur(yr.totalValue(for: filter), privacy: privacy))
                                        .font(.title3.bold())
                                        .monospacedDigit()
                                    Text(l10n.t(.dividendsMonthlyAvgFmt, l10n.eur(yr.avgValue(for: filter), privacy: privacy)))
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                        .monospacedDigit()
                                }
                                .padding(14)
                                .trCard(cornerRadius: 12, thin: true)
                            }
                        }
                    }
                    .padding(18)
                    .trCard(cornerRadius: 16)
                }
            }
            .padding(24)
        }
        .navigationTitle(l10n.t(.navDividendosFmt, perfil.nombre))
    }
}
