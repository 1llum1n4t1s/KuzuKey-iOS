import KeyboardThemes
import SwiftUI

extension ThemeData where ApplicationExtension: ApplicationSpecificKeyboardViewExtensionLayoutDependentDefaultThemeProvidable {
    var keyAccentColor: Color? {
        if let accentColor {
            return accentColor.color
        }
        return self == ApplicationExtension.default || self == ApplicationExtension.native ? Design.colors.keyAccentColor : nil
    }

    var pressedKeyAccentColor: Color? {
        keyAccentColor?.opacity(0.7)
    }

    func keyGlassStyle(fill: Color, isPressed: Bool) -> KeyGlassStyle {
        .init(textColor: textColor.color, isAccent: fill == keyAccentColor || fill == pressedKeyAccentColor, isPressed: isPressed)
    }

    var keyAccentLabelColor: Color? {
        guard let accentColor else {
            return keyAccentColor
        }
        let accent = accentColor.color.resolve(in: EnvironmentValues())
        let text = textColor.color.resolve(in: EnvironmentValues())
        func mixed(_ component: KeyPath<Color.Resolved, Float>) -> Double {
            Double(accent[keyPath: component] * 0.6 + text[keyPath: component] * 0.4)
        }
        return Color(.sRGB, red: mixed(\.red), green: mixed(\.green), blue: mixed(\.blue))
    }

    var highlightFillColor: Color {
        pushedKeyFillColor.color.opacity(0.5)
    }

    var panelBorderColor: Color {
        normalKeyFillColor == backgroundColor ? borderColor.color : .clear
    }

    var keyAccentTextColor: Color {
        accentTextColor?.color ?? .white
    }
}
