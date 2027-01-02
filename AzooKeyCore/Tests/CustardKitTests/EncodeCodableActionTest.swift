@testable import CustardKit
import Testing

/// Test class for encoding of `CodableActionData`
/// Make sure that decoding of `CodablaActionData` is successfuly working
struct EncodeCodableActionTest {
    @Test func encodeInput() {
        #expect(CodableActionData.input("😆").quickEncodeDecode() == .input("😆"))
        #expect(CodableActionData.input("\u{13000}").quickEncodeDecode() == .input("\u{13000}"))
        #expect(CodableActionData.input("\u{FFFFE}").quickEncodeDecode() == .input("\u{FFFFE}"))
    }

    @Test func encodeDirectInput() {
        #expect(CodableActionData.directInput("😆").quickEncodeDecode() == .directInput("😆"))
        #expect(CodableActionData.directInput("佐藤さん").quickEncodeDecode() == .directInput("佐藤さん"))
    }

    @Test func encodeReplaceLastCharacters() {
        #expect(CodableActionData.replaceLastCharacters([:]).quickEncodeDecode() == .replaceLastCharacters([:]))
        let target: CodableActionData = .replaceLastCharacters([
            "天": "地",
            "海": "山",
            "正": "負",
            "嬉": "悲",
        ])
        #expect(target.quickEncodeDecode() == target)
    }

    @Test func encodeDelete() {
        #expect(CodableActionData.delete(9).quickEncodeDecode() == .delete(9))
        #expect(CodableActionData.delete(-1).quickEncodeDecode() == .delete(-1))
    }

    @Test func encodeSmartDelete() {
        do {
            let target = CodableActionData.smartDelete(.init(targets: ["_"], direction: .backward))
            #expect(target.quickEncodeDecode() == target)
        }
        do {
            let target = CodableActionData.smartDelete()
            #expect(target.quickEncodeDecode() == target)
        }
    }

    @Test func encodeMoveCursor() {
        #expect(CodableActionData.moveCursor(9).quickEncodeDecode() == .moveCursor(9))
        #expect(CodableActionData.moveCursor(-1).quickEncodeDecode() == .moveCursor(-1))
    }

    @Test func encodeSmartMoveCursor() {
        do {
            let target = CodableActionData.smartMoveCursor(.init(targets: ["…"], direction: .backward))
            #expect(target.quickEncodeDecode() == target)
        }
        do {
            let target = CodableActionData.smartMoveCursor()
            #expect(target.quickEncodeDecode() == target)
        }
    }

    @Test func encodeMoveTab() {
        #expect(CodableActionData.moveTab(.custom("flick_greek")).quickEncodeDecode() == .moveTab(.custom("flick_greek")))
        #expect(CodableActionData.moveTab(.system(.flick_numbersymbols)).quickEncodeDecode() == .moveTab(.system(.flick_numbersymbols)))
    }

    @Test func encodeReplaceDefault() {
        expectQuickEncodeDecode(CodableActionData.replaceDefault(.default))
        expectQuickEncodeDecode(CodableActionData.replaceDefault(.init(type: .default, fallbacks: [.dakuten])))
        expectQuickEncodeDecode(CodableActionData.replaceDefault(.init(type: .handakuten, fallbacks: [.default])))
    }

    @Test func encodeCompleteCharacterForm() {
        let target = CodableActionData.completeCharacterForm([.katakana, .uppercase])
        #expect(target.quickEncodeDecode() == target)
        #expect(CodableActionData.completeCharacterForm([.switchedWidth]).quickEncodeDecode() == .completeCharacterForm([.switchedWidth]))
        #expect(CodableActionData.completeCharacterForm([.hiragana]).quickEncodeDecode() == .completeCharacterForm([.hiragana]))
    }

    @Test func encodeNoArgumentActions() {
        #expect(CodableActionData.smartDeleteDefault.quickEncodeDecode() == .smartDeleteDefault)
        #expect(CodableActionData.complete.quickEncodeDecode() == .complete)
        #expect(CodableActionData.enableResizingMode.quickEncodeDecode() == .enableResizingMode)
        #expect(CodableActionData.toggleCursorBar.quickEncodeDecode() == .toggleCursorBar)
        #expect(CodableActionData.toggleTabBar.quickEncodeDecode() == .toggleTabBar)
        #expect(CodableActionData.toggleCapsLockState.quickEncodeDecode() == .toggleCapsLockState)
        #expect(CodableActionData.dismissKeyboard.quickEncodeDecode() == .dismissKeyboard)
    }
}
