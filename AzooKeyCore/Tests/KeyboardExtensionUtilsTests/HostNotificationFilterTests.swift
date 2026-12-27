import KeyboardExtensionUtils
import XCTest

final class HostNotificationFilterTests: XCTestCase {
    private let start = ContinuousClock.now
    private let state = ObservedTextState(left: "a\n", center: "", right: "")

    func testIgnoresOnlyUnchangedNotificationsRightAfterKeyboardOperation() {
        var filter = HostNotificationFilter(interval: .seconds(1))
        XCTAssertFalse(filter.shouldIgnore(before: self.state, after: self.state, isNewDocument: false, now: self.start))

        filter.expectNotification(cause: .insertingIntoHost, now: self.start)
        XCTAssertTrue(filter.shouldIgnore(before: self.state, after: self.state, isNewDocument: false, now: self.start + .milliseconds(999)))
        filter.expectNotification(cause: .insertingIntoHost, now: self.start)
        XCTAssertTrue(filter.shouldIgnore(before: nil, after: self.state, isNewDocument: false, now: self.start + .milliseconds(999)))
        XCTAssertFalse(filter.shouldIgnore(before: self.state, after: self.state, isNewDocument: false, now: self.start + .seconds(1)))
        XCTAssertFalse(filter.shouldIgnore(before: nil, after: self.state, isNewDocument: false, now: self.start + .seconds(1)))

        filter.expectNotification(cause: .insertingIntoHost, now: self.start)
        filter.reset()
        XCTAssertFalse(filter.shouldIgnore(before: self.state, after: self.state, isNewDocument: false, now: self.start))
    }

    /// 開いたことによる通知が落ち着いた後なら、本文の同じ位置のタップで本文へ戻れること
    func testDoesNotIgnoreTapAfterExpectedNotificationsSettled() {
        for cause in [HostNotificationFilter.Cause.focusingKeyboardTextField, .insertingIntoHost] {
            var filter = HostNotificationFilter()
            filter.expectNotification(cause: cause, now: self.start)
            // 開いた直後の通知は、続けて何度か届くことがある
            for milliseconds in [50, 200, 400] {
                XCTAssertTrue(filter.shouldIgnore(before: self.state, after: self.state, isNewDocument: false, now: self.start + .milliseconds(milliseconds)))
            }
            XCTAssertFalse(filter.shouldIgnore(before: self.state, after: self.state, isNewDocument: false, now: self.start + .milliseconds(950)))
        }
    }

    /// 行の中身が同じ別の行への移動は、利用者の操作として扱う
    func testDoesNotIgnoreMoveToAnotherEmptyLine() {
        var filter = HostNotificationFilter(interval: .seconds(1))
        filter.expectNotification(cause: .insertingIntoHost, now: self.start)
        XCTAssertFalse(filter.shouldIgnore(before: self.state, after: .init(left: "a\n\n", center: "", right: ""), isNewDocument: false, now: self.start))
    }

    /// 入力欄を開くと、ホストのproxyが空の入力欄を指す通知が届く
    func testIgnoresEmptiedNotificationOnlyWhenFocusingKeyboardTextField() {
        let empty = ObservedTextState(left: "", center: "", right: "")
        var filter = HostNotificationFilter(interval: .seconds(1))
        filter.expectNotification(cause: .focusingKeyboardTextField, now: self.start)
        XCTAssertTrue(filter.shouldIgnore(before: self.state, after: empty, isNewDocument: false, now: self.start))
        XCTAssertFalse(filter.shouldIgnore(before: self.state, after: empty, isNewDocument: false, now: self.start + .seconds(1)))

        // 検索語が入った欄へ戻ったとき
        XCTAssertTrue(filter.shouldIgnore(before: empty, after: self.state, isNewDocument: true, now: self.start))
        XCTAssertFalse(filter.shouldIgnore(before: empty, after: self.state, isNewDocument: false, now: self.start))

        filter.expectNotification(cause: .insertingIntoHost, now: self.start)
        XCTAssertFalse(filter.shouldIgnore(before: self.state, after: empty, isNewDocument: false, now: self.start))
    }
}
