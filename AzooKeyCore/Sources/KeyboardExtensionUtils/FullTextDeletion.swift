import Foundation

/// 入力欄の文字をすべて削除する処理。
/// カーソルから離れた文字列は見えないので、カーソルを終わりまで動かしてから、前の文字列が届くのを待ちながら消す。
@MainActor public final class FullTextDeletion {
    private let manager: DisplayedTextManager
    private let documentIdentifier: UUID?
    /// 削除を始めたときの、カーソルより後ろの文字列。終わりまで動かした後なので、通常は空になる。
    private var textAfterEnd: String?
    private var deletedText = ""

    public init(manager: DisplayedTextManager) {
        self.manager = manager
        self.documentIdentifier = manager.documentIdentifier
    }

    /// 削除の途中で届いた変更の通知が、カーソルの移動や、手前の文字列が新しく見えたことによるものかどうか
    public func explainsChange(center: String, right: String) -> Bool {
        center.isEmpty && (self.textAfterEnd == nil || self.textAfterEnd == right)
    }

    /// - Parameters:
    ///   - didReachEnd: カーソルを終わりまで動かしたときに呼ぶ。引数は、カーソルの位置が変わったかどうか。
    ///   - didDelete: 文字を消すたびに、それまでに消した文字列の全体を渡して呼ぶ。
    public func run(didReachEnd: (_ hasMoved: Bool) -> Void, didDelete: (_ deletedText: String) -> Void) async {
        guard !Task.isCancelled else {
            return
        }
        let initialContext = self.manager.surroundingContext()
        var context: [String?] = []
        while true {
            let current = self.manager.surroundingContext()
            if current == context {
                break
            }
            context = current
            self.manager.moveCursor(count: max(1, self.manager.documentContextAfterInput?.count ?? 0))
            await self.waitForChange(from: current, attempts: 10)
            guard self.canContinue else {
                return
            }
        }
        self.textAfterEnd = self.manager.documentContextAfterInput ?? ""
        didReachEnd(context != initialContext)

        while true {
            // 本文の変更の通知は1文字ずつ記録と照らし合わせるので、記録に収まる数で区切る
            let count = min(200, self.manager.documentContextBeforeInput()?.count ?? 0)
            let text = self.manager.deleteBackwardRecordingText(count: count)
            guard !text.isEmpty else {
                return
            }
            self.deletedText = text + self.deletedText
            didDelete(self.deletedText)
            let current = self.manager.surroundingContext()
            if (current[0] ?? "").isEmpty {
                await self.waitForChange(from: current, attempts: 50)
            } else {
                await Task.yield()
            }
            // 利用者が別の場所へ移ったら、そこの文字は消さない
            guard self.canContinue, (self.manager.documentContextAfterInput ?? "") == self.textAfterEnd else {
                return
            }
        }
    }

    private var canContinue: Bool {
        !Task.isCancelled && (self.manager.selectedText ?? "").isEmpty && self.manager.documentIdentifier == self.documentIdentifier
    }

    /// カーソルの前後の文字列が変わるまで、10ミリ秒ごとに確かめながら待つ
    private func waitForChange(from context: [String?], attempts: Int) async {
        for _ in 0 ..< attempts where self.manager.surroundingContext() == context && !Task.isCancelled {
            try? await Task.sleep(for: .milliseconds(10))
        }
    }
}
