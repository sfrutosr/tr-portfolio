import AppKit
import SwiftUI
import TRPortfolioCore

private enum CommandPaletteCategory: Int {
    case assets = 0
    case navigation = 1
    case actions = 2

    func title(lang: ResolvedLanguage) -> String {
        switch self {
        case .assets: return L10n.tr(.cmdPaletteSectionAssets, lang: lang)
        case .navigation: return L10n.tr(.cmdPaletteSectionNavigation, lang: lang)
        case .actions: return L10n.tr(.cmdPaletteSectionActions, lang: lang)
        }
    }
}

private struct CommandPaletteEntry: Identifiable {
    let id: String
    let category: CommandPaletteCategory
    let title: String
    let subtitle: String
    let searchBlob: String
    let systemImage: String
    let shortcutHint: String?
    let trailingText: String?
    let trailingColor: Color?
    let action: () -> Void
}

/// Paleta de comandos y búsqueda rápida global (`⌘K`) estilo Spotlight / Raycast con navegación por teclado.
struct CommandPaletteView: View {
    @Environment(PortfolioCoordinator.self) private var coordinator
    @Environment(LocalizationManager.self) private var l10n
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.openSettings) private var openSettings

    let onClose: () -> Void

    @ViewState private var query: String = ""
    @ViewState private var selectedIndex: Int = 0
    @FocusState private var isSearchFocused: Bool

    private var privacy: Bool { coordinator.privacyMode }

    private var allEntries: [CommandPaletteEntry] {
        var list: [CommandPaletteEntry] = []

        // 1. Activos en cartera del perfil activo
        if let perfil = coordinator.activeProfile {
            let resumen = coordinator.calcularResumen(perfil: perfil)
            for pos in resumen.posiciones {
                let tickerLabel = pos.tickerYahoo.isEmpty ? pos.simbolo : "\(pos.tickerYahoo) · \(pos.simbolo)"
                let valStr = pos.valorActual.map { l10n.eur($0, privacy: privacy) }
                let retColor: Color? = pos.rentabilidadEur.map { $0 >= 0 ? TRTheme.positive(colorScheme) : TRTheme.negative(colorScheme) }
                let trailing: String? = {
                    if let pct = pos.rentabilidadPct {
                        if let v = valStr, !privacy {
                            return "\(v) (\(l10n.pct(pct, signed: true)))"
                        }
                        return l10n.pct(pct, signed: true)
                    }
                    return valStr
                }()

                list.append(
                    CommandPaletteEntry(
                        id: "asset-\(pos.simbolo)",
                        category: .assets,
                        title: pos.nombre,
                        subtitle: tickerLabel,
                        searchBlob: "\(pos.nombre) \(pos.simbolo) \(pos.tickerYahoo)".folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .current),
                        systemImage: "chart.line.uptrend.xyaxis",
                        shortcutHint: nil,
                        trailingText: trailing,
                        trailingColor: retColor,
                        action: {
                            coordinator.quickOpenDetailPosition = pos
                            onClose()
                        }
                    )
                )
            }
        }

        // 2. Navegación entre vistas
        for section in SidebarSection.allCases {
            let secTitle = section.title(lang: l10n.resolved)
            list.append(
                CommandPaletteEntry(
                    id: "nav-\(section.rawValue)",
                    category: .navigation,
                    title: secTitle,
                    subtitle: l10n.t(.menuNavigation),
                    searchBlob: "\(secTitle) \(section.rawValue)".folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .current),
                    systemImage: section.systemImage,
                    shortcutHint: "⌘\(section.shortcutKey.character)",
                    trailingText: nil,
                    trailingColor: nil,
                    action: {
                        coordinator.selectedSection = section
                        onClose()
                    }
                )
            )
        }

        let settingsTitle = l10n.t(.cmdPaletteNavSettings)
        list.append(
            CommandPaletteEntry(
                id: "nav-settings",
                category: .navigation,
                title: settingsTitle,
                subtitle: "Preferences · Ajustes",
                searchBlob: "\(settingsTitle) ajustes settings preferencias".folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .current),
                systemImage: "gearshape",
                shortcutHint: "⌘,",
                trailingText: nil,
                trailingColor: nil,
                action: {
                    onClose()
                    openSettings()
                }
            )
        )

        // 3. Acciones rápidas
        let refreshTitle = l10n.t(.cmdPaletteActionRefresh)
        list.append(
            CommandPaletteEntry(
                id: "act-refresh",
                category: .actions,
                title: refreshTitle,
                subtitle: "Yahoo Finance · EUR",
                searchBlob: "\(refreshTitle) refresh actualizar precios quotes".folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .current),
                systemImage: "arrow.clockwise",
                shortcutHint: "⌘R",
                trailingText: nil,
                trailingColor: nil,
                action: {
                    onClose()
                    Task {
                        await coordinator.actualizarPrecios(perfil: coordinator.activeProfile, forzarReResolucion: false)
                    }
                }
            )
        )

        if !coordinator.isDemoMode && coordinator.activeProfile != nil {
            let importTitle = l10n.t(.cmdPaletteActionImportCSV)
            list.append(
                CommandPaletteEntry(
                    id: "act-import",
                    category: .actions,
                    title: importTitle,
                    subtitle: "CSV",
                    searchBlob: "\(importTitle) csv import importar trade republic".folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .current),
                    systemImage: "square.and.arrow.down",
                    shortcutHint: "⌘I",
                    trailingText: nil,
                    trailingColor: nil,
                    action: {
                        onClose()
                        coordinator.showImportCSVSheet = true
                    }
                )
            )
        }

        let privacyTitle = l10n.t(.cmdPaletteActionTogglePrivacy)
        list.append(
            CommandPaletteEntry(
                id: "act-privacy",
                category: .actions,
                title: privacyTitle,
                subtitle: coordinator.privacyMode ? l10n.t(.menuDisablePrivacy) : l10n.t(.menuEnablePrivacy),
                searchBlob: "\(privacyTitle) privacy privacidad ocultar blur".folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .current),
                systemImage: coordinator.privacyMode ? "eye" : "eye.slash",
                shortcutHint: "⌘P",
                trailingText: nil,
                trailingColor: nil,
                action: {
                    coordinator.privacyMode.toggle()
                    onClose()
                }
            )
        )

        let langTitle = l10n.t(.cmdPaletteActionSwitchLanguage)
        list.append(
            CommandPaletteEntry(
                id: "act-language",
                category: .actions,
                title: langTitle,
                subtitle: "ES ↔ EN",
                searchBlob: "\(langTitle) idioma language english spanish español".folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .current),
                systemImage: "globe",
                shortcutHint: nil,
                trailingText: nil,
                trailingColor: nil,
                action: {
                    l10n.selection = (l10n.resolved == .es) ? .en : .es
                    onClose()
                }
            )
        )

        if coordinator.isShowingDemoBanner {
            let exitTitle = l10n.t(.cmdPaletteActionExitDemo)
            list.append(
                CommandPaletteEntry(
                    id: "act-exit-demo",
                    category: .actions,
                    title: exitTitle,
                    subtitle: "Demo Portfolio",
                    searchBlob: "\(exitTitle) demo salir exit real".folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .current),
                    systemImage: "rectangle.portrait.and.arrow.right",
                    shortcutHint: nil,
                    trailingText: nil,
                    trailingColor: nil,
                    action: {
                        onClose()
                        coordinator.solicitarSalirModoDemo()
                    }
                )
            )
        } else {
            let demoTitle = l10n.t(.cmdPaletteActionLoadDemo)
            list.append(
                CommandPaletteEntry(
                    id: "act-load-demo",
                    category: .actions,
                    title: demoTitle,
                    subtitle: "64 ops · 2024–2026",
                    searchBlob: "\(demoTitle) demo ejemplo sample portfolio".folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .current),
                    systemImage: "sparkles.rectangle.stack",
                    shortcutHint: nil,
                    trailingText: nil,
                    trailingColor: nil,
                    action: {
                        onClose()
                        coordinator.solicitarModoDemo()
                    }
                )
            )
        }

        return list
    }

    private var filteredEntries: [CommandPaletteEntry] {
        let q = query
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .current)
        guard !q.isEmpty else { return allEntries }
        let tokens = q.split(separator: " ").map(String.init)
        return allEntries.filter { entry in
            tokens.allSatisfy { entry.searchBlob.contains($0) }
        }
    }

    var body: some View {
        let entries = filteredEntries

        ZStack {
            Color.black.opacity(colorScheme == .dark ? 0.42 : 0.22)
                .ignoresSafeArea()
                .onTapGesture {
                    onClose()
                }

            VStack(spacing: 0) {
                // Buscador superior
                HStack(spacing: 10) {
                    Image(systemName: "magnifyingglass")
                        .font(.title3.weight(.medium))
                        .foregroundStyle(.secondary)

                    TextField(l10n.t(.cmdPalettePlaceholder), text: $query)
                        .textFieldStyle(.plain)
                        .font(.title3)
                        .focused($isSearchFocused)
                        .onSubmit {
                            runSelected(in: entries)
                        }

                    if !query.isEmpty {
                        Button {
                            query = ""
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundStyle(.secondary)
                        }
                        .buttonStyle(.plain)
                    }

                    Text("ESC")
                        .font(.system(size: 10, weight: .semibold, design: .monospaced))
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 3)
                        .background(Color.primary.opacity(0.07), in: RoundedRectangle(cornerRadius: 5))
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 14)

                Divider().opacity(TRTheme.subtleDividerOpacity)

                if entries.isEmpty {
                    VStack(spacing: 8) {
                        Image(systemName: "magnifyingglass")
                            .font(.title2)
                            .foregroundStyle(.secondary)
                        Text(l10n.t(.cmdPaletteEmptyTitle))
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 44)
                } else {
                    ScrollViewReader { scrollProxy in
                        ScrollView {
                            LazyVStack(alignment: .leading, spacing: 2) {
                                ForEach(Array(entries.enumerated()), id: \.element.id) { idx, entry in
                                    if idx == 0 || entries[idx - 1].category != entry.category {
                                        Text(entry.category.title(lang: l10n.resolved))
                                            .font(.system(size: 10, weight: .semibold))
                                            .tracking(0.6)
                                            .foregroundStyle(.secondary)
                                            .padding(.horizontal, 14)
                                            .padding(.top, idx == 0 ? 10 : 14)
                                            .padding(.bottom, 4)
                                    }

                                    paletteRow(entry: entry, isSelected: idx == selectedIndex)
                                        .id(entry.id)
                                        .onTapGesture {
                                            entry.action()
                                        }
                                        .onHover { hovering in
                                            if hovering {
                                                selectedIndex = idx
                                            }
                                        }
                                }
                            }
                            .padding(.horizontal, 8)
                            .padding(.bottom, 10)
                        }
                        .frame(maxHeight: 370)
                        .onChange(of: selectedIndex) { _, newIdx in
                            if entries.indices.contains(newIdx) {
                                withAnimation(.easeOut(duration: 0.1)) {
                                    scrollProxy.scrollTo(entries[newIdx].id, anchor: .center)
                                }
                            }
                        }
                    }
                }

                Divider().opacity(TRTheme.subtleDividerOpacity)

                HStack {
                    Text(l10n.t(.cmdPaletteFooterHint))
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Text("⌘K")
                        .font(.caption2.monospaced().weight(.semibold))
                        .foregroundStyle(.secondary)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
            }
            .frame(width: 580)
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(colorScheme == .dark ? Color.black.opacity(0.32) : Color.white.opacity(0.55))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(
                        LinearGradient(
                            colors: [
                                Color.white.opacity(colorScheme == .dark ? 0.18 : 0.85),
                                Color.primary.opacity(0.08)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 1
                    )
            )
            .shadow(color: Color.black.opacity(colorScheme == .dark ? 0.45 : 0.18), radius: 28, x: 0, y: 12)
            .padding(.top, 56)
            .frame(maxHeight: .infinity, alignment: .top)
        }
        .onAppear {
            selectedIndex = 0
            DispatchQueue.main.async {
                isSearchFocused = true
            }
        }
        .onChange(of: query) { _, _ in
            selectedIndex = 0
        }
        .onKeyPress(.downArrow) {
            guard !entries.isEmpty else { return .ignored }
            selectedIndex = (selectedIndex + 1) % entries.count
            return .handled
        }
        .onKeyPress(.upArrow) {
            guard !entries.isEmpty else { return .ignored }
            selectedIndex = (selectedIndex - 1 + entries.count) % entries.count
            return .handled
        }
        .onKeyPress(.return) {
            runSelected(in: entries)
            return .handled
        }
        .onKeyPress(.escape) {
            onClose()
            return .handled
        }
    }

    private func runSelected(in entries: [CommandPaletteEntry]) {
        guard !entries.isEmpty else { return }
        let safeIdx = min(max(0, selectedIndex), entries.count - 1)
        entries[safeIdx].action()
    }

    private func paletteRow(entry: CommandPaletteEntry, isSelected: Bool) -> some View {
        HStack(spacing: 11) {
            Image(systemName: entry.systemImage)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(isSelected ? Color.white : TRTheme.emerald)
                .frame(width: 24, height: 24)
                .background(
                    isSelected ? TRTheme.emerald : TRTheme.emerald.opacity(0.12),
                    in: RoundedRectangle(cornerRadius: 6, style: .continuous)
                )

            VStack(alignment: .leading, spacing: 1) {
                Text(entry.title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                    .truncationMode(.tail)
                Text(entry.subtitle)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.tail)
            }

            Spacer(minLength: 8)

            if let trailing = entry.trailingText {
                Text(trailing)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(entry.trailingColor ?? .secondary)
                    .monospacedDigit()
            }

            if let shortcut = entry.shortcutHint {
                Text(shortcut)
                    .font(.system(size: 11, weight: .medium, design: .monospaced))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(Color.primary.opacity(0.07), in: RoundedRectangle(cornerRadius: 5))
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(
            isSelected ? Color.primary.opacity(colorScheme == .dark ? 0.11 : 0.08) : Color.clear,
            in: RoundedRectangle(cornerRadius: 9, style: .continuous)
        )
        .contentShape(Rectangle())
    }
}
