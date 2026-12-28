@testable import KeyboardExtensionUtils
import Testing

struct TextChangeContextTests {
    private func state(_ left: String, right: String = "") -> ObservedTextState {
        .init(left: left, center: "", right: right)
    }

    @Test func repeatedWillChangePreservesOriginalContext() {
        var context = TextChangeContext()
        #expect(context.willChange(before: state("桜")) == true)
        #expect(context.willChange(before: state("", right: "桜")) == false)
        #expect(context.before == state("桜"))
    }

    @Test func legacyWillChangePreservesExpectedEditContext() {
        var context = TextChangeContext()
        context.willChange(before: state("\nさく"), replacingExpectedEditContext: false)
        context.didConsumeExpectedEdit(after: state("\n"), hasMoreEdits: true)

        #expect(context.willChange(before: state("\n🏊"), replacingExpectedEditContext: false) == false)
        #expect(context.before == state("\n"))
    }

    @Test func legacyWillChangeAcceptsNextChangeAfterCompletionOrReset() {
        var context = TextChangeContext()
        context.willChange(before: state("さく"), replacingExpectedEditContext: false)
        context.didConsumeExpectedEdit(after: state("桜"), hasMoreEdits: false)
        #expect(context.willChange(before: state("次の入力"), replacingExpectedEditContext: false) == true)
        #expect(context.before == state("次の入力"))

        context.reset()
        #expect(context.willChange(before: state("別の入力"), replacingExpectedEditContext: false) == true)
        #expect(context.before == state("別の入力"))
    }

    @Test func expectedEditRetainsContextForDidChangeWithoutWillChange() {
        var context = TextChangeContext()
        context.willChange(before: state("さく"))
        context.didConsumeExpectedEdit(after: state("さ"), hasMoreEdits: true)
        #expect(context.before == state("さ"))
        context.didConsumeExpectedEdit(after: state(""), hasMoreEdits: true)
        #expect(context.before == state(""))
        context.didConsumeExpectedEdit(after: state("桜"), hasMoreEdits: false)
        #expect(context.before == nil)
    }

    @Test func newWillChangeAfterExpectedEditUsesCurrentComposition() {
        for lineBreakCount in [1, 2, 5] {
            let prefix = String(repeating: "\n", count: lineBreakCount)
            var context = TextChangeContext()
            context.willChange(before: state(prefix + "さく"))
            // The host has notified only an intermediate internal deletion.
            context.didConsumeExpectedEdit(after: state(prefix), hasMoreEdits: true)

            // A new host change starts after further keyboard input.
            context.willChange(before: state(prefix + "🏊"))
            let afterMovingToBlankLine = state("\n")
            #expect(context.before == state(prefix + "🏊"))
            #expect(context.before != afterMovingToBlankLine)
        }
    }

    @Test func repeatedWillChangeAfterContinuationKeepsFirstFreshContext() {
        var context = TextChangeContext()
        context.didConsumeExpectedEdit(after: state("\n"), hasMoreEdits: true)
        #expect(context.willChange(before: state("\n🏊")) == true)
        #expect(context.willChange(before: state("\n")) == false)
        #expect(context.before == state("\n🏊"))
    }

    @Test func duplicateWillChangeDoesNotDiscardEditsForOriginalNotification() {
        var context = TextChangeContext()
        var tracker = ExpectedEditTracker()
        let initial = state("さく")
        let final = state("桜")
        #expect(context.willChange(before: initial) == true)
        tracker.record(before: initial, after: final)

        if context.willChange(before: final) {
            tracker.discardEditsReflected(in: final)
        }

        #expect(context.before == initial)
        #expect(tracker.consume(before: initial, after: final) == .matched(hasMoreEdits: false))
    }

    @Test func pendingRoundTripKeepsIntermediateCallbacksForOriginalNotification() {
        var context = TextChangeContext()
        var tracker = ExpectedEditTracker()
        let composition = state("\n🏊")
        let intermediate = state("\n")
        context.willChange(before: composition)
        tracker.record(before: composition, after: intermediate)
        tracker.record(before: intermediate, after: composition)

        if context.willChange(before: composition) {
            tracker.discardEditsReflected(in: composition)
        }

        #expect(tracker.consume(before: composition, after: intermediate) == .matched(hasMoreEdits: true))
        context.didConsumeExpectedEdit(after: intermediate, hasMoreEdits: true)
        #expect(context.before == intermediate)
        #expect(tracker.consume(before: intermediate, after: composition) == .matched(hasMoreEdits: false))
    }

    @Test func samePositionTapStillHasEqualBeforeAndAfterContext() {
        var context = TextChangeContext()
        context.didConsumeExpectedEdit(after: state("\n"), hasMoreEdits: true)
        context.willChange(before: state("\n桜"))
        #expect(context.before == state("\n桜"))
    }

    @Test func resetDiscardsUnfinishedChange() {
        var context = TextChangeContext()
        context.willChange(before: state("桜"))
        context.reset()
        #expect(context.before == nil)
        context.willChange(before: state("次の入力"))
        #expect(context.before == state("次の入力"))
    }
}
