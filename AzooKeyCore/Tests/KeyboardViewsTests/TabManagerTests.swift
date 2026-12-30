import CustardKit
import KanaKanjiConverterModule
@testable import KeyboardViews
import Testing
import UIKit

@MainActor
struct TabManagerTests {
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

    @Test func changingTheLayoutUpdatesTheInputStyleOfTheCurrentTab() {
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
        #expect(states.tabManager.existentialTab() == .qwerty_hira)
        #expect(states.inputStyle == KeyboardTab.ExistentialTab.qwerty_hira.inputStyle)
    }

    @Test func settingsChangeUpdatesTheInputStyleOfTheCurrentTab() {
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
        states.closeKeyboard()
        config.japaneseLayout = .qwerty
        states.settingsDidChange()
        #expect(states.inputStyle == KeyboardTab.ExistentialTab.qwerty_hira.inputStyle)
        config.japaneseLayout = .flick
        states.settingsDidChange()
        #expect(states.inputStyle == KeyboardTab.ExistentialTab.flick_hira.inputStyle)
    }

    @Test func asciiOnlyFieldsStartWithoutJapanese() {
        let text = makeStates()
        text.setKeyboardType(.asciiCapable)
        #expect(text.tabManager.existentialTab() == .qwerty_abc)
        #expect(text.keyboardLanguage == .en_US)
        let number = makeStates()
        number.setKeyboardType(.asciiCapableNumberPad)
        #expect(number.tabManager.existentialTab() == .custard(.numberPad))
    }

    @Test func movingToAnotherFieldFollowsItsType() {
        let states = makeStates()
        states.moveToField(keyboardType: .asciiCapable)
        #expect(states.tabManager.existentialTab() == .qwerty_abc)
        states.setTab(.system(.user_japanese))
        states.moveToField(keyboardType: .asciiCapable)
        #expect(states.tabManager.existentialTab() == .flick_hira)
        states.moveToField(keyboardType: .numberPad)
        #expect(states.tabManager.existentialTab() == .custard(.numberPad))
        states.moveToField(keyboardType: .default)
        #expect(states.tabManager.existentialTab() == .flick_hira)
        #expect(states.keyboardLanguage == .ja_JP)
    }

    /// 欄に合わせた英語から「123」を開き、戻るキーで戻っても、次の普通の欄へ英語が残らないこと
    @Test func returningFromNumbersKeepsTheTabOfTheFieldTemporary() {
        for numbers in [[TabData.SystemTab.flick_numbersymbols], [.qwerty_numbers, .qwerty_symbols], [.qwerty_numbers, .emoji_tab, .last_tab]] {
            let states = makeStates()
            states.moveToField(keyboardType: .asciiCapable)
            numbers.forEach { states.setTab(.system($0)) }
            #expect(states.keyboardLanguage == .en_US)
            states.setTab(.system(.user_english))
            #expect(states.tabManager.existentialTab() == .qwerty_abc)
            #expect(states.keyboardLanguage == .en_US)
            states.moveToField(keyboardType: .default)
            #expect(states.tabManager.existentialTab() == .flick_hira)
            #expect(states.keyboardLanguage == .ja_JP)

            states.moveToField(keyboardType: .asciiCapable)
            numbers.forEach { states.setTab(.system($0)) }
            states.moveToField(keyboardType: .default)
            #expect(states.tabManager.existentialTab().isNumberOrSymbol)
            #expect(states.keyboardLanguage == .ja_JP)
        }
        let overPanel = makeStates()
        overPanel.setTab(.system(.emoji_tab))
        overPanel.moveToField(keyboardType: .asciiCapable)
        overPanel.setTab(.system(.flick_numbersymbols))
        overPanel.setTab(.system(.user_english))
        overPanel.moveToField(keyboardType: .default)
        overPanel.setTab(.system(.last_tab))
        #expect(overPanel.tabManager.existentialTab() == .flick_hira)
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
                #expect(searching.tabManager.existentialTab() == .flick_numbersymbols)
                #expect(searching.keyboardLanguage == (movesDuringSearch ? .ja_JP : .en_US))
                if !movesDuringSearch {
                    searching.setTab(.system(.user_english))
                    searching.moveToField(keyboardType: .default)
                    #expect(searching.tabManager.existentialTab() == .flick_hira)
                    #expect(searching.keyboardLanguage == .ja_JP)
                }
            }
        }
        let chosen = makeStates()
        chosen.setTab(.system(.user_english))
        chosen.moveToField(keyboardType: .URL)
        chosen.setTab(.system(.qwerty_numbers))
        chosen.setTab(.system(.user_japanese))
        chosen.moveToField(keyboardType: .default)
        #expect(chosen.tabManager.existentialTab() == .flick_hira)
        let english = makeStates()
        english.setTab(.system(.user_english))
        english.setTab(.system(.qwerty_numbers))
        english.setTab(.system(.user_english))
        english.closeKeyboard()
        #expect(english.tabManager.existentialTab() == .qwerty_abc)
    }

    /// 数字のタブのまま次の欄へ移っても、自分で最後に選んだ言語へ戻れること
    @Test func numbersKeepTheLanguageChosenBeforeTheField() {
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
        #expect(english.keyboardLanguage == .en_US)

        let japanese = makeStates()
        japanese.moveToField(keyboardType: .asciiCapable)
        japanese.setTab(.system(.flick_numbersymbols))
        japanese.setTab(.system(.user_japanese))
        japanese.moveToField(keyboardType: .URL)
        japanese.setTab(.system(.flick_numbersymbols))
        japanese.moveToField(keyboardType: .default)
        #expect(japanese.keyboardLanguage == .ja_JP)

        let searchedInJapanese = makeStates()
        searchedInJapanese.moveToField(keyboardType: .asciiCapable)
        search(searchedInJapanese, choosing: .user_english)
        #expect(searchedInJapanese.tabManager.existentialTab() == .qwerty_abc)
        searchedInJapanese.setTab(.system(.flick_numbersymbols))
        searchedInJapanese.moveToField(keyboardType: .default)
        #expect(searchedInJapanese.keyboardLanguage == .ja_JP)

        let searchedInEnglish = makeStates()
        searchedInEnglish.setTab(.system(.user_english))
        searchedInEnglish.setTab(.system(.flick_numbersymbols))
        searchedInEnglish.setTab(.system(.user_english))
        searchedInEnglish.moveToField(keyboardType: .asciiCapable)
        search(searchedInEnglish, choosing: .flick_numbersymbols)
        searchedInEnglish.setTab(.system(.flick_numbersymbols))
        searchedInEnglish.moveToField(keyboardType: .default)
        #expect(searchedInEnglish.keyboardLanguage == .en_US)
    }

    @Test func movingToAnotherFieldFromAPanelReturnsToItsTab() {
        for (from, to, expected) in [
            (UIKeyboardType.asciiCapable, UIKeyboardType.default, KeyboardTab.ExistentialTab.flick_hira),
            (.default, .asciiCapable, .qwerty_abc),
        ] {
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
            #expect(searching.tabManager.existentialTab() == expected)

            let settings = makeStates()
            settings.setKeyboardType(from)
            settings.setTab(.system(.quick_settings_tab))
            settings.moveToField(keyboardType: to)
            #expect(settings.tabManager.existentialTab() == expected)
        }
        for panel in [TabData.SystemTab.emoji_tab, .quick_settings_tab] {
            let number = makeStates()
            number.setTab(.system(.flick_numbersymbols))
            number.moveToField(keyboardType: .asciiCapable)
            number.setTab(.system(panel))
            number.setTab(.system(.emoji_tab))
            number.moveToField(keyboardType: .default)
            number.setTab(.system(.last_tab))
            #expect(number.keyboardLanguage == .ja_JP)
        }
        let emoji = makeStates()
        emoji.setKeyboardType(.asciiCapable)
        emoji.setTab(.system(.emoji_tab))
        emoji.moveToField(keyboardType: .default)
        emoji.setTab(.system(.last_tab))
        #expect(emoji.tabManager.existentialTab() == .flick_hira)
    }

    @Test func backFromConsecutiveSpecialTabsReturnsToTheTextTab() {
        let states = makeStates()
        states.setTab(.system(.user_english))
        states.setTab(.system(.symbol_list_tab))
        states.setTab(.system(.emoji_tab))
        states.setTab(.system(.emoji_tab))
        states.setTab(.system(.last_tab))
        #expect(states.tabManager.existentialTab() == .qwerty_abc)
        #expect(states.keyboardLanguage == .en_US)
    }

    /// 絵文字の検索の途中で閉じても、検索用の日本語のタブではなく、絵文字を開く前のタブから始まること
    @Test func closingDuringEmojiSearchReturnsToTheTabBeforeThePanel() {
        for opensPanelAgain in [false, true] {
            let states = makeStates()
            states.setTab(.system(.user_english))
            states.setTab(.system(.emoji_tab))
            states.setTab(.system(.user_japanese))
            states.upsideComponent = .search([.emoji])
            if opensPanelAgain {
                states.setTab(.system(.symbol_list_tab))
            }
            states.closeKeyboard()
            #expect(states.tabManager.existentialTab() == .qwerty_abc)
            #expect(states.keyboardLanguage == .en_US)
            #expect(states.inputStyle == KeyboardTab.ExistentialTab.qwerty_abc.inputStyle)
            #expect(states.upsideComponent == nil)
        }
    }

    @Test func backReturnsToTheTemporaryTabOnlyWhileTheKeyboardStaysOpen() {
        let states = makeStates()
        states.setKeyboardType(.URL)
        states.setTab(.system(.symbol_list_tab))
        states.setTab(.system(.last_tab))
        #expect(states.tabManager.existentialTab() == .qwerty_abc)

        states.closeKeyboard()
        states.initialize()
        #expect(states.tabManager.existentialTab() == .flick_hira)

        states.setKeyboardType(.URL)
        states.setTab(.system(.symbol_list_tab))
        states.closeKeyboard()
        states.initialize()
        states.setTab(.system(.last_tab))
        #expect(states.tabManager.existentialTab() == .flick_hira)
    }

    /// 絵文字の検索は日本語のタブへ移るが、絵文字へ戻った後の戻り先は、絵文字を最初に開く前のタブのままにすること
    @Test func emojiSearchKeepsTheTabToReturnTo() {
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
        }
        states.setTab(.system(.last_tab))
        #expect(states.tabManager.existentialTab() == .qwerty_abc)
        #expect(states.keyboardLanguage == .en_US)

        search(states)
        states.setTab(.system(.emoji_tab))
        states.setTab(.system(.last_tab))
        #expect(states.tabManager.existentialTab() == .flick_hira)
        returnToEmoji(states)
        states.setTab(.system(.last_tab))
        #expect(states.tabManager.existentialTab() == .qwerty_abc)

        states.setTab(.system(.flick_numbersymbols))
        search(states)
        returnToEmoji(states)
        states.setTab(.system(.last_tab))
        #expect(states.keyboardLanguage == .en_US)

        let temporary = makeStates()
        temporary.setKeyboardType(.URL)
        search(temporary)
        returnToEmoji(temporary)
        temporary.setTab(.system(.last_tab))
        #expect(temporary.tabManager.existentialTab() == .qwerty_abc)
    }

    /// 検索の途中で本文へ移ると、絵文字を開く前のタブで入力を続けられること
    @Test func leavingTheSearchReturnsToTheTabBeforeThePanel() {
        let states = makeStates()
        states.setTab(.system(.user_english))
        states.setTab(.system(.emoji_tab))
        states.setTab(.system(.user_japanese))
        states.upsideComponent = .search([.emoji])
        states.leaveSearch()
        states.upsideComponent = nil
        #expect(states.tabManager.existentialTab() == .qwerty_abc)
        #expect(states.keyboardLanguage == .en_US)
        #expect(states.inputStyle == KeyboardTab.ExistentialTab.qwerty_abc.inputStyle)
    }

    /// 前に使った言語が日本語でも、入力欄に合わせた英語のタブへ戻ったら、英語で入力できること
    @Test func leavingTheSearchRestoresTheLanguageOfTheField() {
        let states = makeStates()
        states.setKeyboardType(.URL)
        states.setTab(.system(.emoji_tab))
        states.setTab(.system(.user_japanese))
        states.upsideComponent = .search([.emoji])
        states.leaveSearch()
        #expect(states.tabManager.existentialTab() == .qwerty_abc)
        #expect(states.keyboardLanguage == .en_US)
    }

    /// 検索の途中で開いたパネルは、本文に記号を入れても開いたままにし、閉じたら絵文字を開く前のタブへ戻ること
    @Test func panelOpenedDuringTheSearchStaysOpen() {
        for isTemporary in [false, true] {
            let states = makeStates()
            if isTemporary {
                states.setKeyboardType(.URL)
            } else {
                states.setTab(.system(.user_english))
            }
            states.setTab(.system(.emoji_tab))
            states.setTab(.system(.user_japanese))
            states.upsideComponent = .search([.emoji])
            states.setTab(.system(.symbol_list_tab))
            states.leaveSearch()
            states.upsideComponent = nil
            #expect(states.tabManager.existentialTab() == .special(.symbol_list))
            states.setTab(.system(.last_tab))
            #expect(states.tabManager.existentialTab() == .qwerty_abc)
            #expect(states.keyboardLanguage == .en_US)
        }
    }

    /// 検索を始めても、キーボード全体の高さが変わらないこと
    @Test func searchKeepsTheHeightOfTheKeyboard() {
        let states = makeStates()
        #expect(Design.upsideComponentHeight(.search([.emoji]), context: states.layoutContext) == 0)
        let layout = EmojiSearchLayout(states)
        #expect(!layout.isInline)
        var design = TabDependentDesign(width: 5, height: 4, interfaceSize: states.interfaceSize, layoutContext: states.layoutContext)
        let height = design.keysHeight
        design.heightAboveKeys = layout.fieldRowHeight
        #expect(abs(design.keysHeight + layout.fieldRowHeight - height) <= 0.01)
        #expect(design.keyViewHeight + design.verticalSpacing >= 40)
    }

    @Test func closingDropsTheTemporaryTabWithoutReloading() {
        let states = makeStates()
        states.setKeyboardType(.numberPad)
        states.closeKeyboard()
        #expect(states.tabManager.existentialTab() == .flick_hira)
        #expect(states.keyboardLanguage == .ja_JP)
    }

    @Test func temporaryTabOverASpecialTabKeepsTheTextTabToReturnTo() {
        let states = makeStates()
        states.setTab(.system(.user_english))
        states.setTab(.system(.emoji_tab))
        states.moveToField(keyboardType: .numberPad)
        states.setTab(.system(.symbol_list_tab))
        states.closeKeyboard()
        states.initialize()
        #expect(states.tabManager.existentialTab() == .qwerty_abc)
    }

    @Test func panelsAreNotReopenedWithTheKeyboard() {
        for panel in [TabData.SystemTab.quick_settings_tab, .symbol_list_tab, .emoji_tab, .clipboard_history_tab] {
            let states = makeStates()
            states.setTab(.system(.user_english))
            states.setTab(.system(panel))
            states.closeKeyboard()
            #expect(states.tabManager.existentialTab() == .qwerty_abc)
            states.initialize()
            #expect(states.tabManager.existentialTab() == .qwerty_abc)
            #expect(states.keyboardLanguage == .en_US)
        }
    }

    @Test func closingOnASettingPanelRestoresTheInputStyleWithoutReloading() {
        let states = makeStates()
        states.setTab(.system(.qwerty_japanese))
        states.setTab(.system(.quick_settings_tab))
        states.closeKeyboard()
        #expect(states.tabManager.existentialTab() == .qwerty_hira)
        #expect(states.inputStyle == .roman2kana)
        #expect(states.keyboardLanguage == .ja_JP)
    }

    @Test func backFromSpecialTabRestoresTheLanguageOfALanguagelessTab() {
        let states = makeStates()
        states.setTab(.system(.user_english))
        states.setTab(.system(.qwerty_numbers))
        states.setTab(.system(.emoji_tab))
        states.setTab(.system(.last_tab))
        #expect(states.tabManager.existentialTab() == .qwerty_numbers)
        #expect(states.keyboardLanguage == .en_US)
    }

    /// パネルはタブバーの項目をもう一度押して閉じるので、開いている間はタブバーを隠せない
    @MainActor @Test func everyTabBarDestinationKeepsTheTabBar() {
        let states = makeStates()
        let destinations = TabBarItem.items(undoAction: nil, includesClipboardHistory: true).compactMap(\.destination)
        #expect(destinations.count == 4)
        for destination in destinations {
            states.setTab(destination)
            #expect(states.tabManager.existentialTab().isTabBarPanel)
            states.setTab(.system(.last_tab))
            #expect(!states.tabManager.existentialTab().isTabBarPanel)
        }
    }

    @Test func tabBarItemsKeepTheirOrder() {
        let actions = TabBarItem.items(undoAction: nil, includesClipboardHistory: true).map(\.actions.last)
        #expect(actions == [
            .moveTab(.system(.quick_settings_tab)), .moveTab(.system(.symbol_list_tab)), .moveTab(.system(.emoji_tab)),
            .setCursorBar(.on), .moveTab(.system(.clipboard_history_tab)), .dismissKeyboard,
        ])
    }

    @Test func onlyTheSettingsItemIsReplacedByUndo() {
        let items = TabBarItem.items(undoAction: nil, includesClipboardHistory: false)
        let undoItems = TabBarItem.items(undoAction: .delete(1), includesClipboardHistory: false)
        #expect(undoItems.first?.actions == [.delete(1)])
        #expect(undoItems.dropFirst().map(\.actions) == items.dropFirst().map(\.actions))
    }

    /// タブバーで開いているパネルのボタンをもう一度押すと、パネルを開く前のタブへ戻ること
    @Test func panelsReturnToTheTabBeforeOpening() {
        for (tab, expected, language) in [
            (TabData.SystemTab.user_japanese, KeyboardTab.ExistentialTab.flick_hira, KeyboardLanguage.ja_JP),
            (.user_english, .qwerty_abc, .en_US),
            (.qwerty_numbers, .qwerty_numbers, .ja_JP),
        ] {
            let states = makeStates()
            states.setTab(.system(tab))
            states.setTab(.system(.emoji_tab))
            states.setTab(.system(.symbol_list_tab))
            #expect(states.tabManager.existentialTab().isTabBarPanel)
            #expect(states.keyboardLanguage == .none)
            states.setTab(.system(.last_tab))
            #expect(states.tabManager.existentialTab() == expected)
            #expect(states.keyboardLanguage == language)
        }

        let numberPad = makeStates()
        numberPad.setKeyboardType(.numberPad)
        let numberTab = numberPad.tabManager.existentialTab()
        numberPad.setTab(.system(.emoji_tab))
        numberPad.setTab(.system(.last_tab))
        #expect(numberPad.tabManager.existentialTab() == numberTab)
    }

    /// 数字専用の入力欄の後で数字のタブに戻っても、直前の言語へ移れること
    @Test func initializeRestoresTheTextLanguageOnANumberTab() {
        let states = makeStates()
        states.setTab(.system(.user_english))
        states.setTab(.system(.flick_numbersymbols))
        states.keyboardLanguage = .none
        states.initialize()
        #expect(states.keyboardLanguage == .en_US)
    }

    @Test func symbolColumnsKeepHalfAndFullWidthPairsTogether() {
        for width: CGFloat in [105, 305, 345, 387, 859] {
            for section in SymbolListCategory.allCases.flatMap(\.sections) {
                let count = section.columnCount(gridWidth: width)
                #expect(section.isWide ? count > 0 : count % 2 == 0)
            }
        }
        for category in SymbolListCategory.allCases {
            #expect(Set(category.symbols).count == category.symbols.count)
            #expect(category.sections.flatMap(\.symbols) == category.symbols)
        }
    }

    /// 顔文字は、変換で別の字にならないように確定した文字として入れること
    @Test func kaomojiIsInsertedDirectly() {
        for face in SymbolListCategory.kaomoji.symbols {
            #expect(ActionType.inputSymbol(face) == [.input(face, simplyInsert: true)])
        }
    }

    /// 履歴で、顔文字のような長い文字列が記号と同じ狭いボタンに入らないこと
    @Test func recentSymbolsSeparateLongTexts() {
        let sections = SymbolListSection.recent(["α", "(^_^)", "「」", ".com", "√"])
        #expect(sections.map(\.symbols) == [["α", "「」", "√"], ["(^_^)", ".com"]])
        #expect(sections.map(\.isWide) == [false, true])
        #expect(SymbolListSection.recent(["(^_^)"]).map(\.isWide) == [true])
        #expect(SymbolListSection.recent([]).isEmpty)
    }
}
