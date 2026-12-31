import SwiftUI
import TRPortfolioCore

struct PositionsView: View {
    @Environment(PortfolioCoordinator.self) private var coordinator

    let perfil: Perfil
    let resumen: ResumenCartera

    @ViewState private var searchText: String = ""
    @ViewState private var editingCostPosition: PosicionAgregada?

    private var filtered: [PosicionAgregada] {
        let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !q.isEmpty else { return resumen.posiciones }
        return resumen.posiciones.filter {
            $0.nombre.lowercased().contains(q)
                || $0.simbolo.lowercased().contains(q)
                || $0.tickerYahoo.lowercased().contains(q)
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            if resumen.posiciones.isEmpty {
                ContentUnavailableView(
                    "Sin posiciones abiertas",
                    systemImage: "tray",
                    description: Text("Importa un CSV de Trade Republic para visualizar tus activos.")
                )
            } else {
                Table(filtered) {
                    TableColumn("Activo") { pos in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(pos.nombre)
                                .font(.body.weight(.semibold))
                                .lineLimit(1)
                            HStack(spacing: 5) {
                                Text(pos.tickerYahoo.isEmpty ? pos.simbolo : "\(pos.simbolo) · \(pos.tickerYahoo)")
                                    .font(.caption.monospaced())
                                    .foregroundStyle(.secondary)
                                if let fxBadge = pos.conversionDivisaEtiqueta {
                                    let fxTooltip: String = {
                                        if let rate = pos.tasaCambioAplicada {
                                            return "Precio convertido automáticamente de \(pos.divisaOriginal) a EUR (1 \(pos.divisaOriginal) = \(String(format: "%.4f", rate).replacingOccurrences(of: ".", with: ",")) €)"
                                        }
                                        return "Precio convertido automáticamente de \(pos.divisaOriginal) a EUR"
                                    }()
                                    Text(fxBadge)
                                        .font(.caption2.weight(.semibold))
                                        .padding(.horizontal, 5)
                                        .padding(.vertical, 1)
                                        .background(Color.blue.opacity(0.16), in: Capsule())
                                        .foregroundStyle(.blue)
                                        .help(fxTooltip)
                                }
                                if pos.factorSplitCombinado != 1 {
                                    Text("Split \(Int(pos.factorSplitCombinado)):1")
                                        .font(.caption2.weight(.semibold))
                                        .padding(.horizontal, 5)
                                        .padding(.vertical, 1)
                                        .background(Color.orange.opacity(0.18), in: Capsule())
                                }
                                if pos.costeAjustadoManual {
                                    Text("Coste ajustado")
                                        .font(.caption2.weight(.semibold))
                                        .padding(.horizontal, 5)
                                        .padding(.vertical, 1)
                                        .background(Color.purple.opacity(0.18), in: Capsule())
                                        .foregroundStyle(.purple)
                                }
                            }
                        }
                        .padding(.vertical, 2)
                    }

                    TableColumn("Títulos / P. medio") { pos in
                        VStack(alignment: .trailing, spacing: 2) {
                            Text(TRFormatters.formatShares(pos.participaciones))
                                .font(.body.weight(.semibold))
                                .monospacedDigit()
                            Text("P. medio: \(TRFormatters.formatEUR(pos.precioMedioCompra))")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .monospacedDigit()
                        }
                        .frame(maxWidth: .infinity, alignment: .trailing)
                    }

                    TableColumn("Precio actual") { pos in
                        VStack(alignment: .trailing, spacing: 2) {
                            Text(pos.precioActual.map(TRFormatters.formatEUR) ?? "—")
                                .font(.body.weight(.semibold))
                                .monospacedDigit()
                            Text("Cierre: \(TRFormatters.formatISODateToES(pos.fechaCierre))")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        .frame(maxWidth: .infinity, alignment: .trailing)
                    }

                    TableColumn("Invertido") { pos in
                        VStack(alignment: .trailing, spacing: 2) {
                            HStack(spacing: 5) {
                                Text(TRFormatters.formatEUR(pos.capitalInvertido))
                                    .font(.body.weight(.semibold))
                                    .monospacedDigit()
                                Button {
                                    editingCostPosition = pos
                                } label: {
                                    Image(systemName: "pencil")
                                        .font(.caption)
                                        .foregroundStyle(pos.costeAjustadoManual ? Color.purple : Color.secondary)
                                }
                                .buttonStyle(.plain)
                                .help(pos.costeAjustadoManual
                                      ? "Editar o eliminar el ajuste manual de coste"
                                      : "Ajustar manualmente el coste de adquisición (€)")
                            }
                            Text("Com: \(TRFormatters.formatEUR(pos.comisiones))")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .monospacedDigit()
                        }
                        .frame(maxWidth: .infinity, alignment: .trailing)
                    }

                    TableColumn("Valor actual") { pos in
                        VStack(alignment: .trailing, spacing: 2) {
                            Text(pos.valorActual.map(TRFormatters.formatEUR) ?? "—")
                                .font(.body.weight(.semibold))
                                .monospacedDigit()
                            Text(TRFormatters.formatPercent(pos.pesoCarteraPct))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .monospacedDigit()
                        }
                        .frame(maxWidth: .infinity, alignment: .trailing)
                    }

                    TableColumn("Rentabilidad") { pos in
                        VStack(alignment: .trailing, spacing: 2) {
                            if let pnl = pos.rentabilidadEur {
                                let col: Color = pnl >= 0
                                    ? Color(red: 0.0, green: 0.706, blue: 0.392)
                                    : Color(red: 1.0, green: 0.231, blue: 0.188)
                                Text(TRFormatters.formatSignedEUR(pnl))
                                    .font(.body.weight(.semibold))
                                    .foregroundStyle(col)
                                    .monospacedDigit()
                                if let pct = pos.rentabilidadPct {
                                    Text(TRFormatters.formatPercent(pct, signed: true))
                                        .font(.caption)
                                        .foregroundStyle(col)
                                        .monospacedDigit()
                                }
                            } else {
                                Text("—").foregroundStyle(.secondary)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .trailing)
                    }
                }
            }
        }
        .searchable(text: $searchText, prompt: "Buscar activo, ISIN o ticker...")
        .navigationTitle("Posiciones (\(resumen.posiciones.count))")
        .sheet(item: $editingCostPosition) { pos in
            CostAdjustmentSheet(
                position: pos,
                existing: coordinator.ajusteCoste(perfil: perfil, simbolo: pos.simbolo),
                onSave: { modo, importe, nota in
                    coordinator.guardarAjusteCoste(
                        perfil: perfil,
                        simbolo: pos.simbolo,
                        modo: modo,
                        importeEur: importe,
                        nota: nota
                    )
                },
                onDelete: {
                    coordinator.eliminarAjusteCoste(perfil: perfil, simbolo: pos.simbolo)
                }
            )
        }
    }
}

/// Modal limpio para introducir, editar o eliminar un ajuste manual de coste de adquisición.
struct CostAdjustmentSheet: View {
    @Environment(\.dismiss) private var dismiss

    let position: PosicionAgregada
    let existing: AjusteCosteManual?
    let onSave: (ModoAjusteCoste, Double, String) -> Void
    let onDelete: () -> Void

    @ViewState private var modo: ModoAjusteCoste
    @ViewState private var importeTexto: String
    @ViewState private var nota: String
    @ViewState private var errorTexto: String?

    init(
        position: PosicionAgregada,
        existing: AjusteCosteManual?,
        onSave: @escaping (ModoAjusteCoste, Double, String) -> Void,
        onDelete: @escaping () -> Void
    ) {
        self.position = position
        self.existing = existing
        self.onSave = onSave
        self.onDelete = onDelete

        let defaultMode: ModoAjusteCoste = existing?.modo
            ?? (position.tieneTransferenciaSinImporte ? .soloTransferencia : .capitalTotal)
        _modo = ViewState(initialValue: defaultMode)

        let initialVal = existing?.importeEur ?? position.capitalInvertido
        _importeTexto = ViewState(initialValue: String(format: "%.2f", initialVal).replacingOccurrences(of: ".", with: ","))
        _nota = ViewState(initialValue: existing?.nota ?? "")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 3) {
                Text("Ajustar coste de adquisición")
                    .font(.title3.bold())
                Text("\(position.nombre) (\(position.simbolo))")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            Picker("Modo de ajuste", selection: $modo) {
                Text("Solo fila de transferencia (amount vacío)").tag(ModoAjusteCoste.soloTransferencia)
                Text("Capital invertido total de la posición").tag(ModoAjusteCoste.capitalTotal)
            }
            .pickerStyle(.radioGroup)

            VStack(alignment: .leading, spacing: 6) {
                Text(modo == .soloTransferencia ? "Coste real de la transferencia (€)" : "Capital invertido total (€)")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                TextField("Ej. 250,00", text: $importeTexto)
                    .textFieldStyle(.roundedBorder)
                    .monospacedDigit()
            }

            VStack(alignment: .leading, spacing: 6) {
                Text("Nota opcional")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                TextField("Ej. Compra original en exchange externo", text: $nota)
                    .textFieldStyle(.roundedBorder)
            }

            if let errorTexto {
                Text(errorTexto)
                    .font(.caption)
                    .foregroundStyle(.red)
            }

            HStack {
                if existing != nil {
                    Button("Eliminar ajuste", role: .destructive) {
                        onDelete()
                        dismiss()
                    }
                }
                Spacer()
                Button("Cancelar") {
                    dismiss()
                }
                .keyboardShortcut(.cancelAction)

                Button("Guardar") {
                    let parsed = CSVImporter.parseNumber(importeTexto)
                    guard parsed.isFinite, parsed >= 0, !importeTexto.trimmingCharacters(in: .whitespaces).isEmpty else {
                        errorTexto = "Introduce un importe válido en euros (≥ 0)."
                        return
                    }
                    onSave(modo, parsed, nota)
                    dismiss()
                }
                .buttonStyle(.borderedProminent)
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(22)
        .frame(width: 430)
    }
}
