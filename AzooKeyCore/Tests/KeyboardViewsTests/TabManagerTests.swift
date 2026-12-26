@testable import KeyboardViews
import XCTest

@MainActor
final class TabManagerTests: XCTestCase {
    private struct TabConfig: TabManagerConfiguration {
        var japaneseLayout: LanguageLayout { .flick }
        var englishLayout: LanguageLayout { .qwerty }
    }

    private struct ClipboardConfig: ClipboardHistoryManagerConfiguration {
        var enabled: Bool { false }
        var saveDirectory: URL? { nil }
        var maxCount: Int { 0 }
    }

    private func makeStates() -> VariableStates {
        VariableStates(
            interfaceWidth: 390,
            orientation: .vertical,
            clipboardHistoryManagerConfig: ClipboardConfig(),
            tabManagerConfig: TabConfig(),
            userDefaults: UserDefaults(suiteName: "TabManagerTests.\(UUID().uuidString)")!,
            layoutIdiom: .phone
        )
    }

    func test_backFromConsecutiveSpecialTabsReturnsToTheTextTab() {
        let states = makeStates()
        states.setTab(.system(.user_english))
        states.setTab(.system(.symbol_list_tab))
        states.setTab(.system(.emoji_tab))
        states.setTab(.system(.emoji_tab))
        states.setTab(.system(.last_tab))
        XCTAssertEqual(states.tabManager.existentialTab(), .qwerty_abc)
        XCTAssertEqual(states.keyboardLanguage, .en_US)
    }

    func test_backAfterReopeningOnSpecialTabReturnsToTheTextTab() {
        let states = makeStates()
        states.setTab(.system(.user_english))
        states.setTab(.system(.emoji_tab))
        states.closeKeyboard()
        states.initialize()
        XCTAssertEqual(states.tabManager.existentialTab(), .special(.emoji))
        states.setTab(.system(.last_tab))
        XCTAssertEqual(states.tabManager.existentialTab(), .qwerty_abc)
    }

    func test_backReturnsToTheTemporaryTabOnlyWhileTheKeyboardStaysOpen() {
        let states = makeStates()
        states.setKeyboardType(.URL)
        states.setTab(.system(.symbol_list_tab))
        states.setTab(.system(.last_tab))
        XCTAssertEqual(states.tabManager.existentialTab(), .qwerty_abc)

        states.closeKeyboard()
        states.initialize()
        XCTAssertEqual(states.tabManager.existentialTab(), .flick_hira)

        states.setKeyboardType(.URL)
        states.setTab(.system(.symbol_list_tab))
        states.closeKeyboard()
        states.initialize()
        states.setTab(.system(.last_tab))
        XCTAssertEqual(states.tabManager.existentialTab(), .flick_hira)
    }

    func test_temporaryTabOverASpecialTabKeepsTheTextTabToReturnTo() {
        let states = makeStates()
        states.setTab(.system(.user_english))
        states.setTab(.system(.emoji_tab))
        states.closeKeyboard()
        states.initialize()
        states.setKeyboardType(.numberPad)
        states.setTab(.system(.symbol_list_tab))
        states.closeKeyboard()
        states.initialize()
        states.setTab(.system(.last_tab))
        XCTAssertEqual(states.tabManager.existentialTab(), .qwerty_abc)
    }

    func test_backFromSpecialTabRestoresTheLanguageOfALanguagelessTab() {
        let states = makeStates()
        states.setTab(.system(.user_english))
        states.setTab(.system(.qwerty_numbers))
        states.setTab(.system(.emoji_tab))
        states.setTab(.system(.last_tab))
        XCTAssertEqual(states.tabManager.existentialTab(), .qwerty_numbers)
        XCTAssertEqual(states.keyboardLanguage, .en_US)
    }
}
