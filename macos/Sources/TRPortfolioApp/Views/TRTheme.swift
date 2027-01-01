import AppKit
import SwiftUI

/// Paleta semántica y superficies nativas de macOS con acabado cristalino (glass/vibrancy).
enum TRTheme {
    /// Verde esmeralda principal (#10B981) para controles modernos y proyecciones.
    static let emerald = Color(red: 0.063, green: 0.725, blue: 0.506)

    /// Azul-grisáceo sutil para distinguir el capital aportado en gráficos de proyección.
    static func contributedSlate(_ scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color(red: 0.45, green: 0.58, blue: 0.76)
            : Color(red: 0.34, green: 0.47, blue: 0.66)
    }

    static func positive(_ scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color(red: 0.063, green: 0.725, blue: 0.506) // #10B981
            : Color(red: 0.020, green: 0.588, blue: 0.412) // #059669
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
        Color.primary.opacity(0.045)
    }

    static var subtleDividerOpacity: Double {
        0.35
    }
}

// MARK: - Transparencias nativas reales de macOS (NSVisualEffectView + NSWindow)

/// Wrapper nativo de `NSVisualEffectView` con soporte `behindWindow` para translucidez real en macOS 14+.
struct VisualEffectView: NSViewRepresentable {
    let material: NSVisualEffectView.Material
    let blendingMode: NSVisualEffectView.BlendingMode
    var state: NSVisualEffectView.State = .followsWindowActiveState

    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = material
        view.blendingMode = blendingMode
        view.state = state
        view.autoresizingMask = [.width, .height]
        return view
    }

    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {
        nsView.material = material
        nsView.blendingMode = blendingMode
        nsView.state = state
    }
}

/// Modificador de ventana cristalina compatible con macOS 14+ y SwiftPM (`sdk 14.0`).
/// Evita `.containerBackground(..., for: .window)` porque en binarios vinculados a `sdk 14.0`
/// en macOS 26/27 inserta `WindowBackgroundModifier` por encima de `NSTitlebarContainerView`
/// ocultando los semáforos y la `NSToolbar` unificada.
struct TRGlassWindowModifier: ViewModifier {
    func body(content: Content) -> some View {
        content
    }
}

/// Fondo translúcido real (`NSVisualEffectView` `.behindWindow`) para el área de contenido,
/// manteniendo siempre `NSTitlebarContainerView` y la `NSToolbar` unificada en primer plano.
struct TRDetailGlassBackdrop: ViewModifier {
    func body(content: Content) -> some View {
        content
            .background(
                VisualEffectView(material: .underWindowBackground, blendingMode: .behindWindow)
                    .ignoresSafeArea()
            )
    }
}

extension View {
    func trGlassWindow() -> some View {
        modifier(TRGlassWindowModifier())
    }

    func trDetailGlassBackdrop() -> some View {
        modifier(TRDetailGlassBackdrop())
    }
}

// MARK: - Superficie de Tarjeta Cristalina (Glass Card)

/// Superficie de tarjeta con acabado cristalino translúcido optimizado para scroll a 60–120 FPS:
/// aprovecha la vibrancy real `behindWindow` del fondo de ventana sin apilar múltiples pases de
/// desenfoque gaussiano (`.ultraThinMaterial`/`.thinMaterial`) dentro de un `ScrollView`, y aplica
/// la sombra únicamente sobre el `RoundedRectangle` de fondo (nunca como máscara offscreen del contenido).
struct TRCardModifier: ViewModifier {
    @Environment(\.colorScheme) private var colorScheme
    let cornerRadius: CGFloat
    let useThinMaterial: Bool
    let shadowEnabled: Bool

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        let surfaceFill: LinearGradient = colorScheme == .dark
            ? LinearGradient(
                colors: [
                    Color(nsColor: .controlBackgroundColor).opacity(useThinMaterial ? 0.56 : 0.66),
                    Color(nsColor: .controlBackgroundColor).opacity(useThinMaterial ? 0.44 : 0.54)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            : LinearGradient(
                colors: [
                    Color.white.opacity(useThinMaterial ? 0.72 : 0.84),
                    Color.white.opacity(useThinMaterial ? 0.60 : 0.74)
                ],
                startPoint: .top,
                endPoint: .bottom
            )

        let borderGradient = colorScheme == .dark
            ? LinearGradient(
                colors: [Color.white.opacity(0.13), Color.white.opacity(0.035)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            : LinearGradient(
                colors: [Color.white.opacity(0.88), Color.black.opacity(0.08)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

        content
            .background {
                if shadowEnabled {
                    shape
                        .fill(surfaceFill)
                        .shadow(
                            color: Color.black.opacity(colorScheme == .dark ? 0.16 : 0.05),
                            radius: colorScheme == .dark ? 6 : 5,
                            x: 0,
                            y: 2
                        )
                } else {
                    shape.fill(surfaceFill)
                }
            }
            .overlay(
                shape.strokeBorder(borderGradient, lineWidth: 1)
            )
    }
}

extension View {
    func trCard(cornerRadius: CGFloat = 14, thin: Bool = false, shadow: Bool = true) -> some View {
        modifier(TRCardModifier(cornerRadius: cornerRadius, useThinMaterial: thin, shadowEnabled: shadow))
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
                    .strokeBorder(color.opacity(0.24), lineWidth: 0.5)
            )
    }
}
