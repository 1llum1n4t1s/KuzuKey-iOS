//
//  DisplayedTextManager.swift
//  Keyboard
//
//  Created by ensan on 2022/12/30.
//  Copyright © 2022 ensan. All rights reserved.
//

import KanaKanjiConverterModule
import SwiftUtils
import UIKit

/// UI側の入力中のテキストの更新を受け持つクラス
final public class DisplayedTextManager {
    public init(isLiveConversionEnabled: Bool) {
        self.isLiveConversionEnabled = isLiveConversionEnabled
    }
    /// `convertTarget`に対応する文字列
    private(set) public var composingText: ComposingText = .init()
    /// ライブ変換の有効化状態
    private(set) public var isLiveConversionEnabled: Bool
    /// ライブ変換結果として表示されるべきテキスト
    private(set) public var displayedLiveConversionText: String?
    /// テキストを変更するたびに増やす値
    private var textChangedCount = 0
    private var expectedEditTracker = ExpectedEditTracker()

    /// `textChangedCount`のgetter。
    public func getTextChangedCount() -> Int {
        self.textChangedCount
    }

    private var proxy: (any UITextDocumentProxy)? {
        switch preferredTextProxy {
        case .main: return displayedTextProxy
        case .ikTextField: return ikTextFieldProxy?.proxy ?? displayedTextProxy
        }
    }

    private var preferredTextProxy: AnyTextDocumentProxy.Preference = .main
    /// キーボード外のテキストを扱う`UITextDocumentProxy`
    private var displayedTextProxy: (any UITextDocumentProxy)?
    /// キーボード内テキストフィールドの`UITextDocumentProxy`
    private var ikTextFieldProxy: (id: UUID, proxy: (any UITextDocumentProxy))?

    public func setTextDocumentProxy(_ proxy: AnyTextDocumentProxy) {
        switch proxy {
        case let .mainProxy(proxy):
            self.displayedTextProxy = proxy
        case let .ikTextFieldProxy(id, proxy):
            if let proxy {
                self.ikTextFieldProxy = (id, proxy)
            } else if let (currentId, _) = ikTextFieldProxy, currentId == id {
                self.ikTextFieldProxy = nil
                self.preferredTextProxy = .main
            }
        case let .preference(preference):
            // 閉じた後に届く入力欄の通知で、入力欄がないまま本文以外を選んだ状態にしない
            self.preferredTextProxy = self.ikTextFieldProxy == nil ? .main : preference
        }
    }

    @MainActor public var documentContextAfterInput: String? {
        self.proxy?.documentContextAfterInput
    }

    @MainActor public var selectedText: String? {
        self.proxy?.selectedText
    }

    @MainActor public func documentContextBeforeInput(ignoreComposition: Bool = false) -> String? {
        if ignoreComposition {
            if let leftText = self.proxy?.documentContextBeforeInput {
                let possibleSuffix = self.displayedLiveConversionText ?? String(self.composingText.convertTargetBeforeCursor)
                if leftText.hasSuffix(possibleSuffix) {
                    return String(leftText.dropLast(possibleSuffix.count))
                } else {
                    return leftText
                }
            } else {
                return nil
            }
        } else {
            return self.proxy?.documentContextBeforeInput
        }
    }

    /// 自分でテキストを書き換えている途中かどうか
    private(set) public var isApplyingEdit = false

    @MainActor private func applyEdit<T>(_ body: () -> T) -> T {
        let wasApplyingEdit = self.isApplyingEdit
        self.isApplyingEdit = true
        defer {
            self.isApplyingEdit = wasApplyingEdit
        }
        return body()
    }

    /// 編集の対象がキーボード内の入力欄かどうか
    public var isEditingInKeyboardTextField: Bool {
        self.preferredTextProxy == .ikTextField && self.ikTextFieldProxy != nil
    }

    public func closeKeyboard() {
        self.ikTextFieldProxy = nil
        self.preferredTextProxy = .main
    }

    /// 入力を停止する
    /// - note: この関数を呼んだ後に`updateSettings`を呼ぶと良い
    @MainActor public func stopComposition() {
        debug("DisplayedTextManager.stopComposition")
        self.composingText = .init()
        self.displayedLiveConversionText = nil
    }

    /// 設定を更新する
    @MainActor public func updateSettings(isLiveConversionEnabled: Bool) {
        self.isLiveConversionEnabled = isLiveConversionEnabled
    }

    /// カーソルを何カウント分動かせばいいか計算する
    @MainActor private func getActualOffset(count: Int) -> Int {
        if count == 0 {
            return 0
        } else if count > 0 {
            if let after = self.proxy?.documentContextAfterInput {
                // 改行があって右端の場合ここに来る。
                if after.isEmpty {
                    return 1
                }
                let suf = after.prefix(count)
                return suf.utf16.count
            } else {
                return 1
            }
        } else {
            if let before = self.proxy?.documentContextBeforeInput {
                let pre = before.suffix(-count)
                return -pre.utf16.count
            } else {
                return -1
            }
        }
    }

    @MainActor
    private func recordExpectedEdit(before: ObservedTextState?, after: ObservedTextState?, label: String) {
        self.expectedEditTracker.record(before: before, after: after)
    }

    @MainActor
    private func observeExpectedEdit<T>(on proxy: (any UITextDocumentProxy)? = nil, label: String, _ body: () -> T) -> T {
        let before = self.observedTextState(for: proxy)
        let result = self.applyEdit(body)
        let after = self.observedTextState(for: proxy)
        self.recordExpectedEdit(before: before, after: after, label: label)
        return result
    }

    @MainActor
    public func insertText(_ text: String) {
        guard !text.isEmpty else {
            return
        }
        self.observeExpectedEdit(label: "insertText(\(text))") {
            self.proxy?.insertText(text)
        }
        self.textChangedCount += 1
    }

    /// In-Keyboard TextFiledが用いられていても、そちらではない方に強制的に入力を行う関数
    @MainActor public func insertMainDisplayText(_ text: String) {
        guard !text.isEmpty else {
            return
        }
        self.observeExpectedEdit(on: self.displayedTextProxy, label: "insertMainDisplayText(\(text))") {
            self.displayedTextProxy?.insertText(text)
        }
        self.textChangedCount += 1
    }

    @MainActor public func moveCursor(count: Int) {
        guard count != 0 else {
            return
        }
        let offset = self.getActualOffset(count: count)
        self.observeExpectedEdit(label: "moveCursor(\(count) -> \(offset))") {
            self.proxy?.adjustTextPosition(byCharacterOffset: offset)
        }
        self.textChangedCount += 1
    }

    @MainActor func moveCursor(utf16Offset offset: Int) {
        self.observeExpectedEdit(label: "moveCursor(utf16Offset: \(offset))") {
            self.proxy?.adjustTextPosition(byCharacterOffset: offset)
        }
        self.textChangedCount += 1
    }

    // ただ与えられた回数の削除を実行する関数
    @MainActor private func rawDeleteBackward(count: Int = 1) {
        guard count != 0 else {
            return
        }
        for _ in 0 ..< count {
            self.observeExpectedEdit(label: "deleteBackward") {
                self.proxy?.deleteBackward()
            }
        }
        self.textChangedCount += 1
    }

    // isComposingの場合、countはadjust済みであることを期待する
    // されていなかった場合は例外を投げる
    @MainActor public func deleteBackward(count: Int) {
        if count == 0 {
            return
        }
        if count < 0 {
            self.deleteForward(count: abs(count))
            return
        }
        self.rawDeleteBackward(count: count)
    }

    // ただ与えられた回数の削除を入力方向に実行する関数
    // カーソルが動かせない場合を検知するために工夫を入れている
    // TODO: iOS16以降のテキストフィールドの仕様変更で動かなくなっている。直す必要があるが、どうしようもない気がしている。
    @MainActor private func rawDeleteForward(count: Int) {
        guard count != 0 else {
            return
        }
        for _ in 0 ..< count {
            let before_b = self.proxy?.documentContextBeforeInput
            let before_a = self.proxy?.documentContextAfterInput
            self.moveCursor(count: 1)
            if before_a != self.proxy?.documentContextAfterInput || before_b != self.proxy?.documentContextBeforeInput {
                self.applyEdit {
                    self.proxy?.deleteBackward()
                }
            } else {
                return
            }
        }
        self.textChangedCount += 1
    }

    // isComposingの場合、countはadjust済みであることを期待する
    // されていなかった場合は例外を投げる
    @MainActor public func deleteForward(count: Int = 1) {
        if count == 0 {
            return
        }
        if count < 0 {
            self.deleteBackward(count: abs(count))
            return
        }
        self.rawDeleteForward(count: count)
    }

    /// 編集やカーソル移動が効いたかを確かめるための、カーソル前後の文字列
    @MainActor public func surroundingContext() -> [String?] {
        [self.proxy?.documentContextBeforeInput, self.proxy?.documentContextAfterInput]
    }

    /// 編集している入力欄の識別子。入力欄が無いときはnilが返り、Swiftのプロパティとして読むと停止する
    @MainActor var documentIdentifier: UUID? {
        let selector = #selector(getter: UITextDocumentProxy.documentIdentifier)
        guard let proxy = self.proxy, proxy.responds(to: selector) else {
            return nil
        }
        return proxy.perform(selector)?.takeUnretainedValue() as? UUID
    }

    /// カーソルの前の文字を、消した文字を確かめながら削除する。
    /// - Returns: 消した文字列。ホストが削除を受け付けなかった分は含まない。
    @MainActor public func deleteBackwardRecordingText(count: Int) -> String {
        var deletedText = ""
        for _ in 0 ..< count {
            guard let before = self.proxy?.documentContextBeforeInput, let last = before.last else {
                break
            }
            self.deleteBackward(count: 1)
            let current = self.proxy?.documentContextBeforeInput ?? ""
            guard current != before else {
                break
            }
            // 結合した絵文字は、一部だけ消えることがある
            let scalars = Array(before.unicodeScalars)
            let remaining = Array(current.unicodeScalars)
            var piece = String.UnicodeScalarView()
            if remaining.count >= scalars.count - last.unicodeScalars.count, scalars.starts(with: remaining) {
                piece.append(contentsOf: scalars[remaining.count...])
            } else {
                piece.append(contentsOf: last.unicodeScalars)
            }
            deletedText = String(piece) + deletedText
        }
        return deletedText
    }

    @MainActor public func deleteBackwardRecordingText(matching text: String) -> String {
        var deletedText = ""
        while deletedText.unicodeScalars.count < text.unicodeScalars.count {
            let piece = self.deleteBackwardRecordingText(count: 1)
            guard !piece.isEmpty else {
                break
            }
            deletedText = piece + deletedText
        }
        return deletedText
    }

    /// `composingText`を更新する
    @MainActor public func updateComposingText(composingText: ComposingText, newLiveConversionText: String?) {
        let oldDisplayedText = displayedLiveConversionText ?? self.composingText.convertTarget
        let oldCursorPosition = displayedLiveConversionText?.count ?? self.composingText.convertTargetCursorPosition
        let newDisplayedText = newLiveConversionText ?? composingText.convertTarget
        let newCursorPosition = newLiveConversionText?.count ?? composingText.convertTargetCursorPosition
        self.composingText = composingText
        self.displayedLiveConversionText = newLiveConversionText
        // アップデートのアルゴリズム
        // まず、カーソルをcomposingTextの右端に移動する
        // ついで差分を計算し、必要な分だけ削除して修正する
        // 最後にもう一度カーソルを動かす
        let commonPrefix = oldDisplayedText.commonPrefix(with: newDisplayedText)
        let delete = oldDisplayedText.count - commonPrefix.count
        let input = newDisplayedText.suffix(newDisplayedText.count - commonPrefix.count)

        self.moveCursor(count: oldDisplayedText.count - oldCursorPosition)
        self.rawDeleteBackward(count: delete)
        self.observeExpectedEdit(label: "insertComposingText(\(String(input)))") {
            self.proxy?.insertText(String(input))
        }
        self.moveCursor(count: newCursorPosition - newDisplayedText.count)
    }

    @MainActor public func replaceLiveConversionText(with text: String) {
        let count = self.textChangedCount
        self.updateComposingText(composingText: self.composingText, newLiveConversionText: text)
        self.textChangedCount = count
    }

    @MainActor public func updateComposingText(composingText: ComposingText, userMovedCount: Int, adjustedMovedCount: Int) -> Bool {
        let delta = adjustedMovedCount - userMovedCount
        self.composingText = composingText
        if delta != 0 {
            let offset = self.getActualOffset(count: delta)
            self.observeExpectedEdit(label: "userMovedCursorDelta(\(delta) -> \(offset))") {
                self.proxy?.adjustTextPosition(byCharacterOffset: offset)
            }
            return true
        }
        return false
    }

    @MainActor public func updateComposingText(composingText: ComposingText, completedPrefix: String, isSelected: Bool) {
        // (例１): [あいし|てる] (「あい」を確定)
        // (削除): [|てる]
        // (挿入): 愛[|てる]
        // (挿入): 愛[し|てる]
        // (移動): 愛[し|てる]
        //
        // (例２): [あい|してる] (「あい」を確定)
        // (削除): [|してる]
        // (挿入): 愛[|してる]
        // (挿入): 愛[|してる]
        // (移動): 愛[してる|]
        // (例３): [愛してる|] (「愛してる」をライブ変換しており、そのまま確定)
        // (何もしない)
        defer {
            self.composingText = composingText
            self.displayedLiveConversionText = nil
        }
        // 選択中の残りの読みは画面にないので、選択範囲を置き換えるときに合わせて挿入する
        if isSelected {
            self.insertText(completedPrefix + composingText.convertTarget)
            self.moveCursor(count: composingText.convertTargetCursorPosition - composingText.convertTarget.count)
            return
        }
        // 例３のケース
        if composingText.isEmpty && completedPrefix == self.displayedLiveConversionText {
            return
        }
        // 必要なだけ削除を実行する
        let count = self.displayedLiveConversionText?.count ?? self.composingText.convertTargetCursorPosition
        self.deleteBackward(count: count)
        let delta = self.composingText.convertTarget.count - composingText.convertTarget.count
        let cursorPosition = self.composingText.convertTargetCursorPosition - delta
        self.insertText(completedPrefix + String(self.composingText.convertTargetBeforeCursor.suffix(cursorPosition)))
        self.moveCursor(count: composingText.convertTargetCursorPosition - cursorPosition)
    }

    @MainActor
    public func updateComposingText(completedPrefix: String, composingText: ComposingText, newLiveConversionText: String?) {
        let oldDisplayedText = self.displayedLiveConversionText ?? self.composingText.convertTarget
        let oldCursorPosition = self.displayedLiveConversionText?.count ?? self.composingText.convertTargetCursorPosition
        let newDisplayedText = newLiveConversionText ?? composingText.convertTarget
        let newCursorPosition = newLiveConversionText?.count ?? composingText.convertTargetCursorPosition

        self.moveCursor(count: oldDisplayedText.count - oldCursorPosition)
        self.rawDeleteBackward(count: oldDisplayedText.count)
        self.insertText(completedPrefix + newDisplayedText)
        self.moveCursor(count: newCursorPosition - newDisplayedText.count)

        self.composingText = composingText
        self.displayedLiveConversionText = newLiveConversionText
    }

    @MainActor
    public func discardExpectedEditsReflected(in before: ObservedTextState) {
        self.expectedEditTracker.discardEditsReflected(in: before)
    }

    @MainActor
    public func consumeExpectedEdit(before: ObservedTextState, after: ObservedTextState) -> ExpectedEditTracker.Consumption {
        self.expectedEditTracker.consume(before: before, after: after)
    }

    @MainActor
    private func observedTextState(for proxy: (any UITextDocumentProxy)? = nil) -> ObservedTextState? {
        let proxy = proxy ?? self.proxy
        guard let proxy else {
            return nil
        }
        return .init(
            left: proxy.documentContextBeforeInput ?? "",
            center: proxy.selectedText ?? "",
            right: proxy.documentContextAfterInput ?? ""
        )
    }
}
