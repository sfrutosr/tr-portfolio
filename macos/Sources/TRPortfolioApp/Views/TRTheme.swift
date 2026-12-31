import SwiftUI

/// Paleta semántica y superficies nativas de macOS con estética minimalista Trade Republic.
enum TRTheme {
    static func positive(_ scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color(red: 0.0, green: 0.706, blue: 0.392)   // #00B464
            : Color(red: 0.0, green: 0.600, blue: 0.333)   // #009955
    }

    static func negative(_ scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color(red: 1.0, green: 0.231, blue: 0.188)   // #FF3B30
            : Color(red: 0.882, green: 0.114, blue: 0.282) // #E11D48
    }

    static func investedLine(_ scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color.secondary.opacity(0.62)
            : Color.secondary.opacity(0.72)
    }

    static var referenceLine: Color {
        Color.secondary.opacity(0.36)
    }

    static var rowHover: Color {
        Color.primary.opacity(0.04)
    }

    static var subtleDividerOpacity: Double {
        0.4
    }
}

/// Superficie de tarjeta con material nativo translúcido de macOS, borde hairline sutil y profundidad suave.
struct TRCardModifier: ViewModifier {
    @Environment(\.colorScheme) private var colorScheme
    let cornerRadius: CGFloat
    let useThinMaterial: Bool

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        content
            .background {
                if useThinMaterial {
                    shape.fill(.thinMaterial)
                } else {
                    shape.fill(.regularMaterial)
                }
            }
            .overlay(
                shape.strokeBorder(
                    Color.primary.opacity(colorScheme == .dark ? 0.09 : 0.08),
                    lineWidth: 1
                )
            )
            .shadow(
                color: Color.black.opacity(colorScheme == .dark ? 0.18 : 0.045),
                radius: colorScheme == .dark ? 8 : 6,
                x: 0,
                y: 2
            )
    }
}

extension View {
    func trCard(cornerRadius: CGFloat = 14, thin: Bool = false) -> some View {
        modifier(TRCardModifier(cornerRadius: cornerRadius, useThinMaterial: thin))
    }
}

/// Badge discreto tipo cápsula con fondo translúcido al 15 % del color semántico.
struct TRBadgePill: View {
    let text: String
    let color: Color
    var font: Font = .caption2.weight(.semibold)
    var horizontalPadding: CGFloat = 6
    var verticalPadding: CGFloat = 2

    var body: some View {
        Text(text)
            .font(font)
            .monospacedDigit()
            .foregroundStyle(color)
            .padding(.horizontal, horizontalPadding)
            .padding(.vertical, verticalPadding)
            .background(color.opacity(0.15), in: Capsule())
            .overlay(
                Capsule()
                    .strokeBorder(color.opacity(0.22), lineWidth: 0.5)
            )
    }
}
