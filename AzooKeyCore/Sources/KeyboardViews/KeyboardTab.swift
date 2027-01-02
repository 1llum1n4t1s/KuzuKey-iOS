//
//  KeyboardTab.swift
//  azooKey
//
//  Created by ensan on 2022/12/20.
//  Copyright © 2022 ensan. All rights reserved.
//

import CustardKit
import Foundation
import KanaKanjiConverterModule

public enum UpsideComponent: Equatable, Sendable {
    case search([ConverterBehaviorSemantics.ReplacementTarget])
    case supplementaryCandidates
    case reportSuggestion(ReportContent)
}

public enum KeyboardTab: Equatable {
    case existential(ExistentialTab)
    case user_dependent(UserDependentTab)
    case last_tab

    public enum ExistentialTab: Equatable {
        case flick_hira
        case flick_abc
        case flick_numbersymbols
        case qwerty_hira
        case qwerty_abc
        case qwerty_numbers
        case qwerty_symbols
        case custard(Custard)
        case special(SpecialTab)

        public static func == (lhs: ExistentialTab, rhs: ExistentialTab) -> Bool {
            switch (lhs, rhs) {
            case (.flick_hira, .flick_hira), (.flick_abc, .flick_abc), (.flick_numbersymbols, .flick_numbersymbols), (.qwerty_hira, .qwerty_hira), (.qwerty_abc, .qwerty_abc), (.qwerty_numbers, .qwerty_numbers), (.qwerty_symbols, .qwerty_symbols): return true
            case (.custard(let l), .custard(let r)):
                return l.identifier == r.identifier
                    && l.input_style == r.input_style
                    && l.language == r.language
                    && l.metadata == r.metadata
                    && l.interface == r.interface
            case let (.special(l), .special(r)):
                return l == r
            default: return false
            }
        }

        var inputStyle: InputStyle {
            switch self {
            case .qwerty_hira:
                return .roman2kana
            case let .custard(custard):
                switch custard.input_style {
                case .direct:
                    return .direct
                case .roman2kana:
                    return .roman2kana
                }
            default:
                return .direct
            }
        }

        var language: KeyboardLanguage? {
            switch self {
            case .flick_abc, .qwerty_abc:
                return .en_US
            case .flick_hira, .qwerty_hira:
                return .ja_JP
            case let .custard(custard):
                switch custard.language {
                case .ja_JP:
                    return .ja_JP
                case .en_US:
                    return .en_US
                case .el_GR:
                    return .el_GR
                case .undefined:
                    return nil
                case .none:
                    return KeyboardLanguage.none
                }
            case .flick_numbersymbols, .qwerty_numbers, .qwerty_symbols, .special(.quick_settings), .special(.tab_bar_editor):
                return nil
            case .special:
                return KeyboardLanguage.none
            }
        }

        /// キーを並べるのではなく、専用の画面を表示するタブかどうか
        var isSpecial: Bool {
            if case .special = self { true } else { false }
        }

        /// 数字と記号を入力するタブかどうか
        var isNumberOrSymbol: Bool {
            switch self {
            case .flick_numbersymbols, .qwerty_numbers, .qwerty_symbols: true
            default: false
            }
        }

        var flickPanel: FlickPanel? {
            switch self {
            case .flick_hira: .japanese
            case .flick_abc: .english
            case .flick_numbersymbols: .numbers
            default: nil
            }
        }

        public var usesQwertyKeys: Bool {
            switch self {
            case .qwerty_hira, .qwerty_abc, .qwerty_numbers, .qwerty_symbols: true
            case let .custard(custard): custard.interface.keyStyle == .pcStyle
            case .flick_hira, .flick_abc, .flick_numbersymbols, .special: false
            }
        }

        public var replacementTarget: [ConverterBehaviorSemantics.ReplacementTarget] {
            switch self {
            case .special(.emoji):
                return [.emoji]
            default: return []
            }
        }
    }

    public enum SpecialTab: Equatable {
        case clipboard_history_tab
        case emoji
        case symbol_list
        case kaomoji
        case quick_settings
        case tab_bar_editor

        /// キーボードを開いたまま別の入力欄へ移ったときに、文字のタブへ戻すかどうか。キーボードを閉じたときは、どのパネルも戻す
        var closesOnFieldChange: Bool {
            switch self {
            case .quick_settings, .tab_bar_editor: true
            case .clipboard_history_tab, .emoji, .symbol_list, .kaomoji: false
            }
        }
    }

    public enum UserDependentTab: Equatable {
        case japanese
        case english
    }
}
