//
//  UserActionManager.swift
//  Keyboard
//
//  Created by ensan on 2021/02/06.
//  Copyright © 2021 ensan. All rights reserved.
//

import Foundation
import KeyboardExtensionUtils
import SwiftUI

/// キーボードの操作を管理するためのクラス
open class UserActionManager: @unchecked Sendable {
    public init() {}
    @MainActor open func registerAction(_ action: ActionType, variableStates: VariableStates) {}
    @MainActor open func registerActions(_ actions: [ActionType], variableStates: VariableStates) {}
    /// 長押し成立時に状態を更新してから入力する。falseならstart/repeatのどちらも実行しない。
    @MainActor open func reserveLongPressAction(_ action: LongpressActionType, taskStartDuration: Double, variableStates: VariableStates, onStart: @escaping @MainActor () -> Bool = { true }) {}
    @MainActor open func registerLongPressActionEnd(_ action: LongpressActionType) {}
    @MainActor open func setTextDocumentProxy(_ proxy: AnyTextDocumentProxy) {}
    /// 入力先を切り替える前に、未確定の入力を終える。
    @MainActor open func finishComposition() {}
    /// キーボード内の入力欄の文字列が編集された。カットや貼り付けは`UITextInputDelegate`へ通知されないので、別に伝える
    @MainActor open func notifyKeyboardTextFieldDidEdit(variableStates: VariableStates) {}
    /// 削除の取り消し。消した文字を、大文字の固定などで変えずに戻す。
    @MainActor open func undoDeletion(_ action: ActionType, variableStates: VariableStates) {}
    @MainActor open func candidatePressDidEnd() {}
    /// 削除キーを左へ滑らせたときに消せる範囲と、それが選択した文字列かどうか。範囲はカーソルに近い順に並べる。
    @MainActor open func slidingDeletionScope() -> (units: [SlidingDeletionUnit], isSelection: Bool) { ([], false) }
    /// 滑らせて選んだ、先頭から`count`個の範囲を消す。`units`を調べた後に本文が変わっていたら、何も消さない。
    @MainActor open func deleteBySliding(_ units: [SlidingDeletionUnit], count: Int, variableStates: VariableStates) {}
    @MainActor open func pasteFromHistory(_ text: String, variableStates: VariableStates) {}
    /// 貼り付けの取り消し。直前に`text`があると確かめられるときだけ消す。
    @MainActor open func undoPaste(_ text: String, contextBeforePaste: String, variableStates: VariableStates) {}
    @MainActor open func notifyComplete(_ candidate: any ResultViewItemData, variableStates: VariableStates) {}
    @MainActor open func notifyForgetCandidate(_ candidate: any ResultViewItemData, variableStates: VariableStates) {}
    @MainActor open func notifyReportWrongConversion(_ candidate: any ResultViewItemData, index: Int?, variableStates: VariableStates) async {}
    @MainActor open func prepareReportSuggestion(candidate: any ResultViewItemData, index: Int, variableStates: VariableStates) {}
    @MainActor open func reportSuggestion(_ content: ReportContent, variableStates: VariableStates) async -> Bool { false }
    @MainActor open func presentReportDetail(_ content: ReportContent, variableStates: VariableStates) {}
    @MainActor open func dismissReportDetail(variableStates: VariableStates) {}
    /// キーボードの中で設定や着せ替えを変えたあとに呼ぶ。
    @MainActor open func notifySettingsChanged() {}
    @MainActor open func notifySomethingWillChange(left: String, center: String, right: String) {}
    @MainActor open func notifySomethingDidChange(a_left: String, a_center: String, a_right: String, variableStates: VariableStates) {}

    @MainActor open func makeChangeKeyboardButtonView<Extension: ApplicationSpecificKeyboardViewExtension>(size: CGFloat) -> ChangeKeyboardButtonView<Extension> {
        ChangeKeyboardButtonView(selector: nil, size: size)
    }
}
