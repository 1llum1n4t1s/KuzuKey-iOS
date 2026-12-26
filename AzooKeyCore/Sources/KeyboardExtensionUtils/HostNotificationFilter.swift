import Foundation

/// 検索欄を開いた直後と、検索結果を本文へ入力した直後には、利用者が本文を操作していなくてもホストの変更通知が届く。
/// その通知で検索欄から本文へ戻らないように、直後の短い間だけ見分ける。
public struct HostNotificationFilter: Sendable {
    public enum Cause: Sendable {
        /// キーボード内の入力欄を開いた、またはそこへ戻った。
        /// ホストのproxyが一時的に入力欄を指すので、別の入力欄へ移った、または本文が空になったように見える通知も届く
        case focusingKeyboardTextField
        /// 本文へ直接入力した
        case insertingIntoHost
    }

    private let interval: Duration
    private var expectation: (cause: Cause, until: ContinuousClock.Instant)?

    public init(interval: Duration = .seconds(1)) {
        self.interval = interval
    }

    /// キーボードの操作が原因の通知が、このあと届く
    public mutating func expectNotification(cause: Cause, now: ContinuousClock.Instant = .now) {
        self.expectation = (cause, now + self.interval)
    }

    public mutating func reset() {
        self.expectation = nil
    }

    /// - Parameters:
    ///   - before: 変更前の状態。変更前の通知がなかったときは`nil`
    ///   - isNewDocument: 直前までの本文とは別の入力欄を指す通知かどうか
    public func shouldIgnore(before: ObservedTextState?, after: ObservedTextState, isNewDocument: Bool, now: ContinuousClock.Instant = .now) -> Bool {
        guard let expectation, now < expectation.until else {
            return false
        }
        switch expectation.cause {
        case .focusingKeyboardTextField:
            return isNewDocument || before == nil || before == after || after == .init(left: "", center: "", right: "")
        case .insertingIntoHost:
            return !isNewDocument && (before == nil || before == after)
        }
    }
}
