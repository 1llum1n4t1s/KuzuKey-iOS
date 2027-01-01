@testable import KeyboardExtensionUtils
import Testing
import UIKit

@MainActor
struct FullTextDeletionTests {
    private func makeManager(_ proxy: WindowedProxy) -> DisplayedTextManager {
        let manager = DisplayedTextManager(isLiveConversionEnabled: false)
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

    @Test func deletesEverythingAroundTheCursorAndRecordsIt() async {
        let text = "一行目です。\n\n" + String(repeating: "あいうえお", count: 90) + "👍👨‍👩‍👧\n最後の行"
        for offset in [0, 8, text.count] {
            let proxy = WindowedProxy(text: text, cursor: offset)
            let deletion = FullTextDeletion(manager: makeManager(proxy))
            proxy.didUpdateWindowLater = { [unowned proxy] in
                #expect(deletion.explainsChange(center: "", right: proxy.documentContextAfterInput ?? ""))
            }
            let result = await run(deletion)
            #expect(String(proxy.characters) == "")
            #expect(result.deletedText == text)
            #expect(result.hasMoved == (offset != text.count))
        }
    }

    @Test func deletesBlankLinesThatLookTheSame() async {
        let text = "一行目" + String(repeating: "\n", count: 12) + "二行目" + String(repeating: "\n", count: 6)
        for offset in [0, 8, text.count] {
            let proxy = WindowedProxy(text: text, cursor: offset)
            proxy.updatesWindowImmediately = true
            let result = await run(FullTextDeletion(manager: makeManager(proxy)))
            #expect(String(proxy.characters) == "")
            #expect(result.deletedText == text)
        }
    }

    @Test func deletesTextAfterBlankLinesAtTheDistanceOfTheCheck() async {
        let text = String(repeating: "\n", count: 4) + String(repeating: "あ", count: 196) + "\n\n\n\nい"
        let proxy = WindowedProxy(text: text, cursor: 0)
        proxy.updatesWindowImmediately = true
        let result = await run(FullTextDeletion(manager: makeManager(proxy)))
        #expect(String(proxy.characters) == "")
        #expect(result.deletedText == text)
    }

    @Test(arguments: [false, true]) func deletesHundredsOfBlankLines(ignoresMovesPastEnd: Bool) async {
        let text = "あ" + String(repeating: "\n", count: 400) + "いうえ"
        let proxy = WindowedProxy(text: text, cursor: 0)
        proxy.updatesWindowImmediately = true
        proxy.ignoresMovesPastEnd = ignoresMovesPastEnd
        let result = await run(FullTextDeletion(manager: makeManager(proxy)))
        #expect(String(proxy.characters) == "")
        #expect(result.deletedText == text)
    }

    @Test func movingBetweenBlankLinesDropsThePreviousUndo() async {
        let text = "あ\n\n\nい\n\n\n"
        let proxy = WindowedProxy(text: text, cursor: 3)
        proxy.updatesWindowImmediately = true
        let result = await run(FullTextDeletion(manager: makeManager(proxy)))
        #expect(result.hasMoved == true)
        #expect(result.deletedText == text)
    }

    @Test func stopsWhenTheFieldRejectsDeletion() async {
        let proxy = WindowedProxy(text: "あ\n\n\n", cursor: 4)
        proxy.updatesWindowImmediately = true
        proxy.rejectsDeletion = true
        let result = await run(FullTextDeletion(manager: makeManager(proxy)))
        #expect(result.deletedText == "")
        #expect(String(proxy.characters) == "あ\n\n\n")
    }

    @Test func recordsWhatWasDeletedWhenTheFieldUpdatesLate() async {
        let proxy = WindowedProxy(text: "あいう\n", cursor: 4)
        proxy.deletionDelay = .milliseconds(40)
        let result = await run(FullTextDeletion(manager: makeManager(proxy)))
        try? await Task.sleep(for: .milliseconds(100))
        #expect(!result.deletedText.contains("\n\n"))
        #expect("あいう\n".hasSuffix(result.deletedText))
    }

    @Test(arguments: [1, 4]) func recordsBlankLinesDeletedBeforeCancellation(count: Int) async {
        let text = "あ" + String(repeating: "\n", count: 10)
        let proxy = WindowedProxy(text: text, cursor: text.count)
        proxy.updatesWindowImmediately = true
        let deletion = FullTextDeletion(manager: makeManager(proxy))
        var deletedText = ""
        var task: Task<Void, Never>?
        task = Task {
            await deletion.run { _ in } didDelete: {
                deletedText = $0
                if $0.count == count {
                    task?.cancel()
                }
            }
        }
        await task?.value
        #expect(deletedText == String(repeating: "\n", count: count))
        #expect(String(proxy.characters) + deletedText == text)
    }

    @Test func deletesNothingWhenCancelledWhileLookingForTheEnd() async {
        let proxy = WindowedProxy(text: "あ\n\n", cursor: 3)
        proxy.updatesWindowImmediately = true
        let deletion = FullTextDeletion(manager: makeManager(proxy))
        var didReachEnd = false
        let task = Task {
            await deletion.run { _ in didReachEnd = true } didDelete: { _ in }
        }
        proxy.didMove = { count in
            if count == 150 {
                task.cancel()
            }
        }
        await task.value
        #expect(!didReachEnd)
        #expect(String(proxy.characters) == "あ\n\n")
    }

    @Test func emptyFieldKeepsThePreviousUndo() async {
        let result = await run(FullTextDeletion(manager: makeManager(WindowedProxy(text: "", cursor: 0))))
        #expect(result.hasMoved == false)
        #expect(result.deletedText == "")
    }

    @Test func stopsWhenTheUserMovesOrTheFieldChangesOrTheTaskIsCancelled() async {
        let text = String(repeating: "あいう\n", count: 20)
        let moved = WindowedProxy(text: text, cursor: text.count)
        var result = await run(FullTextDeletion(manager: makeManager(moved))) {
            moved.moveImmediately(to: 5)
        }
        #expect(String(moved.characters) + result.deletedText == text)
        #expect(moved.characters.count > 5)

        let changed = WindowedProxy(text: text, cursor: text.count)
        result = await run(FullTextDeletion(manager: makeManager(changed))) {
            changed.documentIdentifier = UUID()
        }
        #expect(String(changed.characters) + result.deletedText == text)
        #expect(!changed.characters.isEmpty)

        let cancelled = WindowedProxy(text: text, cursor: 3)
        let deletion = FullTextDeletion(manager: makeManager(cancelled))
        let task = Task { await self.run(deletion) }
        task.cancel()
        _ = await task.value
        #expect(String(cancelled.characters) == text)
        #expect(cancelled.cursor == 3)
    }

    @Test func explainsOnlyChangesAtTheEnd() async {
        let deletion = FullTextDeletion(manager: makeManager(WindowedProxy(text: "あ", cursor: 1)))
        #expect(deletion.explainsChange(center: "", right: "い"))
        _ = await run(deletion)
        #expect(deletion.explainsChange(center: "", right: ""))
        #expect(!deletion.explainsChange(center: "", right: "い"))
        #expect(!deletion.explainsChange(center: "い", right: ""))
    }
}

private final class WindowedProxy: NSObject, UITextDocumentProxy {
    private(set) var characters: [Character]
    private(set) var cursor: Int
    private var windowStart = 0
    private var windowEnd = 0
    var didUpdateWindowLater: () -> Void = {}
    var documentIdentifier = UUID()
    var updatesWindowImmediately = false
    var rejectsDeletion = false
    var ignoresMovesPastEnd = false
    var deletionDelay: Duration?
    var didMove: (Int) -> Void = { _ in }
    private var moveCount = 0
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
        windowStart = characters[..<max(0, cursor - 1)].lastIndex(of: "\n").map { $0 + 1 } ?? 0
        windowEnd = characters[cursor...].firstIndex(of: "\n") ?? characters.count
    }

    private func updateWindowLater() {
        guard !updatesWindowImmediately else {
            updateWindow()
            return
        }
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
        guard let deletionDelay else {
            deleteNow()
            return
        }
        Task { @MainActor in
            try? await Task.sleep(for: deletionDelay)
            self.deleteNow()
        }
    }

    private func deleteNow() {
        guard cursor > 0, !rejectsDeletion else {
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
        moveCount += 1
        didMove(moveCount)
        if ignoresMovesPastEnd, String(characters[cursor...]).utf16.count < offset {
            return
        }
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
