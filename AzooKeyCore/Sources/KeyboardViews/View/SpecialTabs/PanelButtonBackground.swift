import KeyboardThemes
import SwiftUI

/// パネルのボタンとカードの地。選択中は枠線も付け、押している間は色だけを変える。
struct PanelButtonBackground<Extension: ApplicationSpecificKeyboardViewExtension>: View {
    var isSelected = false
    var isPressed = false
    var cornerRadius = Design.panelCornerRadius
    @Environment(Extension.Theme.self) private var theme

    var body: some View {
        let color = isSelected || isPressed ? theme.pushedKeyFillColor : theme.normalKeyFillColor
        RoundedRectangle(cornerRadius: cornerRadius)
            .fill(color.color)
            .blendMode(color.blendMode)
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
}
