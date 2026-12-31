import SwiftUI
import TRPortfolioCore

struct RebalanceoView: View {
    @Environment(PortfolioCoordinator.self) private var coordinator
    @Environment(LocalizationManager.self) private var l10n
    @Environment(\.colorScheme) private var colorScheme

    let perfil: Perfil
    let resumen: ResumenCartera

    @ViewState private var aportacionTexto: String = "500"
    @ViewState private var hoveredRowID: String?

    private var nuevaAportacion: Double {
        max(0, CSVImporter.parseNumber(aportacionTexto))
    }

    private var privacy: Bool { coordinator.privacyMode }
    private var positiveColor: Color { TRTheme.positive(colorScheme) }

    var body: some View {
        let plan = coordinator.calcularPlanRebalanceo(
            perfil: perfil,
            resumen: resumen,
            nuevaAportacion: nuevaAportacion
        )

        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                if resumen.posiciones.isEmpty {
                    ContentUnavailableView(
                        l10n.t(.rebalanceEmptyTitle),
                        systemImage: "slider.horizontal.3",
                        description: Text(l10n.t(.rebalanceEmptySubtitle))
                    )
                    .padding(.top, 60)
                } else {
                    HStack(alignment: .center, spacing: 16) {
                        VStack(alignment: .leading, spacing: 6) {
                            Text(l10n.t(.rebalanceNextContribution))
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.secondary)
                            HStack(spacing: 8) {
                                TextField("500", text: $aportacionTexto)
                                    .textFieldStyle(.roundedBorder)
                                    .monospacedDigit()
                                    .frame(width: 110)

                                ForEach([500, 1000, 2000], id: \.self) { preset in
                                    Button("\(l10n.shares(Double(preset))) €") {
                                        aportacionTexto = String(preset)
                                    }
                                    .buttonStyle(.bordered)
                                    .controlSize(.small)
                                }
                            }
                        }

                        Spacer()

                        VStack(alignment: .trailing, spacing: 6) {
                            HStack(spacing: 8) {
                                let sumOk = plan.isTargetSumValid
                                TRBadgePill(
                                    text: l10n.t(.rebalanceTargetSumFmt, l10n.pct(plan.totalPesoObjetivoPct)),
                                    color: sumOk ? positiveColor : .orange,
                                    font: .caption.weight(.bold),
                                    horizontalPadding: 10,
                                    verticalPadding: 4
                                )

                                Button(l10n.t(.rebalanceMatchCurrent)) {
                                    coordinator.igualarObjetivosAlActual(perfil: perfil, resumen: resumen)
                                }
                                .buttonStyle(.bordered)
                                .controlSize(.small)

                                Button(l10n.t(.commonClear)) {
                                    coordinator.limpiarObjetivosRebalanceo(perfil: perfil)
                                }
                                .buttonStyle(.bordered)
                                .controlSize(.small)
                            }

                            if !plan.isTargetSumValid {
                                Text(plan.totalPesoObjetivoPct == 0
                                     ? l10n.t(.rebalanceHintEmpty)
                                     : l10n.t(.rebalanceHintAdjustFmt, l10n.pct(plan.totalPesoObjetivoPct)))
                                    .font(.caption2)
                                    .foregroundStyle(.orange)
                            }
                        }
                    }
                    .padding(16)
                    .trCard(cornerRadius: 14, thin: true)

                    VStack(spacing: 0) {
                        HStack {
                            Text(l10n.t(.rebalanceTableTitle))
                                .font(.headline)
                            Spacer()
                            Text(l10n.t(.rebalanceCurrentAfterFmt,
                                        l10n.eur(plan.totalValorActual, privacy: privacy),
                                        l10n.eur(plan.totalValorActual + plan.nuevaAportacionEur, privacy: privacy)))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .monospacedDigit()
                        }
                        .padding(.horizontal, 18)
                        .padding(.vertical, 14)

                        Divider().opacity(TRTheme.subtleDividerOpacity)

                        HStack(spacing: 12) {
                            Text(l10n.t(.rebalanceColAsset))
                                .frame(maxWidth: .infinity, alignment: .leading)
                            Text(l10n.t(.rebalanceColCurrentPct))
                                .frame(width: 86, alignment: .trailing)
                            Text(l10n.t(.rebalanceColTargetPct))
                                .frame(width: 106, alignment: .trailing)
                            Text(l10n.t(.rebalanceColDeviation))
                                .frame(width: 126, alignment: .trailing)
                            Text(l10n.t(.rebalanceColRecommended))
                                .frame(width: 148, alignment: .trailing)
                        }
                        .font(.caption2.weight(.semibold))
                        .tracking(0.4)
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 18)
                        .padding(.vertical, 9)
                        .background(Color.primary.opacity(0.025))

                        Divider().opacity(TRTheme.subtleDividerOpacity)

                        LazyVStack(spacing: 0) {
                            ForEach(Array(plan.rows.enumerated()), id: \.element.id) { idx, row in
                                HStack(spacing: 12) {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(row.nombre)
                                            .font(.body.weight(.semibold))
                                            .lineLimit(1)
                                        Text("\(row.simbolo) · \(l10n.eur(row.valorActual, privacy: privacy))")
                                            .font(.caption.monospaced())
                                            .foregroundStyle(.secondary)
                                    }
                                    .frame(maxWidth: .infinity, alignment: .leading)

                                    Text(l10n.pct(row.pesoActualPct))
                                        .monospacedDigit()
                                        .frame(width: 86, alignment: .trailing)

                                    TargetPctEditorCell(
                                        initialPct: row.pesoObjetivoPct,
                                        onCommit: { newVal in
                                            coordinator.guardarObjetivoRebalanceo(
                                                perfil: perfil,
                                                simbolo: row.simbolo,
                                                porcentaje: newVal
                                            )
                                        }
                                    )
                                    .frame(width: 106, alignment: .trailing)

                                    VStack(alignment: .trailing, spacing: 2) {
                                        let isOver = row.desviacionPct > 0.25
                                        let isUnder = row.desviacionPct < -0.25
                                        Text(l10n.pct(row.desviacionPct, signed: true))
                                            .fontWeight(.semibold)
                                            .foregroundStyle(isUnder ? Color.orange : (isOver ? Color.secondary : positiveColor))
                                            .monospacedDigit()
                                        Text(l10n.signedEur(row.desviacionEur, privacy: privacy))
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                            .monospacedDigit()
                                    }
                                    .frame(width: 126, alignment: .trailing)

                                    VStack(alignment: .trailing, spacing: 2) {
                                        Text(l10n.eur(row.aportacionRecomendadaEur, privacy: privacy))
                                            .fontWeight(.bold)
                                            .foregroundStyle(row.aportacionRecomendadaEur > 0 ? positiveColor : .secondary)
                                            .monospacedDigit()
                                        if plan.nuevaAportacionEur > 0 {
                                            Text("→ \(l10n.pct(row.pesoProyectadoPct))")
                                                .font(.caption)
                                                .foregroundStyle(.secondary)
                                                .monospacedDigit()
                                        }
                                    }
                                    .frame(width: 148, alignment: .trailing)
                                }
                                .padding(.horizontal, 18)
                                .padding(.vertical, 10)
                                .background(hoveredRowID == row.id ? TRTheme.rowHover : Color.clear)
                                .onHover { hovering in
                                    hoveredRowID = hovering ? row.id : (hoveredRowID == row.id ? nil : hoveredRowID)
                                }

                                if idx < plan.rows.count - 1 {
                                    Divider()
                                        .opacity(TRTheme.subtleDividerOpacity)
                                        .padding(.horizontal, 16)
                                }
                            }
                        }
                    }
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .trCard(cornerRadius: 16)
                }
            }
            .padding(24)
        }
        .navigationTitle(l10n.t(.navRebalanceoFmt, perfil.nombre))
    }
}

private struct TargetPctEditorCell: View {
    let initialPct: Double
    let onCommit: (Double) -> Void

    @ViewState private var text: String

    init(initialPct: Double, onCommit: @escaping (Double) -> Void) {
        self.initialPct = initialPct
        self.onCommit = onCommit
        let sep = L10n.currentLanguage() == .es ? "," : "."
        let formatted = initialPct == 0 ? "" : String(format: "%.1f", initialPct).replacingOccurrences(of: ".", with: sep)
        _text = ViewState(initialValue: formatted)
    }

    var body: some View {
        HStack(spacing: 4) {
            TextField("0", text: $text)
                .textFieldStyle(.roundedBorder)
                .multilineTextAlignment(.trailing)
                .monospacedDigit()
                .frame(width: 66)
                .onSubmit { commitValue() }
                .onChange(of: initialPct) { _, newVal in
                    let sep = L10n.currentLanguage() == .es ? "," : "."
                    let formatted = newVal == 0 ? "" : String(format: "%.1f", newVal).replacingOccurrences(of: ".", with: sep)
                    if abs(CSVImporter.parseNumber(text) - newVal) > 0.01 {
                        text = formatted
                    }
                }
            Text("%")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .onChange(of: text) { _, _ in
            commitValue()
        }
    }

    private func commitValue() {
        let parsed = max(0, min(100, CSVImporter.parseNumber(text)))
        if abs(parsed - initialPct) > 0.005 {
            onCommit(parsed)
        }
    }
}
