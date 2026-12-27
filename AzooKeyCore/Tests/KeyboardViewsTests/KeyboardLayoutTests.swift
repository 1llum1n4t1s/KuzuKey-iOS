import KeyboardViews
import XCTest

final class KeyboardLayoutTests: XCTestCase {
    /// iOS標準のキーボードと同じく、高さは幅に比例させない
    func test_phoneHeightMatchesSystemKeyboard() {
        func height(_ width: CGFloat, _ orientation: KeyboardOrientation) -> CGFloat {
            Design.keyboardScreenHeight(
                context: KeyboardLayoutContext(containerWidth: width, orientation: orientation, idiom: .phone),
                upsideComponent: nil
            )
        }
        for width: CGFloat in [320, 375, 390, 402] {
            XCTAssertEqual(height(width, .vertical), 262, accuracy: 0.001)
        }
        for width: CGFloat in [414, 440] {
            XCTAssertEqual(height(width, .vertical), 272, accuracy: 0.001)
        }
        for width: CGFloat in [568, 750] {
            XCTAssertEqual(height(width, .horizontal), 188, accuracy: 0.001)
        }
    }

    func test_padVerticalHeightUsesPadRatio() {
        let context = KeyboardLayoutContext(
            containerWidth: 768,
            orientation: .vertical,
            idiom: .pad
        )

        XCTAssertEqual(
            Design.keyboardHeight(context: context),
            15 / 31 * 768 + 12,
            accuracy: 0.001
        )
    }

    func test_narrowPadUsesPhoneVerticalRatio() {
        let context = KeyboardLayoutContext(
            containerWidth: 320,
            orientation: .horizontal,
            idiom: .pad
        )

        XCTAssertEqual(
            Design.keyboardHeight(context: context),
            51 / 74 * 320 + 12,
            accuracy: 0.001
        )
    }

    func test_upsideComponentHeightUsesSameContext() {
        let context = KeyboardLayoutContext(
            containerWidth: 600,
            orientation: .horizontal,
            idiom: .pad
        )
        let baseHeight = Design.keyboardHeight(context: context)
        let expandedHeight = Design.keyboardHeight(
            context: context,
            upsideComponent: .supplementaryCandidates
        )

        XCTAssertEqual(
            Design.upsideComponentHeight(.supplementaryCandidates, context: context),
            expandedHeight - baseHeight,
            accuracy: 0.001
        )
    }
}
