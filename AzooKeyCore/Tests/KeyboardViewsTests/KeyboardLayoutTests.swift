import Foundation
import KeyboardViews
import Testing

struct KeyboardLayoutTests {
    /// iOS標準のキーボードと同じく、高さは幅に比例させない
    @Test func phoneHeightDoesNotScaleWithWidth() {
        func height(_ width: CGFloat, _ orientation: KeyboardOrientation) -> CGFloat {
            Design.keyboardScreenHeight(
                context: KeyboardLayoutContext(containerWidth: width, orientation: orientation, idiom: .phone),
                upsideComponent: nil
            )
        }
        // iOS 26以降は、iOSの段との境目でキーが切れて見えないように、余白を広げる
        let bottomPadding: CGFloat = if #available(iOS 26, *) { 4 } else { 2 }
        for width: CGFloat in [320, 375, 390, 402] {
            #expect(abs(height(width, .vertical) - (254 + bottomPadding)) <= 0.001)
        }
        for width: CGFloat in [414, 440] {
            #expect(abs(height(width, .vertical) - (264 + bottomPadding)) <= 0.001)
        }
        for width: CGFloat in [568, 750] {
            #expect(abs(height(width, .horizontal) - 188) <= 0.001)
        }
    }

    @Test func padVerticalHeightUsesPadRatio() {
        let context = KeyboardLayoutContext(
            containerWidth: 768,
            orientation: .vertical,
            idiom: .pad
        )

        #expect(
            abs(Design.keyboardHeight(context: context) - (15 / 31 * 768 + 12)) <= 0.001
        )
    }

    @Test func narrowPadUsesPhoneVerticalRatio() {
        let context = KeyboardLayoutContext(
            containerWidth: 320,
            orientation: .horizontal,
            idiom: .pad
        )

        #expect(
            abs(Design.keyboardHeight(context: context) - (51 / 74 * 320 + 12)) <= 0.001
        )
    }

    @Test func upsideComponentHeightUsesSameContext() {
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

        #expect(
            abs(Design.upsideComponentHeight(.supplementaryCandidates, context: context) - (expandedHeight - baseHeight)) <= 0.001
        )
    }
}
