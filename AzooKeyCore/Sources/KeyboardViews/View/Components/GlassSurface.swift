import KeyboardThemes
import SwiftUI

@available(iOS 26, macOS 26, *)
struct GlassSurface<SurfaceShape: InsettableShape>: View {
    let fill: Color
    var borderColor: Color = .clear
    var borderWidth: CGFloat = 0
    let shape: SurfaceShape
    let style: KeyGlassStyle
    @Environment(\.self) private var environment

    private var glassColorScheme: ColorScheme {
        let color = style.textColor.resolve(in: environment)
        return (color.red + color.green + color.blue) / 3 > 0.5 ? .dark : .light
    }

    private func tint(_ color: Color.Resolved) -> Color? {
        if style.isAccent {
            return Color(color)
        }
        let components = [color.red, color.green, color.blue]
        let chroma = Double((components.max() ?? 0) - (components.min() ?? 0))
        return chroma < 0.05 ? nil : Color(color).opacity(min(0.35, chroma))
    }

    private var shade: Double {
        (style.isSpecial ? 0.06 : 0) + (style.isPressed ? 0.15 : 0)
    }

    var body: some View {
        let resolved = fill.resolve(in: environment)
        ZStack {
            if resolved.opacity > 0.01 {
                Color.clear
                    .glassEffect(.regular.tint(tint(resolved)), in: shape)
                    .environment(\.colorScheme, glassColorScheme)
                    .overlay {
                        if !style.isAccent, shade > 0 {
                            shape.fill(style.textColor.opacity(shade))
                        }
                    }
                    .overlay {
                        shape.stroke(borderColor, lineWidth: borderWidth)
                    }
            }
        }
    }
}

struct GlassBarBackground<Extension: ApplicationSpecificKeyboardViewExtension>: View {
    @Environment(Extension.Theme.self) private var theme
    @Environment(\.usesLiquidGlass) private var usesLiquidGlass

    var body: some View {
        if #available(iOS 26, macOS 26, *), usesLiquidGlass {
            GlassSurface(fill: theme.normalKeyFillColor.color, shape: Capsule(), style: .init(textColor: theme.resultTextColor.color))
        }
    }
}
