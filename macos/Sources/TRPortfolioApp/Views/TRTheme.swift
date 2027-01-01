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

/// Configura la `NSWindow` anfitriona para eliminar fondos opacos y activar translucidez real en toda la ventana.
struct WindowTransparencyConfigurator: NSViewRepresentable {
    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        DispatchQueue.main.async {
            configure(window: view.window)
        }
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        DispatchQueue.main.async {
            configure(window: nsView.window)
        }
    }

    private func configure(window: NSWindow?) {
        guard let window else { return }
        window.isOpaque = false
        window.backgroundColor = .clear
        window.titlebarAppearsTransparent = true
        if !window.styleMask.contains(.fullSizeContentView) {
            window.styleMask.insert(.fullSizeContentView)
        }
    }
}

/// Modificador que activa `.containerBackground(.ultraThinMaterial, for: .window)` en macOS 15+
/// junto con la configuración transparente de `NSWindow` compatible desde macOS 14.
struct TRGlassWindowModifier: ViewModifier {
    func body(content: Content) -> some View {
        if #available(macOS 15.0, *) {
            content
                .background(WindowTransparencyConfigurator().allowsHitTesting(false))
                .containerBackground(.ultraThinMaterial, for: .window)
        } else {
            content
                .background(WindowTransparencyConfigurator().allowsHitTesting(false))
        }
    }
}

extension View {
    func trGlassWindow() -> some View {
        modifier(TRGlassWindowModifier())
    }
}

// MARK: - Superficie de Tarjeta Cristalina (Glass Card)

/// Superficie de tarjeta con acabado cristalino translúcido, borde hairline en degradado y radio `14 pt`.
struct TRCardModifier: ViewModifier {
    @Environment(\.colorScheme) private var colorScheme
    let cornerRadius: CGFloat
    let useThinMaterial: Bool

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        let borderGradient = colorScheme == .dark
            ? LinearGradient(
                colors: [Color.white.opacity(0.13), Color.white.opacity(0.03)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            : LinearGradient(
                colors: [Color.white.opacity(0.82), Color.black.opacity(0.07)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

        content
            .background {
                ZStack {
                    if useThinMaterial {
                        shape.fill(.ultraThinMaterial)
                    } else {
                        shape.fill(.thinMaterial)
                    }
                    shape.fill(
                        colorScheme == .dark
                            ? Color.white.opacity(useThinMaterial ? 0.025 : 0.04)
                            : Color.white.opacity(useThinMaterial ? 0.34 : 0.46)
                    )
                }
            }
            .overlay(
                shape.strokeBorder(borderGradient, lineWidth: 1)
            )
            .shadow(
                color: Color.black.opacity(colorScheme == .dark ? 0.22 : 0.06),
                radius: colorScheme == .dark ? 10 : 8,
                x: 0,
                y: 3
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
                    .strokeBorder(color.opacity(0.24), lineWidth: 0.5)
            )
    }
}
