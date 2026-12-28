import AzooKeyUtils
import KeyboardThemes
import SwiftUI
import Testing

struct PushedKeyFillColorTests {
    @Test func resettingTheNormalKeyColorRestoresThePushedKeyColor() {
        let base = AzooKeyTheme.base
        var theme = base
        #expect(theme.suitablePushedKeyFillColor(base: base) == base.pushedKeyFillColor)

        theme.normalKeyFillColor = .color(Color(.displayP3, red: 0.2, green: 0.4, blue: 0.6))
        theme.pushedKeyFillColor = theme.suitablePushedKeyFillColor(base: base)
        #expect(theme.pushedKeyFillColor != base.pushedKeyFillColor)
        #expect(theme.pushedKeyFillColor != theme.normalKeyFillColor)

        theme.normalKeyFillColor = base.normalKeyFillColor
        #expect(theme.suitablePushedKeyFillColor(base: base) == base.pushedKeyFillColor)
    }
}
