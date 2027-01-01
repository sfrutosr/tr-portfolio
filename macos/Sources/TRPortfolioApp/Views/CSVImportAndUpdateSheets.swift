import AppKit
import SwiftUI
import TRPortfolioCore

struct CSVImportPreviewSheet: View {
    @Environment(LocalizationManager.self) private var l10n
    @Environment(\.colorScheme) private var colorScheme

    let perfilNombre: String
    let preview: CSVImportPreview
    let onConfirm: () -> Void
    let onCancel: () -> Void

    @ViewState private var expandIssues: Bool = false

    private var newCount: Int { preview.nuevasTransacciones.count }
    private var dupCount: Int { preview.duplicadasOmitidas }
    private var issueCount: Int { preview.incidencias.count }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: "doc.text.magnifyingglass")
                    .font(.title2)
                    .foregroundStyle(Color.accentColor)
                    .frame(width: 34, height: 34)
                    .background(Color.accentColor.opacity(0.14), in: RoundedRectangle(cornerRadius: 8))

                VStack(alignment: .leading, spacing: 3) {
                    Text(l10n.t(.csvPreviewTitle))
                        .font(.title3.bold())
                    Text(l10n.t(.csvPreviewSubtitleFmt, perfilNombre, preview.fileNames.joined(separator: ", ")))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }
                Spacer()
            }

            HStack(spacing: 10) {
                summaryMetricCard(
                    count: newCount,
                    label: newCount == 1 ? l10n.t(.csvPreviewNewSingular) : l10n.t(.csvPreviewNewPlural),
                    color: newCount > 0 ? TRTheme.positive(colorScheme) : .secondary,
                    icon: "plus.circle.fill"
                )
                summaryMetricCard(
                    count: dupCount,
                    label: dupCount == 1 ? l10n.t(.csvPreviewDupSingular) : l10n.t(.csvPreviewDupPlural),
                    color: dupCount > 0 ? .blue : .secondary,
                    icon: "doc.on.doc"
                )
                summaryMetricCard(
                    count: issueCount,
                    label: issueCount == 1 ? l10n.t(.csvPreviewIssueSingular) : l10n.t(.csvPreviewIssuePlural),
                    color: issueCount > 0 ? .orange : .secondary,
                    icon: "exclamationmark.triangle.fill"
                )
            }

            if preview.filasNoInversionOmitidas > 0 {
                Text(l10n.t(.csvPreviewNonInvFmt, preview.filasNoInversionOmitidas))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            if !preview.simbolosSinMapeo.isEmpty {
                HStack(spacing: 6) {
                    Image(systemName: "sparkles")
                        .foregroundStyle(Color.accentColor)
                        .font(.caption)
                    Text(l10n.t(.csvPreviewUnresolvedFmt, preview.simbolosSinMapeo.count))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 7)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.accentColor.opacity(0.08), in: RoundedRectangle(cornerRadius: 8))
            }

            if !preview.incidencias.isEmpty {
                DisclosureGroup(
                    isExpanded: $expandIssues,
                    content: {
                        ScrollView {
                            VStack(alignment: .leading, spacing: 6) {
                                ForEach(preview.incidencias) { issue in
                                    VStack(alignment: .leading, spacing: 2) {
                                        HStack {
                                            Text(l10n.t(.csvPreviewLineFmt, issue.fileName, issue.lineNumber))
                                                .font(.caption2.weight(.semibold))
                                                .foregroundStyle(.orange)
                                            Spacer()
                                        }
                                        Text(issue.reason)
                                            .font(.caption)
                                        if !issue.rawSummary.isEmpty {
                                            Text(issue.rawSummary)
                                                .font(.caption2.monospaced())
                                                .foregroundStyle(.secondary)
                                                .lineLimit(1)
                                        }
                                    }
                                    .padding(8)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 6))
                                }
                            }
                            .padding(.top, 6)
                        }
                        .frame(maxHeight: 150)
                    },
                    label: {
                        Text(issueCount == 1
                             ? l10n.t(.csvPreviewShowIssuesSingular)
                             : l10n.t(.csvPreviewShowIssuesPlural, issueCount))
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.orange)
                    }
                )
                .padding(10)
                .trCard(cornerRadius: 10, thin: true)
            }

            if newCount == 0 {
                Text(l10n.t(.csvPreviewNothingNew))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Divider().opacity(TRTheme.subtleDividerOpacity)

            HStack {
                Button(l10n.t(.commonCancel)) {
                    onCancel()
                }
                .keyboardShortcut(.cancelAction)

                Spacer()

                let confirmLabel: String = {
                    if newCount == 0 { return l10n.t(.commonClose) }
                    if newCount == 1 { return l10n.t(.csvPreviewConfirmSingular) }
                    return l10n.t(.csvPreviewConfirmFmt, newCount)
                }()

                Button(confirmLabel) {
                    if newCount > 0 {
                        onConfirm()
                    } else {
                        onCancel()
                    }
                }
                .buttonStyle(.borderedProminent)
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(22)
        .frame(width: 520)
        .background(.ultraThinMaterial)
    }

    private func summaryMetricCard(count: Int, label: String, color: Color, icon: String) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 5) {
                Image(systemName: icon)
                    .font(.caption)
                    .foregroundStyle(color)
                Text("\(count)")
                    .font(.title2.bold())
                    .foregroundStyle(color)
                    .monospacedDigit()
            }
            Text(label)
                .font(.caption2)
                .foregroundStyle(.secondary)
                .lineLimit(2)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .trCard(cornerRadius: 10, thin: true)
    }
}

struct UpdateCheckSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(PortfolioCoordinator.self) private var coordinator
    @Environment(LocalizationManager.self) private var l10n
    @Environment(\.colorScheme) private var colorScheme

    let currentVersion: String
    let outcome: UpdateCheckOutcome?
    let isChecking: Bool
    let onRetry: () -> Void

    private var installState: UpdateInstallState {
        coordinator.updaterService.state
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            if isChecking {
                HStack(spacing: 12) {
                    ProgressView()
                    VStack(alignment: .leading, spacing: 2) {
                        Text(l10n.t(.updateCheckingTitle))
                            .font(.headline)
                        Text(l10n.t(.updateCheckingSubFmt, currentVersion))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(.vertical, 12)
            } else if let outcome {
                switch outcome {
                case .updateAvailable(let current, let release):
                    HStack(spacing: 10) {
                        Image(systemName: "arrow.down.circle.fill")
                            .font(.title)
                            .foregroundStyle(TRTheme.positive(colorScheme))
                        VStack(alignment: .leading, spacing: 2) {
                            Text(l10n.t(.updateAvailableTitleFmt, release.tagName))
                                .font(.title3.bold())
                            Text(l10n.t(.updateAvailableSubFmt, current))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }

                    if !release.body.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        ScrollView {
                            Text(formattedReleaseNotes(release.body))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .textSelection(.enabled)
                        }
                        .frame(maxHeight: 175)
                        .padding(12)
                        .background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 10))
                    }

                    installProgressSection

                    HStack(spacing: 10) {
                        Button(l10n.t(.commonLater)) {
                            coordinator.updaterService.reset()
                            dismiss()
                        }
                        .keyboardShortcut(.cancelAction)
                        .disabled(installState == .installing)

                        Spacer()

                        Button {
                            NSWorkspace.shared.open(release.htmlURL)
                        } label: {
                            Label(l10n.t(.updateViewNotesGitHub), systemImage: "safari")
                        }
                        .buttonStyle(.bordered)
                        .disabled(installState == .installing)

                        if release.zipAsset != nil {
                            Button {
                                coordinator.instalarActualizacion(release)
                            } label: {
                                Label(l10n.t(.updateNowButton), systemImage: "arrow.down.circle")
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(TRTheme.emerald)
                            .keyboardShortcut(.defaultAction)
                            .disabled(installState.isBusy)
                        }
                    }

                case .upToDate(let current, let latestTag):
                    HStack(spacing: 10) {
                        Image(systemName: "checkmark.seal.fill")
                            .font(.title)
                            .foregroundStyle(TRTheme.positive(colorScheme))
                        VStack(alignment: .leading, spacing: 2) {
                            Text(l10n.t(.updateUpToDateTitle))
                                .font(.title3.bold())
                            Text(l10n.t(.updateUpToDateSubFmt, current, latestTag))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }

                    HStack {
                        Spacer()
                        Button(l10n.t(.commonAccept)) { dismiss() }
                            .buttonStyle(.borderedProminent)
                            .keyboardShortcut(.defaultAction)
                    }

                case .failed(let message):
                    HStack(spacing: 10) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .font(.title)
                            .foregroundStyle(.orange)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(l10n.t(.updateFailedTitle))
                                .font(.headline)
                            Text(message)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }

                    HStack {
                        Button(l10n.t(.commonClose)) { dismiss() }
                            .keyboardShortcut(.cancelAction)
                        Spacer()
                        Button(l10n.t(.commonRetry)) { onRetry() }
                            .buttonStyle(.borderedProminent)
                    }
                }
            }
        }
        .padding(22)
        .frame(width: 520)
        .background(.ultraThinMaterial)
    }

    @ViewBuilder
    private var installProgressSection: some View {
        switch installState {
        case .idle:
            EmptyView()

        case .downloading(let progress, let received, let expected):
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text(l10n.t(.updaterDownloadingFmt, formattedByteProgress(received: received, expected: expected)))
                        .font(.caption.weight(.medium))
                    Spacer()
                    if expected > 0 {
                        Text("\(Int((progress * 100).rounded())) %")
                            .font(.caption.weight(.semibold))
                            .monospacedDigit()
                            .foregroundStyle(TRTheme.positive(colorScheme))
                    }
                }
                if expected > 0 {
                    ProgressView(value: progress)
                        .tint(TRTheme.emerald)
                } else {
                    ProgressView()
                        .controlSize(.small)
                }
            }
            .padding(10)
            .background(Color.primary.opacity(0.045), in: RoundedRectangle(cornerRadius: 9))

        case .extracting:
            HStack(spacing: 8) {
                ProgressView().controlSize(.small)
                Text(l10n.t(.updaterExtracting))
                    .font(.caption.weight(.medium))
            }
            .padding(10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.primary.opacity(0.045), in: RoundedRectangle(cornerRadius: 9))

        case .installing:
            HStack(spacing: 8) {
                ProgressView().controlSize(.small)
                Text(l10n.t(.updaterInstalling))
                    .font(.caption.weight(.medium))
                    .foregroundStyle(TRTheme.positive(colorScheme))
            }
            .padding(10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(TRTheme.emerald.opacity(0.10), in: RoundedRectangle(cornerRadius: 9))

        case .manualInstallRequired(let zipURL):
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 6) {
                    Image(systemName: "folder.badge.questionmark")
                        .foregroundStyle(.orange)
                    Text(l10n.t(.updaterManualRequiredTitle))
                        .font(.caption.weight(.semibold))
                }
                Text(l10n.t(.updaterManualRequiredSub))
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                Button {
                    NSWorkspace.shared.activateFileViewerSelecting([zipURL])
                } label: {
                    Label(l10n.t(.updaterRevealInFinder), systemImage: "folder")
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }
            .padding(10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.orange.opacity(0.10), in: RoundedRectangle(cornerRadius: 9))

        case .failed(let err):
            HStack(spacing: 6) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundStyle(.red)
                Text(err)
                    .font(.caption)
                    .foregroundStyle(.red)
            }
            .padding(10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.red.opacity(0.08), in: RoundedRectangle(cornerRadius: 9))
        }
    }

    private func formattedByteProgress(received: Int64, expected: Int64) -> String {
        let fmt = ByteCountFormatter()
        fmt.countStyle = .file
        let r = fmt.string(fromByteCount: received)
        if expected > 0 {
            return "\(r) / \(fmt.string(fromByteCount: expected))"
        }
        return r
    }

    private func formattedReleaseNotes(_ raw: String) -> AttributedString {
        let cleaned = raw
            .replacingOccurrences(of: "### ", with: "")
            .replacingOccurrences(of: "## ", with: "")
            .replacingOccurrences(of: "---", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        if let parsed = try? AttributedString(
            markdown: cleaned,
            options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace)
        ) {
            return parsed
        }
        return AttributedString(cleaned)
    }
}
