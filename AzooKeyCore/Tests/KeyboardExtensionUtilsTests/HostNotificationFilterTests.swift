import KeyboardExtensionUtils
import Testing

struct HostNotificationFilterTests {
    private let start = ContinuousClock.now
    private let state = ObservedTextState(left: "a\n", center: "", right: "")

    @Test func ignoresOnlyUnchangedNotificationsRightAfterKeyboardOperation() {
        var filter = HostNotificationFilter(interval: .seconds(1))
        #expect(filter.shouldIgnore(before: self.state, after: self.state, isNewDocument: false, now: self.start) == false)

        filter.expectNotification(cause: .insertingIntoHost, now: self.start)
        #expect(filter.shouldIgnore(before: self.state, after: self.state, isNewDocument: false, now: self.start + .milliseconds(999)) == true)
        filter.expectNotification(cause: .insertingIntoHost, now: self.start)
        #expect(filter.shouldIgnore(before: nil, after: self.state, isNewDocument: false, now: self.start + .milliseconds(999)) == true)
        #expect(filter.shouldIgnore(before: self.state, after: self.state, isNewDocument: false, now: self.start + .seconds(1)) == false)
        #expect(filter.shouldIgnore(before: nil, after: self.state, isNewDocument: false, now: self.start + .seconds(1)) == false)

        filter.expectNotification(cause: .insertingIntoHost, now: self.start)
        filter.reset()
        #expect(filter.shouldIgnore(before: self.state, after: self.state, isNewDocument: false, now: self.start) == false)
    }

    @Test func doesNotIgnoreTapAfterExpectedNotificationsSettled() {
        for cause in [HostNotificationFilter.Cause.focusingKeyboardTextField, .insertingIntoHost] {
            var filter = HostNotificationFilter()
            filter.expectNotification(cause: cause, now: self.start)
            for milliseconds in [50, 200, 400] {
                #expect(filter.shouldIgnore(before: self.state, after: self.state, isNewDocument: false, now: self.start + .milliseconds(milliseconds)) == true)
            }
            #expect(filter.shouldIgnore(before: self.state, after: self.state, isNewDocument: false, now: self.start + .milliseconds(950)) == false)
        }
    }

    @Test func doesNotIgnoreMoveToAnotherEmptyLine() {
        var filter = HostNotificationFilter(interval: .seconds(1))
        filter.expectNotification(cause: .insertingIntoHost, now: self.start)
        #expect(filter.shouldIgnore(before: self.state, after: .init(left: "a\n\n", center: "", right: ""), isNewDocument: false, now: self.start) == false)
    }

    @Test func ignoresEmptiedNotificationOnlyWhenFocusingKeyboardTextField() {
        let empty = ObservedTextState(left: "", center: "", right: "")
        var filter = HostNotificationFilter(interval: .seconds(1))
        filter.expectNotification(cause: .focusingKeyboardTextField, now: self.start)
        #expect(filter.shouldIgnore(before: self.state, after: empty, isNewDocument: false, now: self.start) == true)
        #expect(filter.shouldIgnore(before: self.state, after: empty, isNewDocument: false, now: self.start + .seconds(1)) == false)

        #expect(filter.shouldIgnore(before: empty, after: self.state, isNewDocument: true, now: self.start) == true)
        #expect(filter.shouldIgnore(before: empty, after: self.state, isNewDocument: false, now: self.start) == false)

        filter.expectNotification(cause: .insertingIntoHost, now: self.start)
        #expect(filter.shouldIgnore(before: self.state, after: empty, isNewDocument: false, now: self.start) == false)
    }
}
