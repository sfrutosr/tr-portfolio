import AppKit
import SwiftUI
import TRPortfolioCore

private enum PositionsDisplayMode: String, CaseIterable, Identifiable {
    case tabla = "Tabla"
    case mapa = "Mapa"

    var id: String { rawValue }

    var icon: String {
        switch self {
        case .tabla: return "list.bullet"
        case .mapa: return "square.grid.2x2"
        }
    }
}

struct PositionsView: View {
    @Environment(PortfolioCoordinator.self) private var coordinator
    @Environment(\.colorScheme) private var colorScheme

    let perfil: Perfil
    let resumen: ResumenCartera

    @ViewState private var searchText: String = ""
    @ViewState private var displayMode: PositionsDisplayMode = .tabla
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
                    // Barra de búsqueda rápida (⌘F) + selector discreto Tabla | Mapa
                    HStack(spacing: 12) {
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

                        // Selector tipo cápsula: Tabla | Mapa
                        HStack(spacing: 2) {
                            ForEach(PositionsDisplayMode.allCases) { mode in
                                let active = displayMode == mode
                                Button {
                                    displayMode = mode
                                } label: {
                                    HStack(spacing: 5) {
                                        Image(systemName: mode.icon)
                                            .font(.caption2.weight(.semibold))
                                        Text(mode.rawValue)
                                            .font(.caption.weight(.semibold))
                                    }
                                    .padding(.horizontal, 11)
                                    .padding(.vertical, 6)
                                    .background(active ? Color.primary : Color.clear, in: Capsule())
                                    .foregroundStyle(active ? Color(nsColor: .windowBackgroundColor) : .secondary)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(3)
                        .background(Color.primary.opacity(0.06), in: Capsule())
                    }

                    if displayMode == .mapa {
                        if filteredAndSorted.isEmpty {
                            ContentUnavailableView(
                                "Sin coincidencias",
                                systemImage: "magnifyingglass",
                                description: Text("Ningún activo coincide con «\(searchText)».")
                            )
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                            .trCard(cornerRadius: 16)
                        } else {
                            PortfolioTreemapView(
                                posiciones: filteredAndSorted,
                                privacy: privacy,
                                onSelect: { pos in
                                    selectedDetailPosition = pos
                                }
                            )
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                            .padding(14)
                            .trCard(cornerRadius: 16)
                        }
                    } else {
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

/// Mapa de calor (Squarified Treemap) nativo en SwiftUI proporcional al valor actual en EUR y coloreado por rentabilidad %.
struct PortfolioTreemapView: View {
    @Environment(\.colorScheme) private var colorScheme

    let posiciones: [PosicionAgregada]
    let privacy: Bool
    let onSelect: (PosicionAgregada) -> Void

    @ViewState private var hoveredSymbol: String?

    private var positionsBySymbol: [String: PosicionAgregada] {
        Dictionary(uniqueKeysWithValues: posiciones.map { ($0.simbolo, $0) })
    }

    private func tileFillColor(for pct: Double?) -> Color {
        guard let pct, pct.isFinite, abs(pct) >= 0.05 else {
            return colorScheme == .dark
                ? Color(red: 0.23, green: 0.25, blue: 0.29)
                : Color(red: 0.44, green: 0.48, blue: 0.54)
        }
        let t = min(1.0, max(0.15, abs(pct) / 18.0))
        if pct > 0 {
            return colorScheme == .dark
                ? Color(red: 0.03 + (1 - t) * 0.07, green: 0.34 + t * 0.32, blue: 0.21 + t * 0.15)
                : Color(red: 0.04 + (1 - t) * 0.10, green: 0.40 + t * 0.22, blue: 0.23 + t * 0.11)
        } else {
            return colorScheme == .dark
                ? Color(red: 0.48 + t * 0.36, green: 0.12 + (1 - t) * 0.08, blue: 0.15 + (1 - t) * 0.08)
                : Color(red: 0.58 + t * 0.26, green: 0.13 + (1 - t) * 0.10, blue: 0.18 + (1 - t) * 0.08)
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Mapa de calor por valor actual (EUR)")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                Spacer()
                HStack(spacing: 10) {
                    legendDot(color: TRTheme.negative(colorScheme), label: "Negativo")
                    legendDot(color: .secondary, label: "0 % / sin precio")
                    legendDot(color: TRTheme.positive(colorScheme), label: "Positivo")
                }
                .font(.caption2)
                .foregroundStyle(.secondary)
            }

            GeometryReader { geo in
                let w = max(1, Double(geo.size.width))
                let h = max(1, Double(geo.size.height))
                let inputs = posiciones.map { pos in
                    TreemapInput(id: pos.simbolo, weight: max(0, pos.valorActual ?? pos.capitalInvertido))
                }
                let rects = TreemapEngine.layout(items: inputs, width: w, height: h)
                let lookup = positionsBySymbol

                ZStack(alignment: .topLeading) {
                    ForEach(rects) { rect in
                        if let pos = lookup[rect.id] {
                            let isHovered = hoveredSymbol == pos.simbolo
                            let inset: CGFloat = 2.5
                            let tileW = max(1, CGFloat(rect.width) - inset * 2)
                            let tileH = max(1, CGFloat(rect.height) - inset * 2)

                            treemapTile(pos: pos, rect: rect, width: tileW, height: tileH, isHovered: isHovered)
                                .position(
                                    x: CGFloat(rect.x + rect.width / 2.0),
                                    y: CGFloat(rect.y + rect.height / 2.0)
                                )
                                .onTapGesture {
                                    onSelect(pos)
                                }
                                .onHover { hovering in
                                    if hovering {
                                        hoveredSymbol = pos.simbolo
                                        NSCursor.pointingHand.push()
                                    } else {
                                        if hoveredSymbol == pos.simbolo { hoveredSymbol = nil }
                                        NSCursor.pop()
                                    }
                                }
                        }
                    }
                }
                .overlay(alignment: .bottomLeading) {
                    if let sym = hoveredSymbol, let pos = lookup[sym] {
                        treemapTooltip(for: pos)
                            .padding(10)
                            .allowsHitTesting(false)
                    }
                }
            }
            .frame(minHeight: 340)
        }
    }

    private func legendDot(color: Color, label: String) -> some View {
        HStack(spacing: 4) {
            Circle()
                .fill(color)
                .frame(width: 7, height: 7)
            Text(label)
        }
    }

    @ViewBuilder
    private func treemapTile(
        pos: PosicionAgregada,
        rect: TreemapRect,
        width: CGFloat,
        height: CGFloat,
        isHovered: Bool
    ) -> some View {
        let shape = RoundedRectangle(cornerRadius: min(10, min(width, height) / 4), style: .continuous)
        let shortLabel = pos.tickerYahoo.isEmpty ? pos.simbolo : pos.tickerYahoo

        ZStack {
            shape
                .fill(tileFillColor(for: pos.rentabilidadPct))
                .overlay(
                    shape.strokeBorder(
                        isHovered ? Color.white.opacity(0.85) : Color.white.opacity(0.14),
                        lineWidth: isHovered ? 2 : 0.8
                    )
                )

            if width >= 112 && height >= 74 {
                VStack(alignment: .leading, spacing: 3) {
                    Text(pos.nombre)
                        .font(.subheadline.weight(.bold))
                        .lineLimit(height >= 110 ? 2 : 1)
                        .truncationMode(.tail)
                    Spacer(minLength: 2)
                    if let pct = pos.rentabilidadPct {
                        Text(TRFormatters.formatPercent(pct, signed: true))
                            .font(.callout.weight(.bold))
                            .monospacedDigit()
                    } else {
                        Text("Sin precio")
                            .font(.caption2)
                            .opacity(0.85)
                    }
                    HStack(spacing: 5) {
                        Text(TRFormatters.formatPercent(rect.weightPct))
                            .font(.caption2.weight(.semibold))
                            .monospacedDigit()
                            .opacity(0.9)
                        if width >= 155, let mv = pos.valorActual {
                            Text("· \(TRFormatters.formatEUR(mv, privacy: privacy))")
                                .font(.caption2)
                                .monospacedDigit()
                                .opacity(0.85)
                                .lineLimit(1)
                        }
                    }
                }
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .padding(10)
            } else if width >= 66 && height >= 42 {
                VStack(alignment: .leading, spacing: 2) {
                    Text(shortLabel)
                        .font(.caption.weight(.bold))
                        .lineLimit(1)
                        .truncationMode(.tail)
                    if let pct = pos.rentabilidadPct {
                        Text(TRFormatters.formatPercent(pct, signed: true))
                            .font(.caption2.weight(.semibold))
                            .monospacedDigit()
                    } else {
                        Text(TRFormatters.formatPercent(rect.weightPct))
                            .font(.caption2)
                            .monospacedDigit()
                    }
                }
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .padding(6)
            } else if width >= 36 && height >= 20 {
                Text(shortLabel)
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .padding(.horizontal, 3)
            }
        }
        .frame(width: width, height: height)
        .clipped()
    }

    private func treemapTooltip(for pos: PosicionAgregada) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                Text(pos.nombre)
                    .font(.caption.weight(.bold))
                Text(pos.tickerYahoo.isEmpty ? pos.simbolo : "\(pos.simbolo) · \(pos.tickerYahoo)")
                    .font(.caption2.monospaced())
                    .foregroundStyle(.secondary)
            }

            HStack(spacing: 14) {
                VStack(alignment: .leading, spacing: 1) {
                    Text("Valor actual")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                    Text(pos.valorActual.map { TRFormatters.formatEUR($0, privacy: privacy) } ?? "—")
                        .font(.caption.weight(.semibold))
                        .monospacedDigit()
                }

                VStack(alignment: .leading, spacing: 1) {
                    Text("Invertido")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                    Text(TRFormatters.formatEUR(pos.capitalInvertido, privacy: privacy))
                        .font(.caption.weight(.semibold))
                        .monospacedDigit()
                }

                VStack(alignment: .leading, spacing: 1) {
                    Text("Rentabilidad")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                    if let pnl = pos.rentabilidadEur {
                        let col = pnl >= 0 ? TRTheme.positive(colorScheme) : TRTheme.negative(colorScheme)
                        let pctTxt = pos.rentabilidadPct.map { " (\(TRFormatters.formatPercent($0, signed: true)))" } ?? ""
                        Text("\(TRFormatters.formatSignedEUR(pnl, privacy: privacy))\(pctTxt)")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(col)
                            .monospacedDigit()
                    } else {
                        Text("—")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }

                VStack(alignment: .leading, spacing: 1) {
                    Text("Peso")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                    Text(TRFormatters.formatPercent(pos.pesoCarteraPct))
                        .font(.caption.weight(.semibold))
                        .monospacedDigit()
                }
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 10))
        .overlay(
            RoundedRectangle(cornerRadius: 10)
                .strokeBorder(Color.primary.opacity(0.14), lineWidth: 1)
        )
        .shadow(color: .black.opacity(0.18), radius: 8, y: 3)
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
