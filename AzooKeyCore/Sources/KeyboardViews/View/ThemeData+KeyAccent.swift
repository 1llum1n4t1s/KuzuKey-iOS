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
        .init(
            textColor: textColor.color,
            isAccent: fill == keyAccentColor || fill == pressedKeyAccentColor,
            isSpecial: fill == specialKeyFillColor.color && specialKeyFillColor != normalKeyFillColor,
            isPressed: isPressed
        )
    }

    var keyAccentLabelColor: Color? {
        guard let accentColor else {
            return keyAccentColor
        }
        let accent = accentColor.color.resolve(in: EnvironmentValues())
        let text = textColor.color.resolve(in: EnvironmentValues())
        let key = specialKeyFillColor.color.resolve(in: EnvironmentValues())
        func label(accentRatio: Float) -> Color.Resolved {
            func mixed(_ component: KeyPath<Color.Resolved, Float>) -> Float {
                accent[keyPath: component] * accentRatio + text[keyPath: component] * (1 - accentRatio)
            }
            return Color.Resolved(red: mixed(\.red), green: mixed(\.green), blue: mixed(\.blue))
        }
        let ratios: [Float] = [0.6, 0.5, 0.4, 0.3, 0.2]
        let readable: Float? = ratios.first { label(accentRatio: $0).contrast(with: key) >= 4.5 }
        return Color(label(accentRatio: readable ?? 0))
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

private extension Color.Resolved {
    var luminance: Float {
        0.2126 * linearRed + 0.7152 * linearGreen + 0.0722 * linearBlue
    }

    func contrast(with other: Self) -> Float {
        (max(luminance, other.luminance) + 0.05) / (min(luminance, other.luminance) + 0.05)
    }
}
