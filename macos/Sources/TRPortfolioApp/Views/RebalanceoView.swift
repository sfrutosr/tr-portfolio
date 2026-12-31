import SwiftUI
import TRPortfolioCore

struct RebalanceoView: View {
    @Environment(PortfolioCoordinator.self) private var coordinator
    @Environment(\.colorScheme) private var colorScheme

    let perfil: Perfil
    let resumen: ResumenCartera

    @ViewState private var aportacionTexto: String = "500"

    private var nuevaAportacion: Double {
        max(0, CSVImporter.parseNumber(aportacionTexto))
    }

    private var positiveColor: Color {
        colorScheme == .dark
            ? Color(red: 0.0, green: 0.706, blue: 0.392)
            : Color(red: 0.0, green: 0.600, blue: 0.333)
    }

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
                        "Sin posiciones abiertas",
                        systemImage: "slider.horizontal.3",
                        description: Text("Importa un CSV de Trade Republic para configurar tus objetivos de rebalanceo.")
                    )
                    .padding(.top, 60)
                } else {
                    // Barra superior de configuración
                    HStack(alignment: .center, spacing: 16) {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("Próxima aportación (€)")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.secondary)
                            HStack(spacing: 8) {
                                TextField("500", text: $aportacionTexto)
                                    .textFieldStyle(.roundedBorder)
                                    .monospacedDigit()
                                    .frame(width: 110)

                                ForEach([500, 1000, 2000], id: \.self) { preset in
                                    Button("\(TRFormatters.formatShares(Double(preset))) €") {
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
                                Text("Suma objetivos: \(TRFormatters.formatPercent(plan.totalPesoObjetivoPct))")
                                    .font(.caption.weight(.bold))
                                    .monospacedDigit()
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 5)
                                    .background(
                                        (sumOk ? positiveColor : Color.orange).opacity(0.16),
                                        in: Capsule()
                                    )
                                    .foregroundStyle(sumOk ? positiveColor : Color.orange)

                                Button("Igualar al actual") {
                                    coordinator.igualarObjetivosAlActual(perfil: perfil, resumen: resumen)
                                }
                                .buttonStyle(.bordered)
                                .controlSize(.small)

                                Button("Limpiar") {
                                    coordinator.limpiarObjetivosRebalanceo(perfil: perfil)
                                }
                                .buttonStyle(.bordered)
                                .controlSize(.small)
                            }

                            if !plan.isTargetSumValid {
                                Text(plan.totalPesoObjetivoPct == 0
                                     ? "Define tus porcentajes objetivo (o pulsa «Igualar al actual») para calcular el reparto."
                                     : "La suma actual es \(TRFormatters.formatPercent(plan.totalPesoObjetivoPct)); ajústala al 100 % para un reparto exacto.")
                                    .font(.caption2)
                                    .foregroundStyle(.orange)
                            }
                        }
                    }
                    .padding(16)
                    .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 14))
                    .overlay(
                        RoundedRectangle(cornerRadius: 14)
                            .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
                    )

                    // Tabla de activos y aportación recomendada
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Text("Reparto sin ventas (solo nuevas compras)")
                                .font(.headline)
                            Spacer()
                            Text("Cartera actual: \(TRFormatters.formatEUR(plan.totalValorActual)) · Tras aportar: \(TRFormatters.formatEUR(plan.totalValorActual + plan.nuevaAportacionEur))")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .monospacedDigit()
                        }

                        Table(plan.rows) {
                            TableColumn("Activo") { row in
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(row.nombre)
                                        .fontWeight(.semibold)
                                        .lineLimit(1)
                                    Text("\(row.simbolo) · \(TRFormatters.formatEUR(row.valorActual))")
                                        .font(.caption.monospaced())
                                        .foregroundStyle(.secondary)
                                }
                                .padding(.vertical, 2)
                            }

                            TableColumn("% actual") { row in
                                Text(TRFormatters.formatPercent(row.pesoActualPct))
                                    .monospacedDigit()
                                    .frame(maxWidth: .infinity, alignment: .trailing)
                            }
                            .width(min: 76, ideal: 86)

                            TableColumn("% objetivo") { row in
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
                            }
                            .width(min: 94, ideal: 104)

                            TableColumn("Desviación") { row in
                                VStack(alignment: .trailing, spacing: 1) {
                                    let isOver = row.desviacionPct > 0.25
                                    let isUnder = row.desviacionPct < -0.25
                                    Text(TRFormatters.formatPercent(row.desviacionPct, signed: true))
                                        .fontWeight(.semibold)
                                        .foregroundStyle(isUnder ? Color.orange : (isOver ? Color.secondary : positiveColor))
                                        .monospacedDigit()
                                    Text(TRFormatters.formatSignedEUR(row.desviacionEur))
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                        .monospacedDigit()
                                }
                                .frame(maxWidth: .infinity, alignment: .trailing)
                            }

                            TableColumn("Aportación recomendada") { row in
                                VStack(alignment: .trailing, spacing: 1) {
                                    Text(TRFormatters.formatEUR(row.aportacionRecomendadaEur))
                                        .fontWeight(.bold)
                                        .foregroundStyle(row.aportacionRecomendadaEur > 0 ? positiveColor : .secondary)
                                        .monospacedDigit()
                                    if plan.nuevaAportacionEur > 0 {
                                        Text("→ \(TRFormatters.formatPercent(row.pesoProyectadoPct))")
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                            .monospacedDigit()
                                    }
                                }
                                .frame(maxWidth: .infinity, alignment: .trailing)
                            }
                        }
                        .frame(minHeight: min(460, CGFloat(max(3, plan.rows.count + 1)) * 46))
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
        .navigationTitle("Rebalanceo · \(perfil.nombre)")
    }
}

private struct TargetPctEditorCell: View {
    let initialPct: Double
    let onCommit: (Double) -> Void

    @ViewState private var text: String

    init(initialPct: Double, onCommit: @escaping (Double) -> Void) {
        self.initialPct = initialPct
        self.onCommit = onCommit
        let formatted = initialPct == 0 ? "" : String(format: "%.1f", initialPct).replacingOccurrences(of: ".", with: ",")
        _text = ViewState(initialValue: formatted)
    }

    var body: some View {
        HStack(spacing: 4) {
            TextField("0", text: $text)
                .textFieldStyle(.roundedBorder)
                .multilineTextAlignment(.trailing)
                .monospacedDigit()
                .frame(width: 64)
                .onSubmit { commitValue() }
                .onChange(of: initialPct) { _, newVal in
                    let formatted = newVal == 0 ? "" : String(format: "%.1f", newVal).replacingOccurrences(of: ".", with: ",")
                    if abs(CSVImporter.parseNumber(text) - newVal) > 0.01 {
                        text = formatted
                    }
                }
            Text("%")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .trailing)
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
