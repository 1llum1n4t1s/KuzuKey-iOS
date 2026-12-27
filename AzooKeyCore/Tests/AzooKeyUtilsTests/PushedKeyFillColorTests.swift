import AzooKeyUtils
import KeyboardThemes
import SwiftUI
import XCTest

final class PushedKeyFillColorTests: XCTestCase {
    func test_resettingTheNormalKeyColorRestoresThePushedKeyColor() {
        let base = AzooKeyTheme.base
        var theme = base
        XCTAssertEqual(theme.suitablePushedKeyFillColor(base: base), base.pushedKeyFillColor)

        theme.normalKeyFillColor = .color(Color(.displayP3, red: 0.2, green: 0.4, blue: 0.6))
        theme.pushedKeyFillColor = theme.suitablePushedKeyFillColor(base: base)
        XCTAssertNotEqual(theme.pushedKeyFillColor, base.pushedKeyFillColor)
        XCTAssertNotEqual(theme.pushedKeyFillColor, theme.normalKeyFillColor)

        theme.normalKeyFillColor = base.normalKeyFillColor
        XCTAssertEqual(theme.suitablePushedKeyFillColor(base: base), base.pushedKeyFillColor)
    }
}
