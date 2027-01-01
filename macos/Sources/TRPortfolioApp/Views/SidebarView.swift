import AppKit
import SwiftUI
import TRPortfolioCore

/// Barra lateral moderna con cabecera de marca, selección en verde esmeralda con barra de acento,
/// encabezados de sección discretos y pie de accesos rápidos (`⌘K`, `⌘,` y estado `100 % local`).
/// Mantiene la translucidez nativa `.sidebar` / `.behindWindow` de `NavigationSplitView` sin alterar el `NSWindow` ni la toolbar.
struct SidebarView: View {
    @Environment(PortfolioCoordinator.self) private var coordinator
    @Environment(LocalizationManager.self) private var l10n
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.openSettings) private var openSettings

    private static let cachedBundleAppIcon: NSImage? = {
        if let url = Bundle.main.url(forResource: "AppIcon", withExtension: "icns"),
           let img = NSImage(contentsOf: url) {
            return img
        }
        return nil
    }()

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            brandHeader

            ScrollView(.vertical, showsIndicators: false) {
                VStack(alignment: .leading, spacing: 3) {
                    sectionHeader(l10n.t(.sidebarSectionPortfolio))
                        .padding(.top, 2)

                    navRow(.resumen)
                    navRow(.posiciones)
                    navRow(.dividendos)

                    sectionHeader(l10n.t(.sidebarSectionPlanning))
                        .padding(.top, 16)

                    navRow(.rebalanceo)
                    navRow(.simulador)
                    navRow(.fiscalidad)
                }
                .padding(.horizontal, 10)
                .padding(.bottom, 12)
            }

            Spacer(minLength: 6)

            footerSection
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    // MARK: - 1. Cabecera de marca

    private var brandHeader: some View {
        HStack(spacing: 10) {
            appMiniIcon

            VStack(alignment: .leading, spacing: 1) {
                Text("TR Portfolio")
                    .font(.system(size: 13.5, weight: .bold))
                    .foregroundStyle(.primary)
                    .lineLimit(1)

                Text("v\(coordinator.currentAppVersion)")
                    .font(.system(size: 10, weight: .medium, design: .monospaced))
                    .foregroundStyle(.secondary.opacity(0.8))
            }

            Spacer(minLength: 0)
        }
        .padding(.horizontal, 14)
        .padding(.top, 8)
        .padding(.bottom, 16)
    }

    @ViewBuilder
    private var appMiniIcon: some View {
        if let iconImage = Self.cachedBundleAppIcon {
            Image(nsImage: iconImage)
                .resizable()
                .interpolation(.high)
                .aspectRatio(contentMode: .fit)
                .frame(width: 28, height: 28)
        } else {
            ZStack {
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [Color(red: 0.09, green: 0.10, blue: 0.12), Color(red: 0.04, green: 0.05, blue: 0.06)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                Image(systemName: "chart.line.uptrend.xyaxis")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(TRTheme.emerald)
            }
            .frame(width: 26, height: 26)
            .overlay(
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .strokeBorder(Color.white.opacity(0.12), lineWidth: 0.75)
            )
        }
    }

    // MARK: - 2. Encabezados y filas de navegación

    private func sectionHeader(_ title: String) -> some View {
        Text(title.uppercased())
            .font(.system(size: 10.5, weight: .semibold))
            .tracking(0.65)
            .foregroundStyle(Color.primary.opacity(0.48))
            .padding(.horizontal, 10)
            .padding(.bottom, 4)
    }

    private func navRow(_ section: SidebarSection) -> some View {
        let isSelected = (coordinator.selectedSection ?? .resumen) == section
        return SidebarNavRow(
            title: section.title(lang: l10n.resolved),
            systemImage: isSelected ? section.activeSystemImage : section.systemImage,
            isSelected: isSelected,
            action: {
                coordinator.selectedSection = section
            }
        )
    }

    // MARK: - 3. Pie de accesos rápidos y distintivo local

    private var footerSection: some View {
        VStack(alignment: .leading, spacing: 3) {
            Divider()
                .opacity(TRTheme.subtleDividerOpacity)
                .padding(.horizontal, 12)
                .padding(.bottom, 6)

            SidebarFooterActionRow(
                title: l10n.t(.sidebarSearchButton),
                systemImage: "magnifyingglass",
                shortcutBadge: "⌘K",
                action: {
                    coordinator.showCommandPalette = true
                }
            )
            .padding(.horizontal, 10)

            SidebarFooterActionRow(
                title: l10n.t(.cmdPaletteNavSettings),
                systemImage: "gearshape",
                shortcutBadge: "⌘,",
                action: {
                    openSettings()
                }
            )
            .padding(.horizontal, 10)

            HStack(spacing: 6) {
                Circle()
                    .fill(TRTheme.emerald)
                    .frame(width: 6, height: 6)
                Text(l10n.t(.sidebarLocalBadge))
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.secondary.opacity(0.82))
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 18)
            .padding(.top, 8)
            .padding(.bottom, 12)
        }
    }
}

// MARK: - Fila de navegación personalizada con hover local

private struct SidebarNavRow: View {
    @Environment(\.colorScheme) private var colorScheme

    let title: String
    let systemImage: String
    let isSelected: Bool
    let action: () -> Void

    @ViewState private var isHovered: Bool = false

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 9, style: .continuous)
        let activeColor = TRTheme.positive(colorScheme)

        Button(action: action) {
            HStack(spacing: 9) {
                Capsule()
                    .fill(isSelected ? TRTheme.emerald : Color.clear)
                    .frame(width: 3, height: 16)

                Image(systemName: systemImage)
                    .font(.system(size: 13.5, weight: isSelected ? .semibold : .regular))
                    .foregroundStyle(isSelected ? activeColor : (isHovered ? Color.primary.opacity(0.82) : Color.secondary))
                    .frame(width: 18, alignment: .center)

                Text(title)
                    .font(.system(size: 13, weight: isSelected ? .semibold : .regular))
                    .foregroundStyle(isSelected ? Color.primary : (isHovered ? Color.primary : Color.primary.opacity(0.78)))
                    .lineLimit(1)
                    .truncationMode(.tail)

                Spacer(minLength: 4)
            }
            .padding(.leading, 6)
            .padding(.trailing, 10)
            .padding(.vertical, 7)
            .background {
                if isSelected {
                    shape
                        .fill(TRTheme.emerald.opacity(colorScheme == .dark ? 0.15 : 0.13))
                        .overlay(
                            shape.strokeBorder(TRTheme.emerald.opacity(colorScheme == .dark ? 0.22 : 0.18), lineWidth: 0.5)
                        )
                } else if isHovered {
                    shape.fill(Color.primary.opacity(colorScheme == .dark ? 0.065 : 0.055))
                }
            }
            .contentShape(shape)
        }
        .buttonStyle(.plain)
        .animation(.easeOut(duration: 0.12), value: isHovered)
        .animation(.easeOut(duration: 0.14), value: isSelected)
        .onHover { hovering in
            if isHovered != hovering {
                isHovered = hovering
            }
            if hovering { NSCursor.pointingHand.push() } else { NSCursor.pop() }
        }
    }
}

// MARK: - Botón discreto del pie del sidebar (Buscar… ⌘K / Ajustes ⌘,)

private struct SidebarFooterActionRow: View {
    @Environment(\.colorScheme) private var colorScheme

    let title: String
    let systemImage: String
    let shortcutBadge: String
    let action: () -> Void

    @ViewState private var isHovered: Bool = false

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 8, style: .continuous)

        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: systemImage)
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundStyle(isHovered ? Color.primary.opacity(0.85) : Color.secondary)
                    .frame(width: 18, alignment: .center)

                Text(title)
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundStyle(isHovered ? Color.primary : Color.secondary)
                    .lineLimit(1)

                Spacer(minLength: 4)

                Text(shortcutBadge)
                    .font(.system(size: 10, weight: .medium, design: .monospaced))
                    .foregroundStyle(.secondary.opacity(0.85))
                    .padding(.horizontal, 5)
                    .padding(.vertical, 2)
                    .background(
                        Color.primary.opacity(colorScheme == .dark ? 0.08 : 0.06),
                        in: RoundedRectangle(cornerRadius: 4.5, style: .continuous)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 4.5, style: .continuous)
                            .strokeBorder(Color.primary.opacity(0.08), lineWidth: 0.5)
                    )
            }
            .padding(.horizontal, 9)
            .padding(.vertical, 6)
            .background(
                isHovered ? Color.primary.opacity(colorScheme == .dark ? 0.065 : 0.055) : Color.clear,
                in: shape
            )
            .contentShape(shape)
        }
        .buttonStyle(.plain)
        .animation(.easeOut(duration: 0.12), value: isHovered)
        .onHover { hovering in
            if isHovered != hovering {
                isHovered = hovering
            }
            if hovering { NSCursor.pointingHand.push() } else { NSCursor.pop() }
        }
    }
}
