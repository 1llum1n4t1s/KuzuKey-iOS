import KeyboardExtensionUtils
import Testing

/// iOS 27.3で、通知が届いた順番のとおりに確かめる
struct SystemTopMarginTrackerTests {
    private func returned() -> SystemTopMarginTracker<Int> {
        var tracker = SystemTopMarginTracker<Int>()
        tracker.appear(host: 1)
        tracker.resignActive(host: 1)
        tracker.appear(host: 2)
        tracker.becomeActive(host: 2)
        return tracker
    }

    @Test func marginAppearsAfterReturningToTheApp() {
        var tracker = SystemTopMarginTracker<Int>()
        tracker.appear(host: 1)
        #expect(!tracker.hasMargin)
        tracker.resignActive(host: 1)
        tracker.appear(host: 2)
        #expect(!tracker.hasMargin)
        tracker.becomeActive(host: 2)
        #expect(tracker.hasMargin)
    }

    @Test func marginStaysWhileTheAppIsInFront() {
        var tracker = returned()
        tracker.appear(host: 3)
        #expect(tracker.hasMargin)
    }

    @Test func marginIsGoneInAnotherApp() {
        var tracker = returned()
        tracker.resignActive(host: 2)
        tracker.appear(host: 3)
        #expect(!tracker.hasMargin)
    }

    /// Spotlightから戻ると、前の入力先の通知が遅れて混ざる
    @Test func lateNotificationsOfThePreviousHostAreIgnored() {
        var tracker = SystemTopMarginTracker<Int>()
        tracker.appear(host: 1)
        tracker.resignActive(host: 1)
        tracker.appear(host: 2)
        tracker.becomeActive(host: 1)
        #expect(!tracker.hasMargin)
        tracker.becomeActive(host: 2)
        tracker.resignActive(host: 1)
        tracker.appear(host: 3)
        #expect(tracker.hasMargin)
    }

    @Test func returningWithoutReappearingKeepsTheState() {
        var tracker = SystemTopMarginTracker<Int>()
        tracker.appear(host: 1)
        tracker.resignActive(host: 1)
        tracker.becomeActive(host: 1)
        #expect(!tracker.hasMargin)
        var shifted = returned()
        shifted.resignActive(host: 2)
        shifted.becomeActive(host: 2)
        shifted.appear(host: 3)
        #expect(shifted.hasMargin)
    }
}
