import KeyboardThemes
import SwiftUI

/// パネルのボタンの地。
struct PanelButtonBackground<Extension: ApplicationSpecificKeyboardViewExtension>: View {
    let isSelected: Bool
    @Environment(Extension.Theme.self) private var theme

    var body: some View {
        let color = isSelected ? theme.pushedKeyFillColor : theme.normalKeyFillColor
        RoundedRectangle(cornerRadius: 8)
            .fill(color.color)
            .blendMode(color.blendMode)
            .overlay {
                if isSelected {
                    RoundedRectangle(cornerRadius: 8)
                        .strokeBorder(theme.keyAccentColor ?? theme.textColor.color, lineWidth: 2)
                }
            }
    }
}
