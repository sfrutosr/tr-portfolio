import AppKit
import SwiftUI
import TRPortfolioCore

/// Slider minimalista reutilizable sin tick marks: pista fina (`4.5 pt`), relleno activo en verde esmeralda (`#10B981`),
/// tirador circular suave y valor numérico editable a la derecha (`monospacedDigit()`).
struct ModernSlider: View {
    @Environment(\.colorScheme) private var colorScheme

    let title: String
    var subtitle: String? = nil
    @Binding var value: Double
    let range: ClosedRange<Double>
    let step: Double
    let formattedValue: String
    var editSuffix: String = ""
    var allowsDirectEdit: Bool = true
    var accentColor: Color = TRTheme.emerald

    @ViewState private var isHoveringTrack: Bool = false
    @ViewState private var isDragging: Bool = false
    @ViewState private var isEditingText: Bool = false
    @ViewState private var draftText: String = ""
    @FocusState private var isFieldFocused: Bool

    private var normalizedProgress: Double {
        let span = range.upperBound - range.lowerBound
        guard span > 0 else { return 0 }
        let clamped = min(max(value, range.lowerBound), range.upperBound)
        return (clamped - range.lowerBound) / span
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(title)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.primary.opacity(0.9))
                    .lineLimit(1)

                Spacer(minLength: 6)

                valueControl
            }

            GeometryReader { geo in
                let width = max(1, geo.size.width)
                let thumbSize: CGFloat = (isDragging || isHoveringTrack) ? 16 : 14
                let usableWidth = max(1, width - thumbSize)
                let thumbCenterX = (thumbSize / 2) + usableWidth * normalizedProgress

                ZStack(alignment: .leading) {
                    // Pista base fina (4.5 pt)
                    Capsule()
                        .fill(Color.primary.opacity(colorScheme == .dark ? 0.14 : 0.10))
                        .frame(height: 4.5)

                    // Relleno activo en verde esmeralda
                    Capsule()
                        .fill(
                            LinearGradient(
                                colors: [accentColor.opacity(0.82), accentColor],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .frame(width: max(4.5, thumbCenterX), height: 4.5)

                    // Tirador circular minimalista
                    Circle()
                        .fill(Color.white)
                        .frame(width: thumbSize, height: thumbSize)
                        .overlay(
                            Circle()
                                .strokeBorder(accentColor.opacity(isDragging ? 0.95 : 0.55), lineWidth: isDragging ? 2 : 1.5)
                        )
                        .shadow(
                            color: Color.black.opacity(colorScheme == .dark ? 0.38 : 0.18),
                            radius: isDragging ? 5 : 3,
                            x: 0,
                            y: 1.5
                        )
                        .position(x: thumbCenterX, y: geo.size.height / 2)
                        .animation(.easeOut(duration: 0.12), value: isDragging)
                        .animation(.easeOut(duration: 0.12), value: isHoveringTrack)
                }
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { gesture in
                            if !isDragging { isDragging = true }
                            let rawRatio = (gesture.location.x - thumbSize / 2) / usableWidth
                            let clampedRatio = min(max(0, rawRatio), 1)
                            let rawVal = range.lowerBound + clampedRatio * (range.upperBound - range.lowerBound)
                            let stepped = snapToStep(rawVal)
                            if abs(stepped - value) > 1e-9 {
                                value = stepped
                            }
                        }
                        .onEnded { _ in
                            isDragging = false
                        }
                )
                .onHover { hovering in
                    isHoveringTrack = hovering
                    if hovering { NSCursor.pointingHand.push() } else { NSCursor.pop() }
                }
            }
            .frame(height: 22)

            if let subtitle, !subtitle.isEmpty {
                Text(subtitle)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.tail)
            }
        }
    }

    @ViewBuilder
    private var valueControl: some View {
        if isEditingText && allowsDirectEdit {
            HStack(spacing: 3) {
                TextField("", text: $draftText)
                    .textFieldStyle(.plain)
                    .font(.subheadline.weight(.semibold))
                    .monospacedDigit()
                    .multilineTextAlignment(.trailing)
                    .frame(width: 78)
                    .focused($isFieldFocused)
                    .onSubmit {
                        commitDraft()
                    }
                    .onChange(of: isFieldFocused) { _, focused in
                        if !focused && isEditingText {
                            commitDraft()
                        }
                    }

                if !editSuffix.isEmpty {
                    Text(editSuffix)
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(Color.primary.opacity(0.08), in: RoundedRectangle(cornerRadius: 7, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .strokeBorder(accentColor.opacity(0.7), lineWidth: 1)
            )
        } else if allowsDirectEdit {
            Button {
                beginEditing()
            } label: {
                Text(formattedValue)
                    .font(.subheadline.weight(.semibold))
                    .monospacedDigit()
                    .foregroundStyle(.primary)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 7, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                            .strokeBorder(Color.primary.opacity(0.08), lineWidth: 0.75)
                    )
            }
            .buttonStyle(.plain)
            .onHover { hovering in
                if hovering { NSCursor.iBeam.push() } else { NSCursor.pop() }
            }
        } else {
            Text(formattedValue)
                .font(.subheadline.weight(.semibold))
                .monospacedDigit()
                .foregroundStyle(.primary)
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 7, style: .continuous))
        }
    }

    private func beginEditing() {
        if step >= 1 {
            draftText = String(format: "%.0f", value)
        } else {
            draftText = String(format: "%.1f", value)
        }
        isEditingText = true
        DispatchQueue.main.async {
            isFieldFocused = true
        }
    }

    private func commitDraft() {
        let trimmed = draftText.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty {
            let parsed = CSVImporter.parseNumber(trimmed)
            if parsed.isFinite {
                // Permitir superar el máximo del slider en capital inicial / aportación mensual si el usuario escribe una cifra mayor,
                // salvo en rangos estrictos como años (1...60) o tasa (-10...30).
                let isHardBounded = (range.upperBound <= 60)
                let upper = isHardBounded ? range.upperBound : max(range.upperBound, parsed)
                value = min(max(parsed, range.lowerBound), upper)
            }
        }
        isEditingText = false
    }

    private func snapToStep(_ raw: Double) -> Double {
        guard step > 0 else { return min(max(raw, range.lowerBound), range.upperBound) }
        let steps = ((raw - range.lowerBound) / step).rounded()
        let snapped = range.lowerBound + steps * step
        return min(max((snapped * 10_000).rounded() / 10_000, range.lowerBound), range.upperBound)
    }
}
