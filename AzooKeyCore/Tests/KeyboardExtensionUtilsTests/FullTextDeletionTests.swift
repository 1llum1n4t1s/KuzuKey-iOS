@testable import KeyboardExtensionUtils
import UIKit
import XCTest

@MainActor
final class FullTextDeletionTests: XCTestCase {
    private func makeManager(_ proxy: WindowedProxy) -> DisplayedTextManager {
        let manager = DisplayedTextManager(isLiveConversionEnabled: false, isMarkedTextEnabled: false)
        manager.setTextDocumentProxy(.mainProxy(proxy))
        return manager
    }

    private func run(_ deletion: FullTextDeletion, whileDeleting: @escaping () -> Void = {}) async -> (hasMoved: Bool?, deletedText: String) {
        var result: (hasMoved: Bool?, deletedText: String) = (nil, "")
        await deletion.run { result.hasMoved = $0 } didDelete: {
            result.deletedText = $0
            whileDeleting()
        }
        return result
    }

    /// 前後が一部しか見えず、続きが遅れて届いても、すべて消えて、消した文字列がそろうこと
    func testDeletesEverythingAroundTheCursorAndRecordsIt() async {
        let text = "一行目です。\n\n" + String(repeating: "あいうえお", count: 90) + "👍👨‍👩‍👧\n最後の行"
        for offset in [0, 8, text.count] {
            let proxy = WindowedProxy(text: text, cursor: offset)
            let deletion = FullTextDeletion(manager: makeManager(proxy))
            // 続きが見えたときの通知を、利用者の操作と間違えないこと
            proxy.didUpdateWindowLater = { [unowned proxy] in
                XCTAssertTrue(deletion.explainsChange(center: "", right: proxy.documentContextAfterInput ?? ""))
            }
            let result = await run(deletion)
            XCTAssertEqual(String(proxy.characters), "")
            XCTAssertEqual(result.deletedText, text)
            XCTAssertEqual(result.hasMoved, offset != text.count)
        }
    }

    func testEmptyFieldKeepsThePreviousUndo() async {
        let result = await run(FullTextDeletion(manager: makeManager(WindowedProxy(text: "", cursor: 0))))
        XCTAssertEqual(result.hasMoved, false)
        XCTAssertEqual(result.deletedText, "")
    }

    func testStopsWhenTheUserMovesOrTheFieldChangesOrTheTaskIsCancelled() async {
        let text = String(repeating: "あいう\n", count: 20)
        let moved = WindowedProxy(text: text, cursor: text.count)
        var result = await run(FullTextDeletion(manager: makeManager(moved))) {
            moved.moveImmediately(to: 5)
        }
        XCTAssertEqual(String(moved.characters) + result.deletedText, text)
        XCTAssertGreaterThan(moved.characters.count, 5)

        let changed = WindowedProxy(text: text, cursor: text.count)
        result = await run(FullTextDeletion(manager: makeManager(changed))) {
            changed.documentIdentifier = UUID()
        }
        XCTAssertEqual(String(changed.characters) + result.deletedText, text)
        XCTAssertFalse(changed.characters.isEmpty)

        let cancelled = WindowedProxy(text: text, cursor: 3)
        let deletion = FullTextDeletion(manager: makeManager(cancelled))
        let task = Task { await self.run(deletion) }
        task.cancel()
        _ = await task.value
        XCTAssertEqual(String(cancelled.characters), text)
        XCTAssertEqual(cancelled.cursor, 3)
    }

    func testExplainsOnlyChangesAtTheEnd() async {
        let deletion = FullTextDeletion(manager: makeManager(WindowedProxy(text: "あ", cursor: 1)))
        XCTAssertTrue(deletion.explainsChange(center: "", right: "い"))
        _ = await run(deletion)
        XCTAssertTrue(deletion.explainsChange(center: "", right: ""))
        XCTAssertFalse(deletion.explainsChange(center: "", right: "い"))
        XCTAssertFalse(deletion.explainsChange(center: "い", right: ""))
    }
}

/// 行ごとにしか前後の文字列を見せず、見えていた分が無くなると、少し遅れて続きを見せる入力欄
private final class WindowedProxy: NSObject, UITextDocumentProxy {
    private(set) var characters: [Character]
    private(set) var cursor: Int
    private var windowStart = 0
    private var windowEnd = 0
    var didUpdateWindowLater: () -> Void = {}
    var documentIdentifier = UUID()
    var documentInputMode: UITextInputMode? { nil }
    var selectedText: String? { nil }
    var hasText: Bool { !characters.isEmpty }
    var documentContextBeforeInput: String? { windowStart < cursor ? String(characters[windowStart ..< cursor]) : nil }
    var documentContextAfterInput: String? { cursor < windowEnd ? String(characters[cursor ..< windowEnd]) : nil }

    init(text: String, cursor: Int) {
        self.characters = Array(text)
        self.cursor = cursor
        super.init()
        self.updateWindow()
    }

    private func updateWindow() {
        // 改行の直後では、その改行までが見える
        windowStart = characters[..<max(0, cursor - 1)].lastIndex(of: "\n").map { $0 + 1 } ?? 0
        windowEnd = characters[cursor...].firstIndex(of: "\n") ?? characters.count
    }

    private func updateWindowLater() {
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(30))
            self.updateWindow()
            self.didUpdateWindowLater()
        }
    }

    func moveImmediately(to position: Int) {
        cursor = position
        updateWindow()
    }

    func insertText(_ text: String) {
        characters.insert(contentsOf: text, at: cursor)
        cursor += text.count
        updateWindow()
    }

    func deleteBackward() {
        guard cursor > 0 else {
            return
        }
        cursor -= 1
        characters.remove(at: cursor)
        windowEnd = max(cursor, windowEnd - 1)
        if cursor <= windowStart {
            windowStart = cursor
            updateWindowLater()
        }
    }

    func adjustTextPosition(byCharacterOffset offset: Int) {
        // UTF-16の長さで渡されるので、文字の数に直す
        var rest = offset
        while rest > 0, cursor < characters.count {
            rest -= characters[cursor].utf16.count
            cursor += 1
        }
        windowStart = min(windowStart, cursor)
        windowEnd = max(windowEnd, cursor)
        updateWindowLater()
    }

    func setMarkedText(_: String, selectedRange _: NSRange) {}
    func unmarkText() {}
}
