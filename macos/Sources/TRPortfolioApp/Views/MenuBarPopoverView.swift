import AppKit
import SwiftUI
import TRPortfolioCore

struct MenuBarPopoverView: View {
    @Environment(PortfolioCoordinator.self) private var coordinator
    @Environment(LocalizationManager.self) private var l10n
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.openWindow) private var openWindow

    private var privacy: Bool { coordinator.privacyMode }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let perfil = coordinator.activeProfile {
                let resumen = coordinator.calcularResumen(perfil: perfil)
                let series1D = coordinator.calcularSerieTemporal(perfil: perfil, range: .oneDay, lang: l10n.resolved)

                HStack(spacing: 8) {
                    Image(systemName: "chart.line.uptrend.xyaxis")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(TRTheme.positive(colorScheme))

                    VStack(alignment: .leading, spacing: 1) {
                        Text("TR Portfolio")
                            .font(.subheadline.weight(.semibold))
                        Text(perfil.nombre)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }

                    Spacer()

                    Button {
                        coordinator.privacyMode.toggle()
                    } label: {
                        Image(systemName: privacy ? "eye.slash" : "eye")
                            .font(.caption)
                            .foregroundStyle(privacy ? Color.accentColor : Color.secondary)
                            .padding(5)
                            .background(Color.primary.opacity(0.06), in: Circle())
                    }
                    .buttonStyle(.plain)
                    .help(privacy ? l10n.t(.menuDisablePrivacy) : l10n.t(.menuEnablePrivacy))
                }

                VStack(alignment: .leading, spacing: 3) {
                    Text(resumen.valorActualTotal.map { l10n.eur($0, privacy: privacy) } ?? "—")
                        .font(.system(size: 24, weight: .bold))
                        .monospacedDigit()

                    if series1D.hasHistory, let deltaEur = series1D.deltaEur {
                        let col = deltaEur >= 0 ? TRTheme.positive(colorScheme) : TRTheme.negative(colorScheme)
                        HStack(spacing: 5) {
                            Image(systemName: deltaEur >= 0 ? "arrow.up.right" : "arrow.down.right")
                                .font(.caption2.bold())
                            Text(l10n.signedEur(deltaEur, privacy: privacy))
                                .font(.caption.bold())
                                .monospacedDigit()
                            if let pct = series1D.deltaPct {
                                Text("(\(l10n.pct(pct, signed: true)))")
                                    .font(.caption.weight(.semibold))
                                    .monospacedDigit()
                            }
                            Text("· 1D")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                        .foregroundStyle(col)
                    } else if let pnl = resumen.rentabilidadNoRealizadaEur {
                        let col = pnl >= 0 ? TRTheme.positive(colorScheme) : TRTheme.negative(colorScheme)
                        HStack(spacing: 5) {
                            Text(l10n.signedEur(pnl, privacy: privacy))
                                .font(.caption.bold())
                                .monospacedDigit()
                            if let pct = resumen.rentabilidadNoRealizadaPct {
                                Text("(\(l10n.pct(pct, signed: true)))")
                                    .font(.caption.weight(.semibold))
                                    .monospacedDigit()
                            }
                            Text(l10n.t(.menuBarTotalLabel))
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                        .foregroundStyle(col)
                    }
                }

                let top3 = Array(resumen.posiciones.prefix(3))
                if !top3.isEmpty {
                    Divider().opacity(TRTheme.subtleDividerOpacity)

                    VStack(alignment: .leading, spacing: 7) {
                        Text(l10n.t(.menuBarTopAssets))
                            .font(.caption2.weight(.semibold))
                            .tracking(0.4)
                            .foregroundStyle(.secondary)

                        ForEach(top3) { pos in
                            let dayPct = coordinator.variacionDiariaPct(para: pos.simbolo)
                            HStack(spacing: 8) {
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(pos.nombre)
                                        .font(.caption.weight(.semibold))
                                        .lineLimit(1)
                                        .truncationMode(.tail)
                                    Text("\(pos.tickerYahoo.isEmpty ? pos.simbolo : pos.tickerYahoo) · \(l10n.pct(pos.pesoCarteraPct))")
                                        .font(.caption2)
                                        .foregroundStyle(.secondary)
                                        .monospacedDigit()
                                }

                                Spacer()

                                VStack(alignment: .trailing, spacing: 1) {
                                    Text(pos.valorActual.map { l10n.eur($0, privacy: privacy) } ?? "—")
                                        .font(.caption.weight(.semibold))
                                        .monospacedDigit()
                                    if let dayPct {
                                        let col = dayPct >= 0 ? TRTheme.positive(colorScheme) : TRTheme.negative(colorScheme)
                                        Text(l10n.pct(dayPct, signed: true))
                                            .font(.caption2.weight(.semibold))
                                            .foregroundStyle(col)
                                            .monospacedDigit()
                                    } else {
                                        Text("—")
                                            .font(.caption2)
                                            .foregroundStyle(.secondary)
                                    }
                                }
                            }
                        }
                    }
                }
            } else {
                VStack(alignment: .leading, spacing: 6) {
                    Text("TR Portfolio")
                        .font(.headline)
                    Text(l10n.t(.menuBarEmptyPrompt))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            Divider().opacity(TRTheme.subtleDividerOpacity)

            HStack(spacing: 8) {
                Button {
                    openMainWindow()
                } label: {
                    Label(l10n.t(.menuBarOpenApp), systemImage: "macwindow")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)

                Button {
                    Task {
                        await coordinator.actualizarPrecios(perfil: coordinator.activeProfile, forzarReResolucion: false)
                    }
                } label: {
                    if coordinator.isWorking {
                        ProgressView()
                            .controlSize(.small)
                            .frame(width: 22)
                    } else {
                        Image(systemName: "arrow.clockwise")
                    }
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .disabled(coordinator.isWorking)
                .help(l10n.t(.menuBarRefreshHelp))
            }

            if let updated = coordinator.ultimaActualizacionPrecios {
                HStack {
                    let timeStr = updated.formatted(Date.FormatStyle(date: .omitted, time: .shortened).locale(l10n.locale))
                    Text(l10n.t(.menuBarUpdatedFmt, timeStr))
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button(l10n.t(.commonQuit)) {
                        NSApp.terminate(nil)
                    }
                    .buttonStyle(.plain)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                }
            }
        }
        .padding(14)
        .frame(width: 300)
    }

    private func openMainWindow() {
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
        if let existing = NSApp.windows.first(where: { $0.canBecomeMain && $0.title.contains("Portfolio") || ($0.canBecomeMain && $0.isVisible) }) {
            existing.makeKeyAndOrderFront(nil)
        } else {
            openWindow(id: "main")
        }
    }
}
