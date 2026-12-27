import CustardKit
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

    /// 絵文字の検索は日本語のタブへ移るが、絵文字へ戻った後の戻り先は、絵文字を最初に開く前のタブのままにすること
    func test_emojiSearchKeepsTheTabToReturnTo() {
        func search(_ states: VariableStates) {
            states.setTab(.system(.emoji_tab))
            states.setTab(.system(.user_japanese))
            states.upsideComponent = .search([.emoji])
        }
        func returnToEmoji(_ states: VariableStates) {
            states.returnToTabBeforeSearch()
            states.setTab(.system(.emoji_tab))
            states.upsideComponent = nil
        }

        let states = makeStates()
        states.setTab(.system(.user_english))
        for _ in 0..<2 {
            search(states)
            returnToEmoji(states)
            XCTAssertEqual(states.tabManager.returnTabLabel, "ABC")
        }
        states.setTab(.system(.last_tab))
        XCTAssertEqual(states.tabManager.existentialTab(), .qwerty_abc)
        XCTAssertEqual(states.keyboardLanguage, .en_US)

        // 検索の途中で開いたパネルからは、検索に使っていたタブへ戻る
        search(states)
        states.setTab(.system(.emoji_tab))
        states.setTab(.system(.last_tab))
        XCTAssertEqual(states.tabManager.existentialTab(), .flick_hira)
        returnToEmoji(states)
        states.setTab(.system(.last_tab))
        XCTAssertEqual(states.tabManager.existentialTab(), .qwerty_abc)

        // 言語を持たない数字のタブへ戻っても、その前に使っていた言語を保つ
        states.setTab(.system(.flick_numbersymbols))
        search(states)
        returnToEmoji(states)
        states.setTab(.system(.last_tab))
        XCTAssertEqual(states.keyboardLanguage, .en_US)

        let temporary = makeStates()
        temporary.setKeyboardType(.URL)
        search(temporary)
        returnToEmoji(temporary)
        temporary.setTab(.system(.last_tab))
        XCTAssertEqual(temporary.tabManager.existentialTab(), .qwerty_abc)
    }

    func test_closingDropsTheTemporaryTabWithoutReloading() {
        let states = makeStates()
        states.setKeyboardType(.numberPad)
        states.closeKeyboard()
        XCTAssertEqual(states.tabManager.existentialTab(), .flick_hira)
        XCTAssertEqual(states.keyboardLanguage, .ja_JP)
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

    func test_settingPanelsAreNotReopenedWithTheKeyboard() {
        for tab in [TabData.SystemTab.quick_settings_tab, .theme_list_tab] {
            let states = makeStates()
            states.setTab(.system(.user_english))
            states.setTab(.system(tab))
            states.closeKeyboard()
            states.initialize()
            XCTAssertEqual(states.tabManager.existentialTab(), .qwerty_abc)
            XCTAssertEqual(states.keyboardLanguage, .en_US)
        }
    }

    func test_closingOnASettingPanelRestoresTheInputStyleWithoutReloading() {
        let states = makeStates()
        states.setTab(.system(.qwerty_japanese))
        states.setTab(.system(.quick_settings_tab))
        states.closeKeyboard()
        XCTAssertEqual(states.tabManager.existentialTab(), .qwerty_hira)
        XCTAssertEqual(states.inputStyle, .roman2kana)
        XCTAssertEqual(states.keyboardLanguage, .ja_JP)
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

    /// パネルはタブバーの項目をもう一度押して閉じるので、開いている間はタブバーを隠せない
    @MainActor func test_everyTabBarDestinationKeepsTheTabBar() {
        let states = makeStates()
        let destinations = TabBarItem.items(undoAction: nil, includesEmoji: true, includesClipboardHistory: true).compactMap(\.destination)
        XCTAssertEqual(destinations.count, 4)
        for destination in destinations {
            states.setTab(destination)
            XCTAssertTrue(states.tabManager.existentialTab().isTabBarPanel)
            states.setTab(.system(.last_tab))
            XCTAssertFalse(states.tabManager.existentialTab().isTabBarPanel)
        }
    }

    func test_symbolsShareThePanelWithEmojiAndAreInsertedDirectly() {
        let states = makeStates()
        states.setTab(.system(.user_english))
        states.setTab(.system(.emoji_tab))
        states.setTab(.system(.symbol_list_tab))
        XCTAssertTrue(states.tabManager.existentialTab().isTabBarPanel)
        XCTAssertEqual(states.keyboardLanguage, .none)
        states.setTab(.system(.last_tab))
        XCTAssertEqual(states.tabManager.existentialTab(), .qwerty_abc)
        XCTAssertEqual(states.keyboardLanguage, .en_US)
    }

    func test_returnKeyNamesTheTabToReturnTo() {
        for (tab, label) in [(TabData.SystemTab.user_japanese, "あいう"), (.user_english, "ABC"), (.qwerty_numbers, "123")] {
            let states = makeStates()
            states.setTab(.system(tab))
            states.setTab(.system(.emoji_tab))
            states.setTab(.system(.symbol_list_tab))
            XCTAssertEqual(states.tabManager.returnTabLabel, label)
        }
        XCTAssertEqual(makeStates().tabManager.returnTabLabel, "あいう")

        let numberPad = makeStates()
        numberPad.setKeyboardType(.numberPad)
        numberPad.setTab(.system(.emoji_tab))
        XCTAssertEqual(numberPad.tabManager.returnTabLabel, "123")
    }

    /// 数字専用の入力欄の後で数字のタブに戻っても、直前の言語へ移れること
    func test_initializeRestoresTheTextLanguageOnANumberTab() {
        let states = makeStates()
        states.setTab(.system(.user_english))
        states.setTab(.system(.flick_numbersymbols))
        states.keyboardLanguage = .none
        states.initialize()
        XCTAssertEqual(states.keyboardLanguage, .en_US)
    }

    func test_symbolColumnsKeepHalfAndFullWidthPairsTogether() {
        for width: CGFloat in [105, 305, 345, 387, 859] {
            XCTAssertEqual(SymbolListCategory.width.columnCount(gridWidth: width) % 2, 0)
            XCTAssertGreaterThan(SymbolListCategory.domains.columnCount(gridWidth: width), 0)
        }
        for category in SymbolListCategory.allCases {
            XCTAssertEqual(Set(category.symbols).count, category.symbols.count)
        }
    }
}
