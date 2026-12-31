import KeyboardThemes
import SwiftUI

extension ThemeData where ApplicationExtension: ApplicationSpecificKeyboardViewExtensionLayoutDependentDefaultThemeProvidable {
    /// 確定キーや、選択中のキーを目立たせる色。
    /// 利用者が配色を決めた着せ替えでは、文字が読めなくなるのを避けるため`nil`を返す。
    var keyAccentColor: Color? {
        if let accentColor {
            return accentColor.color
        }
        return self == ApplicationExtension.default || self == ApplicationExtension.native ? Design.colors.keyAccentColor : nil
    }

    /// 確定キーを押している間の色。
    var pressedKeyAccentColor: Color? {
        keyAccentColor?.opacity(0.7)
    }

    /// ガラスのキーに載せる色。文字の色に合わせて、ガラスの明るさも決める。
    func keyGlassStyle(fill: Color, isPressed: Bool) -> KeyGlassStyle {
        .init(textColor: textColor.color, isAccent: fill == keyAccentColor || fill == pressedKeyAccentColor, isPressed: isPressed)
    }

    /// 選択中のタブと言語の文字の色。
    /// 付属の配色のアクセントは、機能キーの上に文字として置くと読みにくいため、キーの文字の色を混ぜて差を付ける。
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

    /// 地の無いボタンや候補を、押している間や選んでいる間だけ示す薄い地の色。
    var highlightFillColor: Color {
        pushedKeyFillColor.color.opacity(0.5)
    }

    /// 地のあるボタンの枠線の色。背景と同じ色のキーは地だけでは見えないので、キーの枠線の色で示す。
    var panelBorderColor: Color {
        normalKeyFillColor == backgroundColor ? borderColor.color : .clear
    }

    /// `keyAccentColor`の上に置く文字の色。
    var keyAccentTextColor: Color {
        accentTextColor?.color ?? .white
    }
}
