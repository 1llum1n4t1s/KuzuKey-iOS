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

    private final class MutableTabConfig: TabManagerConfiguration {
        var japaneseLayout = LanguageLayout.flick
        var englishLayout = LanguageLayout.flick
    }

    func test_changingTheLayoutUpdatesTheInputStyleOfTheCurrentTab() {
        let config = MutableTabConfig()
        let states = VariableStates(
            interfaceWidth: 390,
            orientation: .vertical,
            clipboardHistoryManagerConfig: ClipboardConfig(),
            tabManagerConfig: config,
            userDefaults: UserDefaults(suiteName: "TabManagerTests.\(UUID().uuidString)")!,
            layoutIdiom: .phone
        )
        states.initialize()
        config.japaneseLayout = .qwerty
        states.keyboardLayoutDidChange()
        XCTAssertEqual(states.tabManager.existentialTab(), .qwerty_hira)
        XCTAssertEqual(states.inputStyle, KeyboardTab.ExistentialTab.qwerty_hira.inputStyle)
    }

    func test_asciiOnlyFieldsStartWithoutJapanese() {
        let text = makeStates()
        text.setKeyboardType(.asciiCapable)
        XCTAssertEqual(text.tabManager.existentialTab(), .qwerty_abc)
        XCTAssertEqual(text.keyboardLanguage, .en_US)
        let number = makeStates()
        number.setKeyboardType(.asciiCapableNumberPad)
        XCTAssertEqual(number.tabManager.existentialTab(), .custard(.numberPad))
    }

    func test_movingToAnotherFieldFollowsItsType() {
        let states = makeStates()
        states.moveToField(keyboardType: .asciiCapable)
        XCTAssertEqual(states.tabManager.existentialTab(), .qwerty_abc)
        // 同じ種類の欄では、手で選んだタブを保つ
        states.setTab(.system(.user_japanese))
        states.moveToField(keyboardType: .asciiCapable)
        XCTAssertEqual(states.tabManager.existentialTab(), .flick_hira)
        states.moveToField(keyboardType: .numberPad)
        XCTAssertEqual(states.tabManager.existentialTab(), .custard(.numberPad))
        states.moveToField(keyboardType: .default)
        XCTAssertEqual(states.tabManager.existentialTab(), .flick_hira)
        XCTAssertEqual(states.keyboardLanguage, .ja_JP)
    }

    /// 欄に合わせた英語から「123」を開き、戻るキーで戻っても、次の普通の欄へ英語が残らないこと
    func test_returningFromNumbersKeepsTheTabOfTheFieldTemporary() {
        for numbers in [[TabData.SystemTab.flick_numbersymbols], [.qwerty_numbers, .qwerty_symbols], [.qwerty_numbers, .emoji_tab, .last_tab]] {
            let states = makeStates()
            states.moveToField(keyboardType: .asciiCapable)
            numbers.forEach { states.setTab(.system($0)) }
            XCTAssertEqual(states.keyboardLanguage, .en_US)
            states.setTab(.system(.user_english))
            XCTAssertEqual(states.tabManager.existentialTab(), .qwerty_abc)
            XCTAssertEqual(states.keyboardLanguage, .en_US)
            states.moveToField(keyboardType: .default)
            XCTAssertEqual(states.tabManager.existentialTab(), .flick_hira)
            XCTAssertEqual(states.keyboardLanguage, .ja_JP)

            // 数字のタブのまま移ったときは、数字のタブを保ち、戻る先だけを元の言語にする
            states.moveToField(keyboardType: .asciiCapable)
            numbers.forEach { states.setTab(.system($0)) }
            states.moveToField(keyboardType: .default)
            XCTAssertTrue(states.tabManager.existentialTab().isNumberOrSymbol)
            XCTAssertEqual(states.keyboardLanguage, .ja_JP)
        }
        // パネルに重なった一時的なタブから数字のタブを往復しても、パネルからの戻り先は変わらない
        let overPanel = makeStates()
        overPanel.setTab(.system(.emoji_tab))
        overPanel.moveToField(keyboardType: .asciiCapable)
        overPanel.setTab(.system(.flick_numbersymbols))
        overPanel.setTab(.system(.user_english))
        overPanel.moveToField(keyboardType: .default)
        XCTAssertEqual(overPanel.tabManager.returnTabLabel, "あいう")
        overPanel.setTab(.system(.last_tab))
        XCTAssertEqual(overPanel.tabManager.existentialTab(), .flick_hira)
        // 絵文字の検索の途中でタブを変えても、検索を始める前の状態へ戻る
        for tabInSearch in [TabData.SystemTab.flick_numbersymbols, .user_english] {
            for movesDuringSearch in [false, true] {
                let searching = makeStates()
                searching.moveToField(keyboardType: .asciiCapable)
                searching.setTab(.system(.flick_numbersymbols))
                searching.setTab(.system(.emoji_tab))
                searching.setTab(.system(.user_japanese))
                searching.upsideComponent = .search([.emoji])
                searching.setTab(.system(tabInSearch))
                if movesDuringSearch {
                    searching.moveToField(keyboardType: .default)
                }
                searching.returnToTabBeforeSearch()
                searching.setTab(.system(.emoji_tab))
                searching.upsideComponent = nil
                searching.setTab(.system(.last_tab))
                XCTAssertEqual(searching.tabManager.existentialTab(), .flick_numbersymbols)
                XCTAssertEqual(searching.keyboardLanguage, movesDuringSearch ? .ja_JP : .en_US)
                if !movesDuringSearch {
                    searching.setTab(.system(.user_english))
                    searching.moveToField(keyboardType: .default)
                    XCTAssertEqual(searching.tabManager.existentialTab(), .flick_hira)
                    XCTAssertEqual(searching.keyboardLanguage, .ja_JP)
                }
            }
        }
        // 数字のタブから言語のキーで選び直したタブは、次の欄でも使う
        let chosen = makeStates()
        chosen.setTab(.system(.user_english))
        chosen.moveToField(keyboardType: .URL)
        chosen.setTab(.system(.qwerty_numbers))
        chosen.setTab(.system(.user_japanese))
        chosen.moveToField(keyboardType: .default)
        XCTAssertEqual(chosen.tabManager.existentialTab(), .flick_hira)
        // 普通の欄で選んだ英語は、数字のタブを挟んでも残る
        let english = makeStates()
        english.setTab(.system(.user_english))
        english.setTab(.system(.qwerty_numbers))
        english.setTab(.system(.user_english))
        english.closeKeyboard()
        XCTAssertEqual(english.tabManager.existentialTab(), .qwerty_abc)
    }

    /// 数字のタブのまま次の欄へ移っても、自分で最後に選んだ言語へ戻れること
    func test_numbersKeepTheLanguageChosenBeforeTheField() {
        func search(_ states: VariableStates, choosing tab: TabData.SystemTab) {
            states.setTab(.system(.emoji_tab))
            states.setTab(.system(.user_japanese))
            states.upsideComponent = .search([.emoji])
            states.setTab(.system(tab))
            if tab == .user_english {
                states.setTab(.system(.flick_numbersymbols))
            }
            states.returnToTabBeforeSearch()
            states.setTab(.system(.emoji_tab))
            states.upsideComponent = nil
            states.setTab(.system(.last_tab))
        }

        let english = makeStates()
        english.setTab(.system(.user_english))
        english.moveToField(keyboardType: .asciiCapable)
        english.setTab(.system(.flick_numbersymbols))
        english.moveToField(keyboardType: .default)
        XCTAssertEqual(english.keyboardLanguage, .en_US)

        let japanese = makeStates()
        japanese.moveToField(keyboardType: .asciiCapable)
        japanese.setTab(.system(.flick_numbersymbols))
        japanese.setTab(.system(.user_japanese))
        japanese.moveToField(keyboardType: .URL)
        japanese.setTab(.system(.flick_numbersymbols))
        japanese.moveToField(keyboardType: .default)
        XCTAssertEqual(japanese.keyboardLanguage, .ja_JP)

        // 絵文字の検索の途中で選んだ言語は、検索を終えたら残さない
        let searchedInJapanese = makeStates()
        searchedInJapanese.moveToField(keyboardType: .asciiCapable)
        search(searchedInJapanese, choosing: .user_english)
        XCTAssertEqual(searchedInJapanese.tabManager.existentialTab(), .qwerty_abc)
        searchedInJapanese.setTab(.system(.flick_numbersymbols))
        searchedInJapanese.moveToField(keyboardType: .default)
        XCTAssertEqual(searchedInJapanese.keyboardLanguage, .ja_JP)

        let searchedInEnglish = makeStates()
        searchedInEnglish.setTab(.system(.user_english))
        searchedInEnglish.setTab(.system(.flick_numbersymbols))
        searchedInEnglish.setTab(.system(.user_english))
        searchedInEnglish.moveToField(keyboardType: .asciiCapable)
        search(searchedInEnglish, choosing: .flick_numbersymbols)
        searchedInEnglish.setTab(.system(.flick_numbersymbols))
        searchedInEnglish.moveToField(keyboardType: .default)
        XCTAssertEqual(searchedInEnglish.keyboardLanguage, .en_US)
    }

    func test_movingToAnotherFieldFromAPanelReturnsToItsTab() {
        for (from, to, expected) in [
            (UIKeyboardType.asciiCapable, UIKeyboardType.default, KeyboardTab.ExistentialTab.flick_hira),
            (.default, .asciiCapable, .qwerty_abc),
        ] {
            // 絵文字の検索の途中
            let searching = makeStates()
            searching.setKeyboardType(from)
            searching.setTab(.system(.emoji_tab))
            searching.setTab(.system(.user_japanese))
            searching.upsideComponent = .search([.emoji])
            searching.moveToField(keyboardType: to)
            searching.returnToTabBeforeSearch()
            searching.setTab(.system(.emoji_tab))
            searching.upsideComponent = nil
            searching.setTab(.system(.last_tab))
            XCTAssertEqual(searching.tabManager.existentialTab(), expected)

            // 設定のパネル
            let settings = makeStates()
            settings.setKeyboardType(from)
            settings.setTab(.system(.quick_settings_tab))
            settings.moveToField(keyboardType: to)
            XCTAssertEqual(settings.tabManager.existentialTab(), expected)
        }
        // 数字のタブへ戻っても、前の欄の英語が残らない
        for panel in [TabData.SystemTab.emoji_tab, .quick_settings_tab] {
            let number = makeStates()
            number.setTab(.system(.flick_numbersymbols))
            number.moveToField(keyboardType: .asciiCapable)
            number.setTab(.system(panel))
            number.setTab(.system(.emoji_tab))
            number.moveToField(keyboardType: .default)
            number.setTab(.system(.last_tab))
            XCTAssertEqual(number.keyboardLanguage, .ja_JP)
        }
        // 絵文字のパネルは開いたまま、戻り先だけを合わせる
        let emoji = makeStates()
        emoji.setKeyboardType(.asciiCapable)
        emoji.setTab(.system(.emoji_tab))
        emoji.moveToField(keyboardType: .default)
        emoji.setTab(.system(.last_tab))
        XCTAssertEqual(emoji.tabManager.existentialTab(), .flick_hira)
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
        let states = makeStates()
        states.setTab(.system(.user_english))
        states.setTab(.system(.quick_settings_tab))
        states.closeKeyboard()
        states.initialize()
        XCTAssertEqual(states.tabManager.existentialTab(), .qwerty_abc)
        XCTAssertEqual(states.keyboardLanguage, .en_US)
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
        let destinations = TabBarItem.items(undoAction: nil, includesClipboardHistory: true).compactMap(\.destination)
        XCTAssertEqual(destinations.count, 4)
        for destination in destinations {
            states.setTab(destination)
            XCTAssertTrue(states.tabManager.existentialTab().isTabBarPanel)
            states.setTab(.system(.last_tab))
            XCTAssertFalse(states.tabManager.existentialTab().isTabBarPanel)
        }
    }

    func test_tabBarItemsKeepTheirOrder() {
        let actions = TabBarItem.items(undoAction: nil, includesClipboardHistory: true).map(\.actions.last)
        XCTAssertEqual(actions, [
            .moveTab(.system(.quick_settings_tab)), .moveTab(.system(.symbol_list_tab)), .moveTab(.system(.emoji_tab)),
            .setCursorBar(.on), .moveTab(.system(.clipboard_history_tab)), .dismissKeyboard,
        ])
    }

    func test_onlyTheSettingsItemIsReplacedByUndo() {
        let items = TabBarItem.items(undoAction: nil, includesClipboardHistory: false)
        let undoItems = TabBarItem.items(undoAction: .delete(1), includesClipboardHistory: false)
        XCTAssertEqual(undoItems.first?.actions, [.delete(1)])
        XCTAssertEqual(undoItems.dropFirst().map(\.actions), items.dropFirst().map(\.actions))
    }

    func test_symbolsAreInsertedDirectlyAndReturnToTheTextTab() {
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
