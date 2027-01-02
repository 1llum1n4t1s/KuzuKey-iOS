//
//  Action.swift
//  Keyboard
//
//  Created by ensan on 2020/04/11.
//  Copyright © 2020 ensan. All rights reserved.
//

import CustardKit
import Foundation
import enum KanaKanjiConverterModule.ConverterBehaviorSemantics

public enum BoolOperation: Equatable, Sendable {
    case on, off, toggle
}

public indirect enum ActionType: Equatable, Sendable {
    // テキスト関係
    case input(String, simplyInsert: Bool = false)          // テキストの入力
    /// 続けて押すと、並んだ文字を順に送る入力
    case multiTapInput([String])
    case delete(Int)            // テキストの削除
    case smoothDelete           // テキストの一括削除
    case smartDelete(ScanItem)
    /// カーソルの前の1文節を削除する
    case deleteBunsetsu
    /// 入力欄の文字をすべて削除する
    case deleteAll

    case insertMainDisplay(String)   // displayのproxyにテキストをそのまま入力する

    /// クリップボードからペーストする
    ///  - note: フルアクセスがない場合動作しない
    case paste

    // カーソル関係
    case moveCursor(Int)
    case smartMoveCursor(ScanItem)

    case setCursorBar(BoolOperation)
    case enableResizingMode
    // 変換関連
    case enter
    case changeCharacterType(ReplaceBehavior)    // 濁点、半濁点、小さい文字
    case completeCharacterForm([CharacterForm])
    case restoreComposition
    case switchKeyboardLayout
    case replaceLastCharacters([String: String])
    case hideLearningMemory
    // タブの変更
    case moveTab(TabData)
    case setTabBar(BoolOperation)
    case setUpsideComponent(UpsideComponent?)
    // キーボードを閉じる
    case dismissKeyboard
    // アプリを開く
    case openApp(String)    // アプリを開く

    // 文字検索
    case setSearchQuery(String, [ConverterBehaviorSemantics.ReplacementTarget])

    // ステート変更
    case setBoolState(String, BoolOperation)
    // case _setBoolState(String, CompiledExpression)

    // 条件分岐アクション
    case boolSwitch(CompiledExpression, trueAction: [ActionType], falseAction: [ActionType])

    // 選択アクション
    case selectCandidate(CandidateSelection)
}

public struct LongpressActionType: Equatable, Sendable {
    public static let none = LongpressActionType()

    /// 実行すべきアクションの存在をチェックする
    public var isEmpty: Bool {
        self.start.isEmpty && self.repeat.isEmpty
    }
    internal init(duration: Duration = .normal, start: [ActionType] = [], repeat: [ActionType] = []) {
        self.duration = duration
        self.start = start
        self.repeat = `repeat`
    }

    public enum Duration: Equatable, Sendable {
        case normal
        case light
    }

    public let duration: Duration
    public let start: [ActionType]
    public let `repeat`: [ActionType]
}

public extension ActionType {
    /// 開きと閉じの組。入力したあと、間に文字を打てるようにカーソルを戻す。
    private static let bracketPairs: Set<String> = [
        "「」", "｢｣", "（）", "()", "［］", "[]", "｛｝", "{}", "＜＞", "<>",
        "“”", "\"\"", "‘’", "''", "『』", "【】", "〔〕", "〈〉", "《》", "〝〟",
    ]

    /// 文字を入力したあとの、カーソルの移動。カッコの組なら間に戻す。
    static func cursorActions(afterInserting text: String) -> [Self] {
        bracketPairs.contains(text) ? [.moveCursor(-1)] : []
    }

    /// 一覧から選んだ記号を入力する操作。
    /// カッコの組は未確定にすると、ライブ変換でカーソルを戻せないので、直接入力する。
    /// 顔文字も、中の英字や記号が変換で別の字にならないように直接入力する。
    static func inputSymbol(_ symbol: String) -> [Self] {
        let cursorActions = self.cursorActions(afterInserting: symbol)
        return [.input(symbol, simplyInsert: !cursorActions.isEmpty || Kaomoji.contains(symbol))] + cursorActions
    }

    /// 直前の削除を取り消せなくする操作かどうか。
    /// 未確定の変更では`textChangedCount`が増えないことがあるので、文字やカーソルを変える操作で取り消しを捨てる。
    var invalidatesDeletionUndo: Bool {
        switch self {
        case .input, .multiTapInput, .insertMainDisplay, .paste, .delete, .changeCharacterType, .completeCharacterForm, .restoreComposition, .replaceLastCharacters, .moveCursor, .smartMoveCursor, .enter:
            true
        default:
            false
        }
    }
}
