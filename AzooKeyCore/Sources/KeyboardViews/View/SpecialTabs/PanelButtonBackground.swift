import KeyboardThemes
import SwiftUI

struct PanelButtonBackground<Extension: ApplicationSpecificKeyboardViewExtension>: View {
    var isSelected = false
    var isPressed = false
    var cornerRadius = Design.panelCornerRadius
    @Environment(Extension.Theme.self) private var theme
    @Environment(\.usesLiquidGlass) private var usesLiquidGlass

    var body: some View {
        surface
            .overlay {
                if isSelected {
                    RoundedRectangle(cornerRadius: cornerRadius)
                        .strokeBorder(theme.keyAccentColor ?? theme.textColor.color, lineWidth: 2)
                } else {
                    RoundedRectangle(cornerRadius: cornerRadius)
                        .strokeBorder(theme.panelBorderColor, lineWidth: 1)
                }
            }
    }

    @ViewBuilder
    private var surface: some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius)
        if #available(iOS 26, macOS 26, *), usesLiquidGlass {
            GlassSurface(fill: theme.normalKeyFillColor.color, shape: shape, style: .init(textColor: theme.textColor.color, isSpecial: isSelected, isPressed: isPressed))
        } else {
            let color = isSelected || isPressed ? theme.pushedKeyFillColor : theme.normalKeyFillColor
            shape
                .fill(color.color)
                .blendMode(color.blendMode)
        }
    }
}
