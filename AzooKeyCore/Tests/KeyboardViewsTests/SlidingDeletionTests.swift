import Foundation
import KeyboardExtensionUtils
@testable import KeyboardViews
import Testing

struct SlidingDeletionTests {
    @Test func stepsFollowTheFingerAndReturnToZero() {
        let steps = { (offset: CGFloat) in SlidingDeletion.steps(offset: offset, threshold: 25, elapsed: 1) }
        #expect(steps(-40) == 0)
        #expect(steps(24) == 0)
        #expect(steps(25) == 1)
        #expect(steps(25 + SlidingDeletion.stepWidth) == 2)
        #expect(steps(25 + SlidingDeletion.stepWidth * 5.5) == 6)
        // 素早く払ったときは、勢いで何文節も消さない
        #expect(SlidingDeletion.steps(offset: 200, threshold: 25, elapsed: 0.1) == 1)
    }

    @Test func splitsTheTextAtTheSelectedPhrases() {
        var deletion = SlidingDeletion(units: SlidingDeletionUnit.units(in: "今日は天気がいい"))
        #expect(deletion.remainingText == "今日は天気がいい")
        #expect(deletion.deletedText == "")
        #expect(!deletion.hasAdvanced)
        deletion.steps = 2
        #expect(deletion.remainingText == "今日は")
        #expect(deletion.deletedText == "天気がいい")
        deletion.steps = 9
        #expect(deletion.remainingText == "")
        #expect(deletion.deletedText == "今日は天気がいい")
        deletion.steps = 0
        #expect(deletion.selectedUnits.isEmpty)
        #expect(deletion.hasAdvanced)
    }
}
