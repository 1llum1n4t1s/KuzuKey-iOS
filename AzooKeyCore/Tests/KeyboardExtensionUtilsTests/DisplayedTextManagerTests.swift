import Foundation
import KanaKanjiConverterModule
@testable import KeyboardExtensionUtils
import Testing

struct DisplayedTextManagerTests {
    private func makeObservedState(_ left: String, center: String = "", right: String = "") -> ObservedTextState {
        .init(left: left, center: center, right: right)
    }

    @MainActor
    @Test func recordsOnlyTheTextThatWasActuallyDeleted() {
        let manager = DisplayedTextManager(isLiveConversionEnabled: false, isMarkedTextEnabled: false)
        let mockProxy = MockTextDocumentProxy()
        mockProxy.insertText("今日は\n晴れ")
        manager.setTextDocumentProxy(.mainProxy(mockProxy))

        #expect(manager.deleteBackwardRecordingText(count: 3) == "\n晴れ")
        #expect(mockProxy.documentContextBeforeInput == "今日は")
        #expect(manager.deleteBackwardRecordingText(count: 10) == "今日は")
        #expect(manager.deleteBackwardRecordingText(count: 1) == "")
    }

    @MainActor
    @Test func operation() throws {
        let manager = DisplayedTextManager(isLiveConversionEnabled: false, isMarkedTextEnabled: false)
        var composingText = ComposingText()

        let mockProxy = MockTextDocumentProxy()
        manager.setTextDocumentProxy(.mainProxy(mockProxy))

        composingText.insertAtCursorPosition("a", inputStyle: .direct)
        manager.updateComposingText(composingText: composingText, newLiveConversionText: nil)
        #expect(manager.composingText == composingText)
        #expect(mockProxy.documentContextBeforeInput == "a")
        composingText.insertAtCursorPosition("b", inputStyle: .direct)
        manager.updateComposingText(composingText: composingText, newLiveConversionText: nil)
        #expect(manager.composingText == composingText)
        #expect(mockProxy.documentContextBeforeInput == "ab")
        _ = composingText.moveCursorFromCursorPosition(count: -1)
        manager.updateComposingText(composingText: composingText, newLiveConversionText: nil)
        #expect(manager.composingText == composingText)
        #expect(mockProxy.documentContextBeforeInput == "a")
        #expect(mockProxy.documentContextAfterInput == "b")
        composingText.deleteBackwardFromCursorPosition(count: 1)
        manager.updateComposingText(composingText: composingText, newLiveConversionText: nil)
        #expect(manager.composingText == composingText)
        #expect(mockProxy.documentContextBeforeInput == "")
        #expect(mockProxy.documentContextAfterInput == "b")

        _ = composingText.moveCursorFromCursorPosition(count: 1)
        manager.updateComposingText(composingText: composingText, newLiveConversionText: nil)
        #expect(manager.composingText == composingText)
        #expect(mockProxy.documentContextBeforeInput == "b")
        #expect(mockProxy.documentContextAfterInput == "")
    }

    @MainActor
    @Test func partialCompletionOfSelectionKeepsTheRemainder() throws {
        let manager = DisplayedTextManager(isLiveConversionEnabled: false, isMarkedTextEnabled: false)
        let mockProxy = MockTextDocumentProxy()
        mockProxy.insertText("今日は晴れ")
        mockProxy.utf16CursorRange = (0, 5)
        manager.setTextDocumentProxy(.mainProxy(mockProxy))

        var remaining = ComposingText()
        remaining.insertAtCursorPosition("はれ", inputStyle: .direct)
        manager.updateComposingText(composingText: remaining, completedPrefix: "今日は", isSelected: true)

        #expect(mockProxy.documentContextBeforeInput == "今日ははれ")
        #expect(manager.composingText == remaining)
    }

    @MainActor
    @Test func completeAndContinueInputWithoutMarkedText() throws {
        let manager = DisplayedTextManager(isLiveConversionEnabled: false, isMarkedTextEnabled: false)
        var composingText = ComposingText()

        let mockProxy = MockTextDocumentProxy()
        manager.setTextDocumentProxy(.mainProxy(mockProxy))

        composingText.insertAtCursorPosition("あいうえお", inputStyle: .direct)
        manager.updateComposingText(composingText: composingText, newLiveConversionText: nil)

        var nextComposingText = ComposingText()
        nextComposingText.insertAtCursorPosition("さ", inputStyle: .direct)

        manager.updateComposingText(completedPrefix: "あいうえお順", composingText: nextComposingText, newLiveConversionText: nil)

        #expect(manager.composingText == nextComposingText)
        #expect(mockProxy.documentContextBeforeInput == "あいうえお順さ")
        #expect(mockProxy.documentContextAfterInput == "")
    }

    @MainActor
    @Test func completeAndContinueInputConsumesCombinedExpectedEditWithoutMarkedText() throws {
        let manager = DisplayedTextManager(isLiveConversionEnabled: false, isMarkedTextEnabled: false)
        var composingText = ComposingText()

        let mockProxy = MockTextDocumentProxy()
        manager.setTextDocumentProxy(.mainProxy(mockProxy))

        composingText.insertAtCursorPosition("あいうえお", inputStyle: .direct)
        manager.updateComposingText(composingText: composingText, newLiveConversionText: nil)
        #expect(
            manager.consumeExpectedEdit(
                before: makeObservedState(""),
                after: makeObservedState("あいうえお")
            ) == .matched(hasMoreEdits: false)
        )

        var nextComposingText = ComposingText()
        nextComposingText.insertAtCursorPosition("さ", inputStyle: .direct)
        manager.updateComposingText(completedPrefix: "あいうえお順", composingText: nextComposingText, newLiveConversionText: nil)

        #expect(
            manager.consumeExpectedEdit(
                before: makeObservedState("あいうえお"),
                after: makeObservedState("あいうえお順さ")
            ) == .matched(hasMoreEdits: false)
        )
    }

    @MainActor
    @Test func completeAndContinueInputWithMarkedText() throws {
        let manager = DisplayedTextManager(isLiveConversionEnabled: false, isMarkedTextEnabled: true)
        var composingText = ComposingText()

        let mockProxy = MockTextDocumentProxy()
        manager.setTextDocumentProxy(.mainProxy(mockProxy))

        composingText.insertAtCursorPosition("あいうえお", inputStyle: .direct)
        manager.updateComposingText(composingText: composingText, newLiveConversionText: nil)

        var nextComposingText = ComposingText()
        nextComposingText.insertAtCursorPosition("さ", inputStyle: .direct)

        manager.updateComposingText(completedPrefix: "あいうえお順", composingText: nextComposingText, newLiveConversionText: nil)

        #expect(manager.composingText == nextComposingText)
        #expect(mockProxy.documentContextBeforeInput == "あいうえお順さ")
        #expect(mockProxy.documentContextAfterInput == "")
        #expect(mockProxy.utf16MarkedRange == NSRange(location: NSString(string: "あいうえお順").length, length: NSString(string: "さ").length))
    }

    @MainActor
    @Test func completeAndContinueInputConsumesCombinedExpectedEditWithMarkedText() throws {
        let manager = DisplayedTextManager(isLiveConversionEnabled: false, isMarkedTextEnabled: true)
        var composingText = ComposingText()

        let mockProxy = MockTextDocumentProxy()
        manager.setTextDocumentProxy(.mainProxy(mockProxy))

        composingText.insertAtCursorPosition("あいうえお", inputStyle: .direct)
        manager.updateComposingText(composingText: composingText, newLiveConversionText: nil)
        #expect(
            manager.consumeExpectedEdit(
                before: makeObservedState(""),
                after: makeObservedState("あいうえお")
            ) == .matched(hasMoreEdits: false)
        )

        var nextComposingText = ComposingText()
        nextComposingText.insertAtCursorPosition("さ", inputStyle: .direct)
        manager.updateComposingText(completedPrefix: "あいうえお順", composingText: nextComposingText, newLiveConversionText: nil)

        #expect(
            manager.consumeExpectedEdit(
                before: makeObservedState("あいうえお"),
                after: makeObservedState("あいうえお順さ")
            ) == .matched(hasMoreEdits: false)
        )
    }

    @MainActor
    @Test func completeAndContinueInputWithLiveConversionTextWithoutMarkedText() throws {
        let manager = DisplayedTextManager(isLiveConversionEnabled: true, isMarkedTextEnabled: false)
        var composingText = ComposingText()

        let mockProxy = MockTextDocumentProxy()
        manager.setTextDocumentProxy(.mainProxy(mockProxy))

        composingText.insertAtCursorPosition("あいうえお", inputStyle: .direct)
        manager.updateComposingText(composingText: composingText, newLiveConversionText: "あいうえお")
        _ = manager.consumeExpectedEdit(before: makeObservedState(""), after: makeObservedState("あいうえお"))

        var nextComposingText = ComposingText()
        nextComposingText.insertAtCursorPosition("さ", inputStyle: .direct)
        manager.updateComposingText(completedPrefix: "あいうえお順", composingText: nextComposingText, newLiveConversionText: "差")

        #expect(manager.composingText == nextComposingText)
        #expect(manager.displayedLiveConversionText == "差")
        #expect(mockProxy.documentContextBeforeInput == "あいうえお順差")
        #expect(mockProxy.documentContextAfterInput == "")
    }

    @MainActor
    @Test func completeAndContinueInputWithLiveConversionTextWithMarkedText() throws {
        let manager = DisplayedTextManager(isLiveConversionEnabled: true, isMarkedTextEnabled: true)
        var composingText = ComposingText()

        let mockProxy = MockTextDocumentProxy()
        manager.setTextDocumentProxy(.mainProxy(mockProxy))

        composingText.insertAtCursorPosition("あいうえお", inputStyle: .direct)
        manager.updateComposingText(composingText: composingText, newLiveConversionText: "あいうえお")
        _ = manager.consumeExpectedEdit(before: makeObservedState(""), after: makeObservedState("あいうえお"))

        var nextComposingText = ComposingText()
        nextComposingText.insertAtCursorPosition("さ", inputStyle: .direct)
        manager.updateComposingText(completedPrefix: "あいうえお順", composingText: nextComposingText, newLiveConversionText: "差")

        #expect(manager.composingText == nextComposingText)
        #expect(manager.displayedLiveConversionText == "差")
        #expect(mockProxy.documentContextBeforeInput == "あいうえお順差")
        #expect(mockProxy.documentContextAfterInput == "")
        #expect(mockProxy.utf16MarkedRange == NSRange(location: NSString(string: "あいうえお順").length, length: NSString(string: "差").length))
    }

    /// 閉じた後に届く入力欄の通知で、次に開いた入力欄を最初から編集先にしない
    @MainActor @Test func prefersKeyboardTextFieldOnlyWhileRegistered() {
        let manager = DisplayedTextManager(isLiveConversionEnabled: false, isMarkedTextEnabled: false)
        let mockProxy = MockTextDocumentProxy()
        let id = UUID()
        manager.setTextDocumentProxy(.preference(.ikTextField))
        manager.setTextDocumentProxy(.ikTextFieldProxy(id, mockProxy))
        #expect(!manager.isEditingInKeyboardTextField)
        manager.setTextDocumentProxy(.preference(.ikTextField))
        #expect(manager.isEditingInKeyboardTextField)
        manager.closeKeyboard()
        manager.setTextDocumentProxy(.ikTextFieldProxy(id, mockProxy))
        #expect(!manager.isEditingInKeyboardTextField)
    }
}
