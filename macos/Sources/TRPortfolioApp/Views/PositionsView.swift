import AppKit
import SwiftUI
import TRPortfolioCore

struct PositionsView: View {
    @Environment(PortfolioCoordinator.self) private var coordinator
    @Environment(\.colorScheme) private var colorScheme

    let perfil: Perfil
    let resumen: ResumenCartera

    @ViewState private var searchText: String = ""
    @ViewState private var sortColumn: PositionSortColumn = .valorActual
    @ViewState private var sortAscending: Bool = false
    @ViewState private var editingCostPosition: PosicionAgregada?
    @ViewState private var selectedDetailPosition: PosicionAgregada?
    @ViewState private var hoveredRowID: String?
    @FocusState private var isSearchFocused: Bool

    private var privacy: Bool { coordinator.privacyMode }

    private var positiveColor: Color {
        TRTheme.positive(colorScheme)
    }

    private var negativeColor: Color {
        TRTheme.negative(colorScheme)
    }

    private var filteredAndSorted: [PosicionAgregada] {
        let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let filtered: [PosicionAgregada]
        if q.isEmpty {
            filtered = resumen.posiciones
        } else {
            filtered = resumen.posiciones.filter {
                $0.nombre.lowercased().contains(q)
                    || $0.simbolo.lowercased().contains(q)
                    || $0.tickerYahoo.lowercased().contains(q)
            }
        }
        return PortfolioEngine.ordenarPosiciones(filtered, por: sortColumn, ascendente: sortAscending)
    }

    private func handleHeaderTap(_ column: PositionSortColumn) {
        if sortColumn == column {
            sortAscending.toggle()
        } else {
            sortColumn = column
            sortAscending = column.defaultAscending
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
                VStack(spacing: 12) {
                    // Barra de búsqueda rápida enfocable con ⌘F
                    HStack(spacing: 8) {
                        Image(systemName: "magnifyingglass")
                            .foregroundStyle(.secondary)
                        TextField("Buscar activo, ISIN o ticker… (⌘F)", text: $searchText)
                            .textFieldStyle(.plain)
                            .focused($isSearchFocused)
                        if !searchText.isEmpty {
                            Button {
                                searchText = ""
                            } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .foregroundStyle(.secondary)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .trCard(cornerRadius: 10, thin: true)

                    VStack(spacing: 0) {
                        // Cabecera ordenable fija
                        headerRow
                        Divider()

                        // Filas ordenadas y filtradas
                        if filteredAndSorted.isEmpty {
                            ContentUnavailableView(
                                "Sin coincidencias",
                                systemImage: "magnifyingglass",
                                description: Text("Ningún activo coincide con «\(searchText)».")
                            )
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                        } else {
                            ScrollView {
                                LazyVStack(spacing: 0) {
                                    ForEach(Array(filteredAndSorted.enumerated()), id: \.element.id) { idx, pos in
                                        positionRow(pos)
                                        if idx < filteredAndSorted.count - 1 {
                                            Divider()
                                                .opacity(TRTheme.subtleDividerOpacity)
                                                .padding(.horizontal, 16)
                                        }
                                    }
                                }
                            }
                        }
                    }
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .trCard(cornerRadius: 16)
                }
                .padding(20)
            }
        }
        .navigationTitle("Posiciones (\(resumen.posiciones.count))")
        .onChange(of: coordinator.focusPositionsSearchTrigger) { _, _ in
            isSearchFocused = true
        }
        .sheet(item: $selectedDetailPosition) { pos in
            AssetDetailSheet(perfil: perfil, position: pos)
        }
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

    // MARK: - Cabecera clicable con chevron y cursor pointingHand

    private var headerRow: some View {
        HStack(spacing: 12) {
            SortableHeaderButton(
                column: .activo,
                activeColumn: sortColumn,
                ascending: sortAscending,
                alignment: .leading,
                action: { handleHeaderTap(.activo) }
            )
            .frame(maxWidth: .infinity, alignment: .leading)

            SortableHeaderButton(
                column: .participaciones,
                activeColumn: sortColumn,
                ascending: sortAscending,
                alignment: .trailing,
                action: { handleHeaderTap(.participaciones) }
            )
            .frame(width: 148, alignment: .trailing)

            SortableHeaderButton(
                column: .precioActual,
                activeColumn: sortColumn,
                ascending: sortAscending,
                alignment: .trailing,
                action: { handleHeaderTap(.precioActual) }
            )
            .frame(width: 132, alignment: .trailing)

            SortableHeaderButton(
                column: .capitalInvertido,
                activeColumn: sortColumn,
                ascending: sortAscending,
                alignment: .trailing,
                action: { handleHeaderTap(.capitalInvertido) }
            )
            .frame(width: 132, alignment: .trailing)

            SortableHeaderButton(
                column: .valorActual,
                activeColumn: sortColumn,
                ascending: sortAscending,
                alignment: .trailing,
                action: { handleHeaderTap(.valorActual) }
            )
            .frame(width: 124, alignment: .trailing)

            SortableHeaderButton(
                column: .rentabilidad,
                activeColumn: sortColumn,
                ascending: sortAscending,
                alignment: .trailing,
                action: { handleHeaderTap(.rentabilidad) }
            )
            .frame(width: 124, alignment: .trailing)
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 11)
        .background(Color.primary.opacity(0.025))
    }

    // MARK: - Fila compacta de 2 líneas

    private func positionRow(_ pos: PosicionAgregada) -> some View {
        HStack(spacing: 12) {
            // 1. Activo (Nombre + ISIN/ticker + badges)
            VStack(alignment: .leading, spacing: 3) {
                Text(pos.nombre)
                    .font(.body.weight(.semibold))
                    .lineLimit(1)
                    .truncationMode(.tail)
                HStack(spacing: 5) {
                    Text(pos.tickerYahoo.isEmpty ? pos.simbolo : "\(pos.simbolo) · \(pos.tickerYahoo)")
                        .font(.caption.monospaced())
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                    if let fxBadge = pos.conversionDivisaEtiqueta {
                        let fxTooltip: String = {
                            if let rate = pos.tasaCambioAplicada {
                                return "Precio convertido automáticamente de \(pos.divisaOriginal) a EUR (1 \(pos.divisaOriginal) = \(String(format: "%.4f", rate).replacingOccurrences(of: ".", with: ",")) €)"
                            }
                            return "Precio convertido automáticamente de \(pos.divisaOriginal) a EUR"
                        }()
                        TRBadgePill(text: fxBadge, color: .blue)
                            .help(fxTooltip)
                    }
                    if pos.factorSplitCombinado != 1 {
                        TRBadgePill(text: "Split \(Int(pos.factorSplitCombinado)):1", color: .orange)
                    }
                    if pos.costeAjustadoManual {
                        TRBadgePill(text: "Coste ajustado", color: .purple)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            // 2. Títulos / P. medio
            VStack(alignment: .trailing, spacing: 2) {
                Text(TRFormatters.formatShares(pos.participaciones))
                    .font(.body.weight(.semibold))
                    .monospacedDigit()
                Text("P. medio: \(TRFormatters.formatEUR(pos.precioMedioCompra))")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
                    .lineLimit(1)
            }
            .frame(width: 148, alignment: .trailing)

            // 3. Precio actual / Cierre
            VStack(alignment: .trailing, spacing: 2) {
                Text(pos.precioActual.map { TRFormatters.formatEUR($0) } ?? "—")
                    .font(.body.weight(.semibold))
                    .monospacedDigit()
                Text("Cierre: \(TRFormatters.formatISODateToES(pos.fechaCierre))")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            .frame(width: 132, alignment: .trailing)

            // 4. Invertido + lápiz de ajuste manual + Comisiones
            VStack(alignment: .trailing, spacing: 2) {
                HStack(spacing: 5) {
                    Text(TRFormatters.formatEUR(pos.capitalInvertido, privacy: privacy))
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
                    .onHover { hovering in
                        if hovering { NSCursor.pointingHand.push() } else { NSCursor.pop() }
                    }
                    .help(pos.costeAjustadoManual
                          ? "Editar o eliminar el ajuste manual de coste"
                          : "Ajustar manualmente el coste de adquisición (€)")
                }
                Text("Com: \(TRFormatters.formatEUR(pos.comisiones, privacy: privacy))")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }
            .frame(width: 132, alignment: .trailing)

            // 5. Valor actual + Peso
            VStack(alignment: .trailing, spacing: 2) {
                Text(pos.valorActual.map { TRFormatters.formatEUR($0, privacy: privacy) } ?? "—")
                    .font(.body.weight(.semibold))
                    .monospacedDigit()
                Text(TRFormatters.formatPercent(pos.pesoCarteraPct))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }
            .frame(width: 124, alignment: .trailing)

            // 6. Rentabilidad (€ + %)
            VStack(alignment: .trailing, spacing: 2) {
                if let pnl = pos.rentabilidadEur {
                    let col: Color = pnl >= 0 ? positiveColor : negativeColor
                    Text(TRFormatters.formatSignedEUR(pnl, privacy: privacy))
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
            .frame(width: 124, alignment: .trailing)
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 11)
        .contentShape(Rectangle())
        .background(hoveredRowID == pos.id ? TRTheme.rowHover : Color.clear)
        .onTapGesture {
            selectedDetailPosition = pos
        }
        .onHover { hovering in
            hoveredRowID = hovering ? pos.id : (hoveredRowID == pos.id ? nil : hoveredRowID)
        }
    }
}

/// Cabecera de columna clicable con indicador SF Symbol (`chevron.up` / `chevron.down`) y cursor `pointingHand`.
private struct SortableHeaderButton: View {
    let column: PositionSortColumn
    let activeColumn: PositionSortColumn
    let ascending: Bool
    let alignment: Alignment
    let action: () -> Void

    @ViewState private var isHovered: Bool = false

    private var isActive: Bool {
        column == activeColumn
    }

    var body: some View {
        Button(action: action) {
            HStack(spacing: 4) {
                if alignment == .trailing {
                    Spacer(minLength: 0)
                }
                Text(column.titulo.uppercased())
                    .font(.caption2.weight(.semibold))
                    .tracking(0.4)
                    .lineLimit(1)
                if isActive {
                    Image(systemName: ascending ? "chevron.up" : "chevron.down")
                        .font(.system(size: 9, weight: .bold))
                }
                if alignment == .leading {
                    Spacer(minLength: 0)
                }
            }
            .foregroundStyle(isActive || isHovered ? Color.primary : Color.secondary)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            isHovered = hovering
            if hovering {
                NSCursor.pointingHand.push()
            } else {
                NSCursor.pop()
            }
        }
        .help("Ordenar por \(column.titulo)")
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
