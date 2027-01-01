import Foundation

public struct HostNotificationFilter: Sendable {
    public enum Cause: Sendable {
        case focusingKeyboardTextField
        case insertingIntoHost
    }

    private let interval: Duration
    private let settlingInterval: Duration
    private var expectation: (cause: Cause, until: ContinuousClock.Instant, settled: ContinuousClock.Instant)?

    public init(interval: Duration = .seconds(1), settlingInterval: Duration = .milliseconds(500)) {
        self.interval = interval
        self.settlingInterval = settlingInterval
    }

    public mutating func expectNotification(cause: Cause, now: ContinuousClock.Instant = .now) {
        self.expectation = (cause, now + self.interval, now + self.interval)
    }

    public mutating func reset() {
        self.expectation = nil
    }

    public mutating func shouldIgnore(before: ObservedTextState?, after: ObservedTextState, isNewDocument: Bool, now: ContinuousClock.Instant = .now) -> Bool {
        guard let expectation, now < min(expectation.until, expectation.settled) else {
            return false
        }
        let isExpected = switch expectation.cause {
        case .focusingKeyboardTextField:
            isNewDocument || before == nil || before == after || after == .init(left: "", center: "", right: "")
        case .insertingIntoHost:
            !isNewDocument && (before == nil || before == after)
        }
        if isExpected {
            self.expectation = (expectation.cause, expectation.until, now + self.settlingInterval)
        }
        return isExpected
    }
}
