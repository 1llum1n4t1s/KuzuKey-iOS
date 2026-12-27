import KeyboardThemes
import SwiftUI
import SwiftUIUtils

public extension AzooKeyTheme {
    /// 通常キーの色に合わせて選ぶ、押したキーの色。`base`の色のままか`base`の色に戻したときは、`base`に決めてある色を使う。
    func suitablePushedKeyFillColor(base: Self) -> ColorData {
        if normalKeyFillColor == base.normalKeyFillColor {
            return base.pushedKeyFillColor
        }
        let pushedKeyColor = ColorTools.hsv(normalKeyFillColor.color) { h, s, v, opacity in
            let base = (floor(v - 0.5) + 0.5) * 2
            return Color(hue: h, saturation: s, brightness: v - base * 0.1, opacity: max(0.05, sqrt(opacity)))
        }
        return pushedKeyColor.map { .color($0) } ?? pushedKeyFillColor
    }
}
