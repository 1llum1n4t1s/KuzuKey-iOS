//
//  TabManager.swift
//  azooKey
//
//  Created by ensan on 2021/02/20.
//  Copyright © 2021 ensan. All rights reserved.
//

import CustardKit
import Foundation
import enum KanaKanjiConverterModule.InputStyle
import enum KanaKanjiConverterModule.KeyboardLanguage
import SwiftUI

extension TabData {
    func tab(config: any TabManagerConfiguration) -> KeyboardTab {
        switch self {
        case let .system(tab):
            switch tab {
            case .flick_japanese:
                return .existential(.flick_hira)
            case .flick_english:
                return .existential(.flick_abc)
            case .flick_numbersymbols:
                return .existential(.flick_numbersymbols)
            case .qwerty_japanese:
                return .existential(.qwerty_hira)
            case .qwerty_english:
                return .existential(.qwerty_abc)
            case .qwerty_numbers:
                return .existential(.qwerty_numbers)
            case .qwerty_symbols:
                return .existential(.qwerty_symbols)
            case .user_japanese:
                return .user_dependent(.japanese)
            case .user_english:
                return .user_dependent(.english)
            case .last_tab:
                return .last_tab
            case .clipboard_history_tab:
                return .existential(.special(.clipboard_history_tab))
            case .emoji_tab:
                return .existential(.special(.emoji))
            case .symbol_list_tab:
                return .existential(.special(.symbol_list))
            case .kaomoji_tab:
                return .existential(.special(.kaomoji))
            case .tab_bar_editor_tab:
                return .existential(.special(.tab_bar_editor))
            case .quick_settings_tab:
                return .existential(.special(.quick_settings))
            }
        case .custom:
            return .existential(.custard(.errorMessage))
        }
    }
}

public struct TabManager {
    var config: any TabManagerConfiguration
    public var tab: ManagerTab {
        if let temporalTab {
            return temporalTab
        } else {
            return currentTab
        }
    }

    @MainActor init(config: any TabManagerConfiguration) {
        self.config = config
        self.currentTab = Self.getDefaultTab(config: config).managerTab
    }
    /// メインのタブ。
    private var currentTab: ManagerTab
    /// 一時的に表示を切り替えるタブ。lastTabに反映されない。
    private var temporalTab: ManagerTab?
    /// 絵文字や記号一覧などの特殊なタブから戻る先。特殊なタブ同士の移動では変えない。
    private var lastTab: ManagerTab?
    /// 一時的なタブから移動したときの、そのタブ。戻るときに`lastTab`の上へ重ねる。
    private var lastTemporalTab: ManagerTab?
    /// 絵文字の検索を始める前の戻り先
    private var tabBeforeSearch: (tab: ManagerTab, temporalTab: ManagerTab?, language: KeyboardLanguage, tabBeforeNumbers: TabBeforeNumbers?)?
    /// 絵文字や記号一覧を開く前の言語。言語を持たない数字のタブへ戻るときに使う。
    private var lastTextLanguage: KeyboardLanguage = .ja_JP
    /// 一時的な文字のタブから数字のタブへ移る前の状態。戻るキーで一時的なタブへ戻し、次の入力欄へ残さないために使う。
    private var tabBeforeNumbers: TabBeforeNumbers?
    /// パネルに一時的なタブが重なっていることがあるので、パネルからの戻り先(`lastTab`)も持つ
    private typealias TabBeforeNumbers = (tab: ManagerTab, temporalTab: ManagerTab, language: KeyboardLanguage, lastTab: ManagerTab?)

    public enum ManagerTab {
        case existential(KeyboardTab.ExistentialTab)
        case user_dependent(KeyboardTab.UserDependentTab)
    }

    @MainActor static func existentialTab(of tab: ManagerTab, config: any TabManagerConfiguration) -> KeyboardTab.ExistentialTab {
        switch tab {
        case let .existential(tab):
            return tab
        case let .user_dependent(tab):
            return actualTab(of: tab, config: config)
        }
    }

    @MainActor public func existentialTab() -> KeyboardTab.ExistentialTab {
        Self.existentialTab(of: self.tab, config: config)
    }

    @MainActor static func actualTab(of tab: KeyboardTab.UserDependentTab, config: any TabManagerConfiguration) -> KeyboardTab.ExistentialTab {
        // ユーザの設定に合わせて遷移先のタブ(非user_dependent)を返す
        switch tab {
        case .english:
            switch config.englishLayout {
            case .flick:
                return .flick_abc
            case .qwerty:
                return .qwerty_abc
            }
        case .japanese:
            switch config.japaneseLayout {
            case .flick:
                return .flick_hira
            case .qwerty:
                return .qwerty_hira
            }
        }
    }

    @MainActor func isCurrentTab(tab: KeyboardTab) -> Bool {
        switch tab {
        case let .existential(actualTab):
            return Self.existentialTab(of: self.tab, config: config) == actualTab
        case let .user_dependent(type):
            return Self.actualTab(of: type, config: config) == Self.existentialTab(of: self.tab, config: config)
        case .last_tab:
            return false
        }
    }

    @MainActor mutating func initialize(variableStates: VariableStates) {
        self.temporalTab = nil
        self.leaveUnusedPanel(variableStates: variableStates)
        let actualTab = Self.existentialTab(of: self.currentTab, config: config)
        self.updateVariableStates(variableStates, inputStyle: actualTab.inputStyle, language: actualTab.language ?? self.lastTextLanguage)
    }

    @MainActor mutating func leaveUnusedPanel(variableStates: VariableStates) {
        guard let panel = Self.existentialTab(of: self.currentTab, config: config).flickPanel, !config.flickPanels.contains(panel) else {
            return
        }
        let (actualTab, managerTab) = Self.getDefaultTab(config: config)
        self.currentTab = managerTab
        if self.temporalTab == nil {
            self.updateVariableStates(variableStates, inputStyle: actualTab.inputStyle, language: actualTab.language ?? self.lastTextLanguage)
        }
    }

    @MainActor func updateInputStyle(variableStates: VariableStates) {
        variableStates.setInputStyle(existentialTab().inputStyle)
    }

    /// キーボードを閉じたときは、次に文字のタブから始める。絵文字の検索の途中なら、検索を始める前のタブへ戻す。
    @MainActor mutating func closeKeyboard(variableStates: VariableStates) {
        let isSearching = self.tabBeforeSearch != nil
        self.returnToTabBeforeSearch(variableStates: variableStates)
        self.tabBeforeSearch = nil
        self.leaveField(variableStates: variableStates, closesAllPanels: true, changesTab: isSearching)
    }

    /// キーボードを開いたまま別の入力欄へ移ったときに呼ぶ。絵文字などのパネルは開いたままにする。
    @MainActor mutating func moveToAnotherField(variableStates: VariableStates) {
        self.leaveField(variableStates: variableStates, closesAllPanels: false, changesTab: false)
    }

    @MainActor private mutating func leaveField(variableStates: VariableStates, closesAllPanels: Bool, changesTab: Bool) {
        var changesTab = changesTab
        if case let .existential(.special(tab)) = self.currentTab, closesAllPanels || tab.closesOnFieldChange {
            self.currentTab = self.lastTab ?? Self.getDefaultTab(config: config).managerTab
            self.lastTab = nil
            changesTab = true
        }
        // 一時的なタブは入力欄に合わせたものなので、次に開く入力欄へは持ち越さない
        if self.temporalTab != nil {
            self.temporalTab = nil
            changesTab = true
        }
        self.lastTemporalTab = nil
        // 数字のタブのまま閉じたときに、入力欄に合わせた言語を残さない
        if let tabBeforeNumbers {
            self.lastTextLanguage = tabBeforeNumbers.language
            self.tabBeforeNumbers = nil
            changesTab = true
        }
        if let tabBeforeNumbers = self.tabBeforeSearch?.tabBeforeNumbers {
            self.tabBeforeSearch?.language = tabBeforeNumbers.language
            self.tabBeforeSearch?.tabBeforeNumbers = nil
        }
        // 同じ画面が作り直されずに再び表示されることがあるので、入力方式と言語もここで戻す
        if changesTab {
            let actualTab = Self.existentialTab(of: self.tab, config: config)
            self.updateVariableStates(variableStates, inputStyle: actualTab.inputStyle, language: actualTab.language ?? self.lastTextLanguage)
        }
    }

    /// 検索は日本語のタブへ移るので、始める前の戻り先を覚えておく
    mutating func beginSearch() {
        self.tabBeforeSearch = self.lastTab.map { ($0, self.lastTemporalTab, self.lastTextLanguage, self.tabBeforeNumbers) }
    }

    mutating func endSearch() {
        self.tabBeforeSearch = nil
    }

    /// 検索から元の絵文字のパネルへ戻る前に呼ぶ。検索用のタブではなく、検索を始める前のタブが戻り先になる。
    @MainActor mutating func returnToTabBeforeSearch(variableStates: VariableStates) {
        if let tabBeforeSearch {
            self.currentTab = tabBeforeSearch.tab
            self.temporalTab = tabBeforeSearch.temporalTab
            self.tabBeforeNumbers = tabBeforeSearch.tabBeforeNumbers
            self.lastTextLanguage = tabBeforeSearch.language
            variableStates.keyboardLanguage = tabBeforeSearch.language
        }
    }

    /// 検索の途中で本文へ移ったときに呼ぶ。検索を始める前のタブで、本文に入力できるようにする。
    @MainActor mutating func leaveSearch(variableStates: VariableStates) {
        if let tabBeforeSearch, self.temporalTab == nil, self.isSpecialTab {
            // 検索の途中で開いたパネルは閉じず、閉じたときの戻り先だけを、検索を始める前のタブにする
            self.lastTab = tabBeforeSearch.tab
            self.lastTemporalTab = tabBeforeSearch.temporalTab
            self.tabBeforeNumbers = tabBeforeSearch.tabBeforeNumbers
            self.lastTextLanguage = tabBeforeSearch.language
            return
        }
        self.returnToTabBeforeSearch(variableStates: variableStates)
        let actualTab = self.existentialTab()
        variableStates.setInputStyle(actualTab.inputStyle)
        // 入力欄に合わせた一時的なタブの言語は、覚えている言語と違うことがある
        if let language = actualTab.language {
            variableStates.keyboardLanguage = language
        }
    }

    /// 検索の途中で別の入力欄へ移ったとき、検索の戻り先に、前の欄の一時的なタブを残さない
    mutating func updateTemporalTabBeforeSearch() {
        self.tabBeforeSearch?.temporalTab = self.temporalTab
    }

    private var isSpecialTab: Bool {
        if case .existential(.special) = self.tab { true } else { false }
    }

    private mutating func rememberTab() {
        if isSpecialTab {
            return
        }
        // 特殊タブを開いたまま、一時的なタブが重なっていることがある
        if case .existential(.special) = self.currentTab {} else {
            self.lastTab = self.currentTab
        }
        self.lastTemporalTab = self.temporalTab
    }

    /// 一時的なタブの言語は、入力欄に合わせたものなので覚えない。専用の画面は言語を持たず、その前の言語が残っている
    @MainActor private mutating func rememberTextLanguage(variableStates: VariableStates) {
        if self.temporalTab == nil, !self.isSpecialTab, variableStates.keyboardLanguage != .none {
            self.lastTextLanguage = variableStates.keyboardLanguage
        }
    }

    /// 数字のタブへ移る前に呼ぶ。数字のタブ同士の移動と、パネルからの移動では変えない。
    @MainActor private mutating func rememberTabBeforeNumbers() {
        let current = self.existentialTab()
        if self.isSpecialTab || current.isNumberOrSymbol {
            return
        }
        self.tabBeforeNumbers = self.temporalTab.map { (self.currentTab, $0, self.lastTextLanguage, self.lastTab) }
    }

    /// 数字のタブから、移る前の一時的なタブと同じタブへ戻るときは、一時的なまま戻す。
    @MainActor private mutating func returnToTabBeforeNumbers(_ destination: KeyboardTab.ExistentialTab) -> Bool {
        guard let tabBeforeNumbers, self.existentialTab().isNumberOrSymbol,
              Self.existentialTab(of: tabBeforeNumbers.temporalTab, config: config) == destination else {
            // 選び直したタブは、次の入力欄でも使う。絵文字の検索で移ったときは、数字のタブへ戻るので残す
            if !self.isSpecialTab {
                self.tabBeforeNumbers = nil
            }
            return false
        }
        self.currentTab = tabBeforeNumbers.tab
        self.temporalTab = tabBeforeNumbers.temporalTab
        self.lastTab = tabBeforeNumbers.lastTab
        self.lastTextLanguage = tabBeforeNumbers.language
        self.tabBeforeNumbers = nil
        return true
    }

    @MainActor private func updateVariableStates(_ variableStates: VariableStates, inputStyle: InputStyle, language: KeyboardLanguage?) {
        // VariableStateの状態を遷移先のタブに合わせて適切に変更する
        variableStates.setInputStyle(inputStyle)
        if let language {
            variableStates.keyboardLanguage = language
        }
        variableStates.updateResizingState()
    }

    var isTemporary: Bool {
        self.temporalTab != nil
    }

    @MainActor public func letterTab(for language: KeyboardLanguage) -> TabData.SystemTab {
        let isEnglish = language == .en_US
        let panel: FlickPanel = isEnglish ? .english : .japanese
        let layout = isEnglish ? config.englishLayout : config.japaneseLayout
        let panels = config.flickPanels
        if layout == .flick, !panels.contains(panel), let usable = FlickPanel.allCases.first(where: panels.contains) {
            return switch usable {
            case .japanese: .user_japanese
            case .english: .user_english
            case .numbers: .flick_numbersymbols
            }
        }
        return isEnglish ? .user_english : .user_japanese
    }

    @MainActor private static func getDefaultTab(config: any TabManagerConfiguration) -> (existentialTab: KeyboardTab.ExistentialTab, managerTab: ManagerTab) {
        let panels = config.flickPanels
        let tab: ManagerTab = if config.japaneseLayout != .flick || panels.contains(.japanese) {
            .user_dependent(.japanese)
        } else if panels.contains(.english) {
            .user_dependent(.english)
        } else {
            .existential(.flick_numbersymbols)
        }
        return (existentialTab(of: tab, config: config), tab)
    }

    @MainActor mutating func setTemporalTab(_ destination: KeyboardTab, variableStates: VariableStates) {
        self.rememberTextLanguage(variableStates: variableStates)
        let actualTab: KeyboardTab.ExistentialTab
        switch destination {
        case let .existential(tab):
            self.updateVariableStates(variableStates, inputStyle: tab.inputStyle, language: tab.language)
            self.temporalTab = .existential(tab)
        case let .user_dependent(tab):
            actualTab = Self.actualTab(of: tab, config: config)
            self.updateVariableStates(variableStates, inputStyle: actualTab.inputStyle, language: actualTab.language)
            self.temporalTab = .user_dependent(tab)
        case .last_tab:
            if let lastTab {
                actualTab = Self.existentialTab(of: lastTab, config: config)
                self.temporalTab = lastTab
            } else {
                (actualTab, self.temporalTab) = Self.getDefaultTab(config: config)
            }
            self.updateVariableStates(variableStates, inputStyle: actualTab.inputStyle, language: actualTab.language)
        }
    }

    @MainActor mutating func moveTab(to destination: KeyboardTab, variableStates: VariableStates) {
        self.rememberTextLanguage(variableStates: variableStates)
        switch destination {
        case let .existential(tab):
            self.updateVariableStates(variableStates, inputStyle: tab.inputStyle, language: tab.language)
            self.rememberTab()
            if tab.isNumberOrSymbol {
                self.rememberTabBeforeNumbers()
            }
            self.currentTab = .existential(tab)
        case let .user_dependent(tab):
            let actualTab = Self.actualTab(of: tab, config: config)
            self.updateVariableStates(variableStates, inputStyle: actualTab.inputStyle, language: actualTab.language)
            self.rememberTab()
            if self.returnToTabBeforeNumbers(actualTab) {
                return
            }
            self.currentTab = .user_dependent(tab)

        case .last_tab:
            // 適切なタブを取得する
            let returnTab = self.lastTemporalTab ?? self.lastTab
            if let returnTab, let lastTab,
               Self.existentialTab(of: returnTab, config: config) != Self.existentialTab(of: self.tab, config: config) {
                self.currentTab = lastTab
                self.temporalTab = self.lastTemporalTab
            } else {
                self.currentTab = Self.getDefaultTab(config: config).managerTab
                self.temporalTab = nil
            }
            let actualTab = Self.existentialTab(of: self.tab, config: config)
            self.updateVariableStates(variableStates, inputStyle: actualTab.inputStyle, language: actualTab.language ?? self.lastTextLanguage)
            self.lastTab = nil
            self.lastTemporalTab = nil
            return
        }
        self.temporalTab = nil
    }
}

public protocol TabManagerConfiguration {
    @MainActor var japaneseLayout: LanguageLayout { get }
    @MainActor var englishLayout: LanguageLayout { get }
    /// QWERTYの文字の上に数字の段を出すかどうか。どちらの言語でもQWERTYを使わないときは`false`にする。
    @MainActor var showsNumberRow: Bool { get }
    @MainActor var flickPanels: Set<FlickPanel> { get }
}

public extension TabManagerConfiguration {
    @MainActor var showsNumberRow: Bool { false }
    @MainActor var flickPanels: Set<FlickPanel> { Set(FlickPanel.allCases) }
}
