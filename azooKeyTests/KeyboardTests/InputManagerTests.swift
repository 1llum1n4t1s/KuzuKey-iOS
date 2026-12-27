import AzooKeyUtils
import KanaKanjiConverterModuleWithDefaultDictionary
import UIKit
import XCTest

@MainActor
final class InputManagerTests: XCTestCase {
    private func withLiveConversion(_ body: () throws -> Void) rethrows {
        @KeyboardSetting(.liveConversion) var liveConversion
        @KeyboardSetting(.markedTextSetting) var markedTextSetting
        let previousLiveConversion = liveConversion
        let previousMarkedTextSetting = markedTextSetting
        liveConversion = true
        markedTextSetting = .disabled
        defer {
            liveConversion = previousLiveConversion
            markedTextSetting = previousMarkedTextSetting
        }
        try body()
    }

    private func makeComposition(prefix: String) -> (InputManager, TextDocumentProxy) {
        let manager = InputManager()
        let proxy = TextDocumentProxy()
        proxy.insertText(prefix)
        manager.setTextDocumentProxy(.mainProxy(proxy))
        // Set up a known live-conversion result without depending on model output.
        manager.input(text: "さくらのはな", requireSetResult: false, inputStyle: .direct)
        let candidate = Candidate(
            text: "桜の花",
            value: -18,
            composingCount: .inputCount(manager.composingText.input.count),
            lastMid: MIDData.一般.mid,
            data: [.init(word: "桜の花", ruby: "サクラノハナ", cid: CIDData.一般名詞.cid, mid: MIDData.一般.mid, value: -18)]
        )
        manager.liveConversionManager.setLastUsedCandidate(candidate)
        manager.displayedTextManager.updateComposingText(composingText: manager.composingText, newLiveConversionText: candidate.text)
        return (manager, proxy)
    }

    func testEnterAfterExternalChangeEndsCompositionWithoutEditingDocument() throws {
        guard #available(iOS 27.0, *) else {
            throw XCTSkip("The external-change workaround applies to iOS 27 and later")
        }
        withLiveConversion {
            for prefix in ["", "今日は"] {
                for position in [0, 1] {
                    for requireSetResult in [true, false] {
                        let (manager, proxy) = makeComposition(prefix: prefix)
                        proxy.adjustTextPosition(byCharacterOffset: position - "桜の花".utf16.count)
                        let before = proxy.documentContextBeforeInput
                        let after = proxy.documentContextAfterInput
                        let edits = proxy.textEditCount

                        _ = manager.enter(shouldModifyDisplayedText: false, requireSetResult: requireSetResult)

                        XCTAssertTrue(manager.composingText.isEmpty)
                        XCTAssertTrue(manager.displayedTextManager.composingText.isEmpty)
                        XCTAssertNil(manager.liveConversionManager.lastUsedCandidate)
                        XCTAssertEqual(proxy.documentContextBeforeInput, before)
                        XCTAssertEqual(proxy.documentContextAfterInput, after)
                        XCTAssertEqual(proxy.textEditCount, edits)
                    }
                }
            }
        }
    }

    func testInputAfterExternalChangeStartsNewComposition() throws {
        guard #available(iOS 27.0, *) else {
            throw XCTSkip("The external-change workaround applies to iOS 27 and later")
        }
        withLiveConversion {
            let (manager, proxy) = makeComposition(prefix: "今日は")
            proxy.adjustTextPosition(byCharacterOffset: -"桜の花".utf16.count)
            _ = manager.enter(shouldModifyDisplayedText: false, requireSetResult: false)

            // Inspect the next composition before conversion so this assertion is
            // independent of dictionary ranking, learning data, and zenzai.
            manager.input(text: "いぬ", requireSetResult: false, inputStyle: .direct)

            XCTAssertEqual(manager.composingText.convertTarget, "いぬ")
            XCTAssertNil(manager.liveConversionManager.lastUsedCandidate)
            XCTAssertEqual(proxy.documentContextBeforeInput, "今日は")
            XCTAssertEqual(proxy.documentContextAfterInput, "桜の花")
        }
    }

    func testLegacyEnterAfterExternalChangePreservesExistingBehavior() throws {
        if #available(iOS 27.0, *) {
            throw XCTSkip("Legacy behavior applies to iOS 26 and earlier")
        }
        withLiveConversion {
            let (manager, proxy) = makeComposition(prefix: "今日は")
            proxy.adjustTextPosition(byCharacterOffset: -"桜の花".utf16.count)
            let before = proxy.documentContextBeforeInput
            let after = proxy.documentContextAfterInput
            let edits = proxy.textEditCount

            _ = manager.enter(shouldModifyDisplayedText: false, requireSetResult: false)

            XCTAssertEqual(manager.composingText.convertTarget, "さくらのはな")
            XCTAssertEqual(manager.displayedTextManager.composingText.convertTarget, "さくらのはな")
            XCTAssertEqual(manager.liveConversionManager.lastUsedCandidate?.text, "桜の花")
            XCTAssertEqual(proxy.documentContextBeforeInput, before)
            XCTAssertEqual(proxy.documentContextAfterInput, after)
            XCTAssertEqual(proxy.textEditCount, edits)
        }
    }

    func testSelectingTextEndsTheCompositionOnBothSides() {
        withLiveConversion {
            let (manager, proxy) = makeComposition(prefix: "今日は")
            proxy.select(location: 0, length: 2)

            manager.userSelectedText(text: "今日", lengthLimit: 0)

            XCTAssertTrue(manager.composingText.isEmpty)
            XCTAssertTrue(manager.displayedTextManager.composingText.isEmpty)
            XCTAssertNil(manager.displayedTextManager.displayedLiveConversionText)
            XCTAssertEqual(proxy.selectedText, "今日")
        }
    }

    func testCursorMoveDuringLiveConversionEndsComposition() {
        withLiveConversion {
            let (manager, proxy) = makeComposition(prefix: "今日は")
            proxy.adjustTextPosition(byCharacterOffset: -"桜の花".utf16.count)
            let edits = proxy.textEditCount

            _ = manager.userMovedCursor(count: -"桜の花".count)

            XCTAssertTrue(manager.composingText.isEmpty)
            XCTAssertTrue(manager.displayedTextManager.composingText.isEmpty)
            XCTAssertEqual(proxy.textEditCount, edits)
        }
    }

    func testSmoothDeleteRemovesOnlyTheSelection() {
        let manager = InputManager()
        let proxy = TextDocumentProxy()
        proxy.insertText("前の文a b後")
        proxy.select(location: 3, length: 3)
        manager.setTextDocumentProxy(.mainProxy(proxy))

        XCTAssertEqual(manager.smoothDelete(), "a b")
        XCTAssertEqual(proxy.documentContextBeforeInput, "前の文")
        XCTAssertEqual(proxy.documentContextAfterInput, "後")
    }

    func testSmoothDeleteStopsWhenTheHostRefusesDeletion() {
        let manager = InputManager()
        let proxy = TextDocumentProxy()
        proxy.insertText("abc")
        proxy.refusesDeletion = true
        manager.setTextDocumentProxy(.mainProxy(proxy))

        XCTAssertEqual(manager.smoothDelete(), "")
        XCTAssertEqual(proxy.documentContextBeforeInput, "abc")
    }

    func testDeletingPastedTextRequiresItBeforeTheCursor() {
        let manager = InputManager()
        let proxy = TextDocumentProxy()
        proxy.insertText("今日は晴れ")
        manager.setTextDocumentProxy(.mainProxy(proxy))

        manager.deletePastedText("雨")
        XCTAssertEqual(proxy.documentContextBeforeInput, "今日は晴れ")

        manager.deletePastedText("晴れ")
        XCTAssertEqual(proxy.documentContextBeforeInput, "今日は")
    }

    func testReplacementDoesNotDeleteAnUnrelatedSelection() {
        let manager = InputManager()
        let proxy = TextDocumentProxy()
        proxy.insertText("👍a b")
        proxy.select(location: 2, length: 3)
        manager.setTextDocumentProxy(.mainProxy(proxy))
        manager.setKeyboardLanguage(.none)

        manager.replaceLastCharacters(table: ["👍": "👍🏻"], inputStyle: .direct)
        XCTAssertEqual(proxy.selectedText, "a b")

        proxy.select(location: 0, length: 2)
        manager.replaceLastCharacters(table: ["👍": "👍🏻"], inputStyle: .direct)
        XCTAssertEqual(proxy.documentContextBeforeInput, "👍🏻")
        XCTAssertEqual(proxy.documentContextAfterInput, "a b")
    }

    func testSelectionWithoutReconversionIsDeletedAsAWhole() {
        for count in [3, -1] {
            let manager = InputManager()
            let proxy = TextDocumentProxy()
            proxy.insertText("前の文字後")
            proxy.select(location: 3, length: 1)
            manager.setTextDocumentProxy(.mainProxy(proxy))

            manager.deletePastedText("前の文")
            XCTAssertEqual(proxy.selectedText, "字")

            manager.deleteBackward(convertTargetCount: count)
            XCTAssertEqual(proxy.documentContextBeforeInput, "前の文")
            XCTAssertEqual(proxy.documentContextAfterInput, "後")
        }
    }

    func testDirectInputInTheMiddleOfACompositionKeepsTheRest() {
        @KeyboardSetting(.liveConversion) var liveConversion
        @KeyboardSetting(.markedTextSetting) var markedTextSetting
        let previousLiveConversion = liveConversion
        let previousMarkedTextSetting = markedTextSetting
        liveConversion = false
        markedTextSetting = .disabled
        defer {
            liveConversion = previousLiveConversion
            markedTextSetting = previousMarkedTextSetting
        }
        for (offset, before, after) in [(-1, "か→", "き"), (0, "かき→", "")] {
            let manager = InputManager()
            let proxy = TextDocumentProxy()
            manager.setTextDocumentProxy(.mainProxy(proxy))
            manager.input(text: "かき", requireSetResult: false, inputStyle: .direct)
            // 変換を通さずに、入力とカーソルの移動を表示へ反映する
            manager.displayedTextManager.updateComposingText(composingText: manager.composingText, newLiveConversionText: nil)
            if offset != 0 {
                manager.moveCursor(count: offset, requireSetResult: false)
                manager.displayedTextManager.updateComposingText(composingText: manager.composingText, newLiveConversionText: nil)
            }
            // 絵文字や記号のパネルでは言語が無い
            manager.setKeyboardLanguage(.none)
            manager.input(text: "→", requireSetResult: false, inputStyle: .direct)

            XCTAssertTrue(manager.composingText.isEmpty)
            XCTAssertEqual(proxy.documentContextBeforeInput, before)
            XCTAssertEqual(proxy.documentContextAfterInput, after)
        }
    }

    func testDeleteBunsetsuFollowsTheDisplayedClauseAndTheDocument() {
        withLiveConversion {
            let (manager, _) = makeComposition(prefix: "")
            let deleted = manager.deleteBunsetsu(requireSetResult: false)
            XCTAssertTrue(deleted.wasComposing)
            XCTAssertEqual(deleted.text, "さくらのはな")
            XCTAssertTrue(manager.composingText.isEmpty)
        }
        let manager = InputManager()
        let proxy = TextDocumentProxy()
        proxy.insertText("今日は天気が")
        manager.setTextDocumentProxy(.mainProxy(proxy))
        XCTAssertEqual(manager.deleteBunsetsu().text, "天気が")
        XCTAssertEqual(proxy.documentContextBeforeInput, "今日は")
        proxy.refusesDeletion = true
        XCTAssertEqual(manager.deleteBunsetsu().text, "")
    }

    private final class TextDocumentProxy: NSObject, UITextDocumentProxy {
        private var text = ""
        private var cursor = 0
        private(set) var textEditCount = 0
        var documentIdentifier = UUID()
        var documentInputMode: UITextInputMode? { nil }
        /// カーソル位置から右へ選択しているUTF-16の長さ
        var selectionLength = 0
        /// ホストが削除を受け付けない場合を再現する
        var refusesDeletion = false
        var selectedText: String? {
            selectionLength == 0 ? nil : (text as NSString).substring(with: NSRange(location: cursor, length: selectionLength))
        }
        var hasText: Bool { !text.isEmpty }
        var documentContextBeforeInput: String? { (text as NSString).substring(to: cursor) }
        var documentContextAfterInput: String? { (text as NSString).substring(from: cursor + selectionLength) }

        func select(location: Int, length: Int) {
            cursor = location
            selectionLength = length
        }

        func insertText(_ insertedText: String) {
            text = documentContextBeforeInput! + insertedText + documentContextAfterInput!
            cursor += insertedText.utf16.count
            selectionLength = 0
            textEditCount += 1
        }

        func deleteBackward() {
            if refusesDeletion {
                return
            }
            let before = selectionLength == 0 ? String(documentContextBeforeInput!.dropLast()) : documentContextBeforeInput!
            text = before + documentContextAfterInput!
            cursor = before.utf16.count
            selectionLength = 0
            textEditCount += 1
        }

        func adjustTextPosition(byCharacterOffset offset: Int) {
            cursor = max(0, min(cursor + offset, text.utf16.count))
        }

        func setMarkedText(_ markedText: String, selectedRange: NSRange) {
            XCTFail("Marked text is disabled for these tests")
        }

        func unmarkText() {}
    }
}
