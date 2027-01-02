//
//  KeyboardActionManager.swift
//  azooKey
//
//  Created by ensan on 2020/04/10.
//  Copyright © 2020 ensan. All rights reserved.
//

import AzooKeyUtils
import Foundation
import KanaKanjiConverterModule
import enum KeyboardExtensionUtils.AnyTextDocumentProxy
import class KeyboardExtensionUtils.FullTextDeletion
import struct KeyboardExtensionUtils.HostNotificationFilter
import struct KeyboardExtensionUtils.ObservedTextState
import struct KeyboardExtensionUtils.SlidingDeletionUnit
import struct KeyboardExtensionUtils.TextChangeContext
import KeyboardViews
import SwiftUI
import SwiftUtils

/// キーボードへのアクション部門の動作を担う。
final class KeyboardActionManager: UserActionManager, @unchecked Sendable {
    override init() {}

    var inputManager = InputManager()
    private weak var delegate: KeyboardViewController?

    // 即時変数
    private var tasks: [(type: LongpressActionType, task: Task<Void, any Error>)] = []
    private var textChangeContext = TextChangeContext()
    private var hostNotificationFilter = HostNotificationFilter()
    private var pendingReportDismissTask: Task<Void, Never>?
    private var multiTapInput = MultiTapInput()
    private var isUndoingDeletion = false
    private var deleteAllProcess: (deletion: FullTextDeletion, task: Task<Void, Never>)?

    // キーボードを閉じる際に呼び出す
    // inputManagerはキーボードを閉じる際にある種の操作を行う
    @MainActor func closeKeyboard() {
        self.cancelDeleteAll()
        self.multiTapInput.reset()
        self.inputManager.closeKeyboard()
        for (_, task) in self.tasks {
            task.cancel()
        }
        self.tasks = []
        self.textChangeContext.reset()
        self.hostNotificationFilter.reset()
    }

    @MainActor func importDynamicUserDictionary(_ userDictionary: [DicdataElement]) {
        self.inputManager.importDynamicUserDictionary(userDictionary)
    }

    @MainActor  func setDelegateViewController(_ controller: KeyboardViewController) {
        self.delegate = controller
        self.inputManager.setTextDocumentProxy(.mainProxy(controller.textDocumentProxy))
    }

    @MainActor func setResultViewUpdateCallback(_ variableStates: VariableStates) {
        self.inputManager.setUpdateResult { [weak variableStates, weak self] update in
            if let variableStates {
                update(&variableStates.resultModel)
                self?.refreshUpsideComponent(for: variableStates)
            }
        }
        self.inputManager.isSlidingToDelete = { [weak variableStates] in
            variableStates?.isSlidingToDelete == true
        }
        self.inputManager.isPressingCandidate = { [weak variableStates] in
            variableStates?.isPressingCandidate == true
        }
        self.inputManager.notifyLearningResetFailure = { [weak variableStates] in
            variableStates?.temporalMessage = .failedResetLearning
        }
    }

    override func notifySettingsChanged() {
        self.reloadInputSettings()
        delegate?.reloadSettings()
    }

    /// 入力に使う設定を読み直す
    @MainActor func reloadInputSettings() {
        // 入力の途中なら、確定したときに新しい設定へ切り替わる
        if self.inputManager.composingText.isEmpty {
            self.inputManager.stopComposition()
            self.inputManager.releaseSentenceConversionIfDisabled()
        }
    }

    override func finishComposition() {
        self.inputManager.stopComposition()
    }

    override func undoDeletion(_ action: ActionType, variableStates: VariableStates) {
        self.isUndoingDeletion = true
        defer {
            self.isUndoingDeletion = false
        }
        self.registerActions([action], variableStates: variableStates)
    }

    override func candidatePressDidEnd() {
        self.inputManager.applyPostponedSentenceUpdate()
    }

    override func slidingDeletionScope() -> (units: [SlidingDeletionUnit], isSelection: Bool) {
        self.inputManager.slidingDeletionScope()
    }

    override func deleteBySliding(_ units: [SlidingDeletionUnit], count: Int, variableStates: VariableStates) {
        self.cancelDeleteAll()
        self.multiTapInput.reset()
        self.syncKeyboardLanguage(variableStates: variableStates)
        self.textEditingActionDidBegin(variableStates: variableStates)
        self.shiftStateOff(variableStates: variableStates)
        let previousUndoAction = variableStates.availableDeletionUndo
        let deleted = self.inputManager.deleteBySliding(units, count: count)
        // 何も消えなければ、直前の削除をまだ戻せる
        let undoAction = deleted.text.isEmpty ? previousUndoAction : variableStates.undoAction(deletedText: deleted.text, simplyInsert: !deleted.wasComposing)
        self.reflectActionResult(undoAction: undoAction, variableStates: variableStates)
    }

    override func pasteFromHistory(_ text: String, variableStates: VariableStates) {
        self.cancelDeleteAll()
        self.multiTapInput.reset()
        self.syncKeyboardLanguage(variableStates: variableStates)
        self.textEditingActionDidBegin(variableStates: variableStates)
        if let candidate = variableStates.resultModel.getSelectedCandidate() {
            self.notifyComplete(candidate, variableStates: variableStates)
        }
        let contextBeforePaste = self.inputManager.insertDirectly(text)
        self.shiftStateOff(variableStates: variableStates)
        self.reflectActionResult(variableStates: variableStates)
        variableStates.undoAction = .init(pastedText: text, contextBeforePaste: contextBeforePaste, textChangedCount: variableStates.textChangedCount)
    }

    override func undoPaste(_ text: String, contextBeforePaste: String, variableStates: VariableStates) {
        self.cancelDeleteAll()
        self.multiTapInput.reset()
        self.textEditingActionDidBegin(variableStates: variableStates)
        self.shiftStateOff(variableStates: variableStates)
        variableStates.undoAction = nil
        self.reflectActionResult(variableStates: variableStates)
        guard self.inputManager.composingText.isEmpty else {
            return
        }
        let deletion = FullTextDeletion(manager: self.inputManager.displayedTextManager)
        self.startDeletion(deletion) { [weak self, weak variableStates] in
            await deletion.deletePastedText(text, contextBeforePaste: contextBeforePaste)
            if let self, let variableStates, !Task.isCancelled {
                self.reflectActionResult(variableStates: variableStates)
            }
        }
    }

    /// 外部の変更のあとは、前の場所に対する取り消しと予測を使えなくする
    @MainActor private func discardStateAfterExternalChange(variableStates: VariableStates) {
        variableStates.undoAction = nil
        self.inputManager.resetPostCompositionPredictionCandidates()
    }

    override func setTextDocumentProxy(_ proxy: AnyTextDocumentProxy) {
        let wasEditingInKeyboardTextField = self.inputManager.displayedTextManager.isEditingInKeyboardTextField
        // 未確定を残したまま編集先を変えると、変えた先の文字列に対して差分編集してしまう
        if case let .preference(preference) = proxy,
           (preference == .ikTextField) != wasEditingInKeyboardTextField,
           !self.inputManager.composingText.isEmpty {
            self.inputManager.stopComposition()
        }
        self.inputManager.setTextDocumentProxy(proxy)
        if case .preference(.ikTextField) = proxy, !self.inputManager.displayedTextManager.isEditingInKeyboardTextField {
            // 入力欄へのフォーカスが、登録より先に始まった
            self.hostNotificationFilter.expectNotification(cause: .focusingKeyboardTextField)
        }
        let isEditingInKeyboardTextField = self.inputManager.displayedTextManager.isEditingInKeyboardTextField
        if wasEditingInKeyboardTextField != isEditingInKeyboardTextField {
            self.cancelDeleteAll()
            if isEditingInKeyboardTextField {
                self.hostNotificationFilter.expectNotification(cause: .focusingKeyboardTextField)
            }
            // 入力欄がなくなって編集先が変わった場合は、まだ未確定が残っている
            if !self.inputManager.composingText.isEmpty {
                self.inputManager.stopComposition()
            }
            self.inputManager.resetPostCompositionPredictionCandidates()
            self.delegate?.editingTargetDidChange(isEditingInKeyboardTextField: isEditingInKeyboardTextField)
        }
    }

    override func makeChangeKeyboardButtonView<Extension: ApplicationSpecificKeyboardViewExtension>(size: CGFloat) -> ChangeKeyboardButtonView<Extension> {
        delegate?.makeChangeKeyboardButtonView(size: size) ?? ChangeKeyboardButtonView(selector: nil, size: size)
    }

    /// 変換を確定した場合に呼ばれる。
    /// - Parameters:
    ///   - candidate: 確定された候補。
    ///   - variableStates: 状態。
    override func notifyComplete(_ candidate: any ResultViewItemData, variableStates: VariableStates) {
        self.complete(candidate, movesCursor: true, variableStates: variableStates)
    }

    @MainActor private func complete(_ candidate: any ResultViewItemData, movesCursor: Bool, variableStates: VariableStates) {
        self.cancelDeleteAll()
        // 確定した後の本文に、確定する前の削除の取り消しを使わない
        variableStates.undoAction = nil
        self.multiTapInput.reset()
        if let candidate = candidate as? Candidate {
            self.inputManager.complete(candidate: candidate)
            if movesCursor {
                self.registerActions(self.inputManager.cursorActions(afterCompleting: candidate), variableStates: variableStates)
            }
        } else if let candidate = candidate as? ReplacementCandidate {
            self.inputManager.replaceLastCharacters(table: [candidate.target: candidate.replace], inputStyle: .direct)
            variableStates.keyboardInternalSettingManager.update(\.tabCharacterPreference) { item in
                switch candidate.targetType {
                case .emoji:
                    item.setPreference(base: candidate.base, replace: candidate.replace, for: .system(.emoji))
                }
            }
        } else if let candidate = candidate as? PostCompositionPredictionCandidate {
            self.inputManager.input(text: candidate.text, simpleInsert: true, inputStyle: .direct)
            if !candidate.isTerminal {
                self.inputManager.postCompositionPredictionCandidateSelected(candidate: candidate)
            } else {
                self.inputManager.resetPostCompositionPredictionCandidates()
            }
        } else if candidate is EmojiTabShortcutCandidate {
            // 入力を削除して絵文字タブに移動する
            self.inputManager.deleteBackward(convertTargetCount: self.inputManager.composingText.convertTargetCursorPosition)
            self.inputManager.stopComposition()
            self.setTextDocumentProxy(.preference(.main))
            self.registerActions([.setUpsideComponent(nil), .moveTab(.system(.emoji_tab))], variableStates: variableStates)
        } else {
            debug("notifyComplete: 確定できません")
        }
        // 左右の文字列
        let (left, center, right) = self.inputManager.getSurroundingText()
        // MARK: Replacementの更新をする
        let target = variableStates.tabManager.existentialTab().replacementTarget
        if !target.isEmpty {
            self.inputManager.updateTextReplacementCandidates(left: left, center: center, right: right, target: target)
        }
        // エンターキーの状態の更新
        variableStates.setEnterKeyState(self.inputManager.getEnterKeyState())
        variableStates.textChangedCount = self.inputManager.getTextChangedCount()
    }

    override func notifyForgetCandidate(_ candidate: any ResultViewItemData, variableStates: VariableStates) {
        if let candidate = candidate as? Candidate {
            self.inputManager.forgetMemory(candidate)
            variableStates.temporalMessage = .doneForgetCandidate
        }
    }

    @MainActor override func notifyReportWrongConversion(_ candidate: any ResultViewItemData, index: Int?, variableStates: VariableStates) async {
        await handleReportWrongConversion(candidate, index: index, variableStates: variableStates)
    }

    @MainActor override func prepareReportSuggestion(candidate: any ResultViewItemData, index: Int, variableStates: VariableStates) {
        handlePrepareReportSuggestion(candidate: candidate, index: index, variableStates: variableStates)
    }

    @MainActor override func reportSuggestion(_ content: ReportContent, variableStates: VariableStates) async -> Bool {
        await handleReportSuggestion(content, variableStates: variableStates)
    }

    @MainActor override func presentReportDetail(_ content: ReportContent, variableStates: VariableStates) {
        handlePresentReportDetail(content, variableStates: variableStates)
    }

    @MainActor override func dismissReportDetail(variableStates: VariableStates) {
        handleDismissReportDetail(variableStates: variableStates)
    }

    private func showResultView(variableStates: VariableStates) {
        variableStates.barState = .none
    }

    @MainActor
    private func textEditingActionDidBegin(variableStates: VariableStates) {
        self.showResultView(variableStates: variableStates)
        self.dismissReportInterfacesIfNeeded(variableStates: variableStates)
    }

    @MainActor private func shiftStateOff(variableStates: VariableStates) {
        variableStates.boolStates[VariableStates.BoolStates.isShiftedKey] = false
    }

    @MainActor private func doAction(_ action: ActionType, requireSetResult: Bool = true, variableStates: VariableStates) {
        debug("doAction", action)
        var undoAction: ActionType?
        if action.invalidatesDeletionUndo {
            variableStates.undoAction = nil
        }
        switch action {
        case let .input(text, simpleInsert):
            self.textEditingActionDidBegin(variableStates: variableStates)
            let input: String
            // 「.com」のような決まった文字列や、取り消しで戻す文字列はそのまま入力する
            if text.count == 1, !simpleInsert, !self.isUndoingDeletion, (variableStates.boolStates.isCapsLocked || variableStates.boolStates.isShifted) && [.en_US, .el_GR].contains(variableStates.keyboardLanguage) {
                input = text.uppercased()
            } else {
                input = text
            }

            if let candidate = variableStates.resultModel.getSelectedCandidate() {
                if let candidate = candidate as? Candidate,
                   requireSetResult,
                   self.inputManager.completeAndStartNewComposition(candidate: candidate, with: input, simpleInsert: simpleInsert, inputStyle: variableStates.inputStyle) {
                    let (left, center, right) = self.inputManager.getSurroundingText()
                    let target = variableStates.tabManager.existentialTab().replacementTarget
                    if !target.isEmpty {
                        self.inputManager.updateTextReplacementCandidates(left: left, center: center, right: right, target: target)
                    }
                    variableStates.setEnterKeyState(self.inputManager.getEnterKeyState())
                } else {
                    self.notifyComplete(candidate, variableStates: variableStates)
                    self.inputManager.input(text: input, requireSetResult: requireSetResult, simpleInsert: simpleInsert, inputStyle: variableStates.inputStyle)
                }
            } else {
                self.inputManager.input(text: input, requireSetResult: requireSetResult, simpleInsert: simpleInsert, inputStyle: variableStates.inputStyle)
            }
            self.shiftStateOff(variableStates: variableStates)
        case let .multiTapInput(key):
            self.inputMultiTap(key, requireSetResult: requireSetResult, variableStates: variableStates)
            return
        case let .insertMainDisplay(text):
            self.hostNotificationFilter.expectNotification(cause: .insertingIntoHost)
            self.inputManager.insertMainDisplayText(text)
            self.shiftStateOff(variableStates: variableStates)
        case let .delete(count):
            self.textEditingActionDidBegin(variableStates: variableStates)
            self.shiftStateOff(variableStates: variableStates)
            self.inputManager.deleteBackward(convertTargetCount: count, requireSetResult: requireSetResult)
        case .smoothDelete:
            KeyboardFeedback<AzooKeyKeyboardViewExtension>.smoothDelete()
            self.textEditingActionDidBegin(variableStates: variableStates)
            self.shiftStateOff(variableStates: variableStates)
            let deletedText = self.inputManager.smoothDelete(requireSetResult: requireSetResult)
            if !deletedText.isEmpty {
                undoAction = .input(deletedText, simplyInsert: true)
            }
        case let .smartDelete(item):
            self.textEditingActionDidBegin(variableStates: variableStates)
            self.shiftStateOff(variableStates: variableStates)
            let deletedText: String
            switch item.direction {
            case .forward:
                deletedText = self.inputManager.smoothDeleteForward(to: item.targets.map {Character($0)}, requireSetResult: requireSetResult)
            case .backward:
                deletedText = self.inputManager.smoothDelete(to: item.targets.map {Character($0)}, requireSetResult: requireSetResult)
            }
            if !deletedText.isEmpty {
                undoAction = .input(deletedText, simplyInsert: true)
            }
        case .deleteBunsetsu:
            KeyboardFeedback<AzooKeyKeyboardViewExtension>.smoothDelete()
            self.textEditingActionDidBegin(variableStates: variableStates)
            self.shiftStateOff(variableStates: variableStates)
            let displayedTextManager = self.inputManager.displayedTextManager
            let context = displayedTextManager.surroundingContext()
            let deleted = self.inputManager.deleteBunsetsu(requireSetResult: requireSetResult)
            if !deleted.text.isEmpty {
                undoAction = variableStates.undoAction(deletedText: deleted.text, simplyInsert: !deleted.wasComposing)
            } else if context == displayedTextManager.surroundingContext() {
                // 何も消えなければ、直前の削除をまだ戻せる
                undoAction = variableStates.availableDeletionUndo
            }
        case .deleteAll:
            KeyboardFeedback<AzooKeyKeyboardViewExtension>.smoothDelete()
            self.textEditingActionDidBegin(variableStates: variableStates)
            self.shiftStateOff(variableStates: variableStates)
            self.deleteAll(variableStates: variableStates)
            return
        case .paste:
            // ペーストではシフトを解除しない
            if SemiStaticStates.shared.hasFullAccess {
                self.inputManager.paste()
            }

        case let .moveCursor(count):
            // カーソル移動ではシフトを解除しない
            self.inputManager.moveCursor(count: count, requireSetResult: requireSetResult)

        case let .smartMoveCursor(item):
            switch item.direction {
            case .forward:
                self.inputManager.smartMoveCursorForward(to: item.targets.map {Character($0)}, requireSetResult: requireSetResult)
            case .backward:
                self.inputManager.smartMoveCursorBackward(to: item.targets.map {Character($0)}, requireSetResult: requireSetResult)
            }

        case let .setCursorBar(operation):
            self.dismissReportInterfacesIfNeeded(variableStates: variableStates)
            let (left, center, right) = self.inputManager.getSurroundingText()
            variableStates.setSurroundingText(leftSide: left, center: center, rightSide: right)
            switch operation {
            case .on:
                variableStates.barState = .cursor
            case .off:
                variableStates.barState = .none
            case .toggle:
                if variableStates.barState == .cursor {
                    variableStates.barState = .none
                } else {
                    variableStates.barState = .cursor
                }
            }

        case .enter:
            self.textEditingActionDidBegin(variableStates: variableStates)
            self.shiftStateOff(variableStates: variableStates)
            if let candidate = variableStates.resultModel.getSelectedCandidate() {
                self.notifyComplete(candidate, variableStates: variableStates)
            } else {
                let actions = self.inputManager.enter(requireSetResult: requireSetResult)
                self.registerActions(actions, variableStates: variableStates)
            }
        case .completeCharacterForm(let forms):
            // カーソルの前に入力中の文字がないときは、確定するものがない
            let candidate = self.inputManager.getCandidate(for: forms)
            guard !candidate.text.isEmpty else {
                break
            }
            self.textEditingActionDidBegin(variableStates: variableStates)
            self.shiftStateOff(variableStates: variableStates)
            let canRestore = self.inputManager.prepareRestoration(completing: candidate)
            self.complete(candidate, movesCursor: false, variableStates: variableStates)
            if canRestore {
                undoAction = .restoreComposition
            }

        case .restoreComposition:
            self.textEditingActionDidBegin(variableStates: variableStates)
            self.shiftStateOff(variableStates: variableStates)
            self.inputManager.restoreComposition()

        case let .changeCharacterType(behavior):
            self.textEditingActionDidBegin(variableStates: variableStates)
            self.shiftStateOff(variableStates: variableStates)
            self.inputManager.changeCharacter(behavior: behavior, requireSetResult: requireSetResult, inputStyle: variableStates.inputStyle)

        case let .replaceLastCharacters(table):
            self.textEditingActionDidBegin(variableStates: variableStates)
            self.shiftStateOff(variableStates: variableStates)
            self.inputManager.replaceLastCharacters(table: table, requireSetResult: requireSetResult, inputStyle: variableStates.inputStyle)

        case let .selectCandidate(selection):
            variableStates.resultModel.setSelectionRequest(selection)
        case let .moveTab(type):
            // タブ移動ではシフトを解除しない
            self.dismissReportInterfacesIfNeeded(variableStates: variableStates)
            self.inputManager.displayPendingInput()
            variableStates.setTab(type)
            // 同じキーで続けて入力する場合も、移動先の言語で入力する
            self.syncKeyboardLanguage(variableStates: variableStates)

        case .switchKeyboardLayout:
            let target: LanguageLayout = variableStates.tabManager.existentialTab().usesQwertyKeys ? .flick : .qwerty
            let language = variableStates.keyboardLanguage
            KeyboardLayoutSwitch.switchLayouts(to: target, isEnglish: language == .en_US)
            self.notifySettingsChanged()
            self.dismissReportInterfacesIfNeeded(variableStates: variableStates)
            self.inputManager.displayPendingInput()
            variableStates.moveToLetterTab(for: language)
            self.syncKeyboardLanguage(variableStates: variableStates)

        case let .setUpsideComponent(type):
            self.applyUpsideComponent(type, variableStates: variableStates)

        case let .setTabBar(operation):
            self.dismissReportInterfacesIfNeeded(variableStates: variableStates)
            switch operation {
            case .on:
                variableStates.barState = .tab
            case .off:
                variableStates.barState = .none
            case .toggle:
                if variableStates.barState == .tab {
                    variableStates.barState = .none
                } else {
                    variableStates.barState = .tab
                }
            }

        case .enableResizingMode:
            variableStates.setResizingMode(.resizing)
            // 検索欄などを残すと、横向きで画面からはみ出す
            self.applyUpsideComponent(nil, variableStates: variableStates)

        case .hideLearningMemory:
            self.hideLearningMemory()

        case .dismissKeyboard:
            self.delegate?.dismissKeyboard()

        case let .openApp(scheme):
            delegate?.openApp(scheme: scheme)

        case let .setBoolState(key, operation):
            switch operation {
            case .on:
                variableStates.boolStates[key] = true
            case .off:
                variableStates.boolStates[key] = false
            case .toggle:
                variableStates.boolStates[key]?.toggle()
            }
        case let .boolSwitch(compiledExpression, trueAction, falseAction):
            if let condition = variableStates.boolStates.evaluateExpression(compiledExpression) {
                if condition {
                    self.registerActions(trueAction, variableStates: variableStates)
                } else {
                    self.registerActions(falseAction, variableStates: variableStates)
                }
            }
        case let .setSearchQuery(query, target):
            let results = self.inputManager.getSearchResult(query: query, target: target)
            variableStates.resultModel.setSearchResults(results)
            self.refreshUpsideComponent(for: variableStates)
        }

        if requireSetResult {
            self.reflectActionResult(undoAction: undoAction, variableStates: variableStates)
        }
    }

    /// 入力欄の文字をすべて削除する。選択しているときは、選択した文字だけを削除する。
    @MainActor private func deleteAll(variableStates: VariableStates) {
        if let selectedText = self.inputManager.deleteSelectedText() {
            let undoAction = selectedText.isEmpty ? nil : variableStates.undoAction(deletedText: selectedText, simplyInsert: true)
            self.reflectActionResult(undoAction: undoAction, variableStates: variableStates)
            return
        }
        // 入力中の文字も、確定した文字と一緒に消す
        if !self.inputManager.composingText.isEmpty {
            self.inputManager.stopComposition()
        }
        self.reflectActionResult(variableStates: variableStates)
        if !(self.inputManager.displayedTextManager.documentContextAfterInput ?? "").isEmpty {
            // これからカーソルが動くので、前からの取り消しは使えない
            variableStates.undoAction = nil
        }
        var previousUndoAction = variableStates.availableDeletionUndo
        let deletion = FullTextDeletion(manager: self.inputManager.displayedTextManager)
        self.startDeletion(deletion) { [weak self, weak variableStates] in
            await deletion.run { hasMoved in
                // 前からの取り消しは、カーソルが動いていないときだけ引き継ぐ
                if hasMoved {
                    previousUndoAction = nil
                }
                guard let self, let variableStates else {
                    return
                }
                variableStates.undoAction = nil
                self.reflectActionResult(undoAction: previousUndoAction, variableStates: variableStates)
            } didDelete: { deletedText in
                guard let self, let variableStates else {
                    return
                }
                guard !deletedText.isEmpty else {
                    variableStates.undoAction = nil
                    self.reflectActionResult(undoAction: previousUndoAction, variableStates: variableStates)
                    return
                }
                let previousText = if case let .input(text, _) = previousUndoAction { text } else { "" }
                self.reflectActionResult(undoAction: .input(deletedText + previousText, simplyInsert: true), variableStates: variableStates)
            }
        }
    }

    @MainActor private func startDeletion(_ deletion: FullTextDeletion, operation: @escaping @MainActor () async -> Void) {
        let task = Task { @MainActor [weak self] in
            await operation()
            if self?.deleteAllProcess?.deletion === deletion {
                self?.deleteAllProcess = nil
            }
        }
        self.deleteAllProcess = (deletion, task)
    }

    /// 続きの削除を、次の操作や別の入力欄へ持ち越さない
    @MainActor private func cancelDeleteAll() {
        self.deleteAllProcess?.task.cancel()
        self.deleteAllProcess = nil
    }

    /// 同じキーを続けて押したときは、直前の文字を次の文字に置き換える
    @MainActor private func inputMultiTap(_ key: [String], requireSetResult: Bool, variableStates: VariableStates) {
        var multiTapInput = self.multiTapInput
        let step = multiTapInput.advance(
            key,
            isUppercase: variableStates.keyboardLanguage == .en_US && (variableStates.boolStates.isCapsLocked || variableStates.boolStates.isShifted),
            textChangedCount: variableStates.textChangedCount,
            canReplace: {
                // 自動で確定した文字は、本文を書き換えてしまうので置き換えない
                !self.inputManager.isSelected && self.inputManager.composingText.convertTargetBeforeCursor.hasSuffix($0)
            }
        )
        switch step {
        case let .insert(text):
            self.doAction(.input(text), requireSetResult: requireSetResult, variableStates: variableStates)
        case let .replace(text):
            self.textEditingActionDidBegin(variableStates: variableStates)
            self.inputManager.deleteBackward(convertTargetCount: 1, requireSetResult: false)
            self.inputManager.input(text: text, requireSetResult: requireSetResult, inputStyle: variableStates.inputStyle)
            if requireSetResult {
                self.reflectActionResult(variableStates: variableStates)
            }
        }
        multiTapInput.didApply(textChangedCount: variableStates.textChangedCount)
        // 選択中の候補の確定などで途中に消されることがあるので、最後に入れる
        self.multiTapInput = multiTapInput
    }

    /// VariableStateに操作の結果を反映する
    @MainActor private func reflectActionResult(undoAction: ActionType? = nil, variableStates: VariableStates) {
        // 左右の文字列
        let (left, center, right) = self.inputManager.getSurroundingText()
        variableStates.setSurroundingText(leftSide: left, center: center, rightSide: right)
        // 文字列の変更を適用
        variableStates.textChangedCount = self.inputManager.getTextChangedCount()
        // 必要に応じて予測変換をリセット
        self.inputManager.resetPostCompositionPredictionCandidatesIfNecessary(textChangedCount: variableStates.textChangedCount)

        if let undoAction {
            variableStates.undoAction = .init(action: undoAction, textChangedCount: variableStates.textChangedCount)
        }
        // MARK: 言語を更新する
        self.syncKeyboardLanguage(variableStates: variableStates)
        // MARK: Replacementの更新をする
        if !variableStates.tabManager.existentialTab().replacementTarget.isEmpty {
            self.inputManager.updateTextReplacementCandidates(left: left, center: center, right: right, target: variableStates.tabManager.existentialTab().replacementTarget)
        }
        // エンターキーの状態。Replacementの更新で候補の選択が外れることがあるので、最後に決める
        variableStates.setEnterKeyState(
            variableStates.resultModel.getSelectedCandidate() == nil ? self.inputManager.getEnterKeyState() : .complete
        )
    }

    @MainActor
    private func refreshUpsideComponent(for variableStates: VariableStates) {
        let current = variableStates.upsideComponent
        let hasSupplementary = variableStates.resultModel.hasSupplementaryCandidates

        var nextComponent = current
        if hasSupplementary {
            if current == nil || current == .supplementaryCandidates {
                nextComponent = .supplementaryCandidates
            }
        } else if current == .supplementaryCandidates {
            nextComponent = nil
        }

        if nextComponent != current {
            self.applyUpsideComponent(nextComponent, variableStates: variableStates)
        } else {
            variableStates.setHasUpsideComponent(variableStates.upsideComponent != nil)
        }
    }

    @MainActor
    func applyUpsideComponent(_ component: UpsideComponent?, variableStates: VariableStates) {
        if variableStates.upsideComponent == component {
            variableStates.setHasUpsideComponent(variableStates.upsideComponent != nil)
            return
        }

        self.delegate?.prepareScreenHeight(for: component)
        // 入力欄が登録される前に通知が届くこともある
        if case .search = component {
            self.hostNotificationFilter.expectNotification(cause: .focusingKeyboardTextField)
        }

        DispatchQueue.main.async { [weak variableStates, weak self] in
            guard let variableStates else {
                return
            }
            if component == nil {
                variableStates.reportSuggestionState?.clearTimestamp()
                self?.pendingReportDismissTask?.cancel()
                self?.pendingReportDismissTask = nil
            } else if case .reportSuggestion = component {
                self?.pendingReportDismissTask?.cancel()
                self?.pendingReportDismissTask = nil
            }
            variableStates.upsideComponent = component
            variableStates.setHasUpsideComponent(variableStates.upsideComponent != nil)
            self?.delegate?.updateScreenHeight()
        }
    }

    /// 押した場合に行われる。
    /// - Parameters:
    ///   - action: 行われた動作。
    override func registerAction(_ action: ActionType, variableStates: VariableStates) {
        self.registerActions([action], variableStates: variableStates)
    }

    /// キーボードを開き直したときなど、操作を通らずにタブが変わった場合も、今のタブの言語で入力する
    @MainActor private func syncKeyboardLanguage(variableStates: VariableStates) {
        self.inputManager.setKeyboardLanguage(
            variableStates.keyboardLanguage,
            usesQwertyKeys: variableStates.tabManager.existentialTab().usesQwertyKeys
        )
    }

    private enum ActionTriggerStyle {
        /// 集約対象ではない
        case irrelevant
        /// 集約を強制的に止める
        case separator
        /// 集約できるアクション
        case maybe
    }

    private func actionTriggerStyle(_ action: ActionType) -> ActionTriggerStyle {
        switch action {
        case .input, .multiTapInput, .delete, .changeCharacterType, .smoothDelete, .smartDelete, .deleteBunsetsu, .deleteAll, .moveCursor, .replaceLastCharacters, .smartMoveCursor:
            .maybe
        case .enter:
            .separator
        default:
            .irrelevant
        }
    }

    /// actionの塊を実行する
    ///  - parameters:
    ///    - actionBlock: アクションの一連の列。1つのブロックの中には任意個の集約対象のアクションと集約対象でないアクションが含まれ、先頭にのみ集約できないアクションが出現できる
    @MainActor private func runActionBlock(actionBlock: some BidirectionalCollection<ActionType>, variableStates: VariableStates) {
        // setResult可能な最後の
        if let lastIndex = actionBlock.lastIndex(where: { actionTriggerStyle($0) != .irrelevant }) {
            for (i, action) in zip(actionBlock.indices, actionBlock) {
                if i == lastIndex {
                    self.doAction(action, requireSetResult: true, variableStates: variableStates)
                } else {
                    self.doAction(action, requireSetResult: false, variableStates: variableStates)
                }
            }
        } else {
            for action in actionBlock {
                self.doAction(action, variableStates: variableStates)
            }
        }
    }

    /// 複数のアクションを実行する
    /// - note: アクションを実行する前に最適化を施すことでパフォーマンスを向上させる
    ///  サポートされている最適化
    /// - `setResult`を一度のみ実施する
    override func registerActions(_ actions: [ActionType], variableStates: VariableStates) {
        // カーソルの移動の通知からは空のまま呼ばれ、検索欄の文字が消えると検索の更新が呼ばれる
        let isUserOperation = actions.contains {
            if case .setSearchQuery = $0 { false } else { true }
        }
        if isUserOperation {
            self.cancelDeleteAll()
        }
        self.syncKeyboardLanguage(variableStates: variableStates)
        if case .multiTapInput? = actions.first {
            self.doAction(actions[0], variableStates: variableStates)
            return
        }
        if self.multiTapInput.finish(before: actions, textChangedCount: variableStates.textChangedCount) {
            return
        }
        var actions = actions[...]
        while let firstIndex = actions.firstIndex(where: { actionTriggerStyle($0) == .separator }) {
            self.runActionBlock(actionBlock: actions[..<firstIndex], variableStates: variableStates)
            self.doAction(actions[firstIndex], variableStates: variableStates)
            actions = actions[(firstIndex + 1)...]
        }
        self.runActionBlock(actionBlock: actions, variableStates: variableStates)
    }

    @MainActor
    private func dismissReportInterfacesIfNeeded(variableStates: VariableStates) {
        if case .reportSuggestion = variableStates.upsideComponent, let reportSuggestionState = variableStates.reportSuggestionState {
            let minimumDisplayInterval: TimeInterval = 3  // 3秒
            let presentedAt = reportSuggestionState.presentedAt ?? Date()
            let elapsed = Date().timeIntervalSince(presentedAt)
            if elapsed >= minimumDisplayInterval {
                self.performReportDismiss(variableStates: variableStates)
            } else {
                pendingReportDismissTask?.cancel()
                pendingReportDismissTask = Task { @MainActor [weak self, weak variableStates] in
                    // 3秒程度表示しておく
                    try? await Task.sleep(for: .seconds(3))
                    guard let self, let variableStates else {
                        return
                    }
                    self.performReportDismiss(variableStates: variableStates)
                }
            }
        } else {
            pendingReportDismissTask?.cancel()
            pendingReportDismissTask = nil
            if variableStates.reportDetailState != nil {
                variableStates.reportDetailState = nil
            }
        }
    }

    @MainActor
    private func performReportDismiss(variableStates: VariableStates) {
        pendingReportDismissTask?.cancel()
        pendingReportDismissTask = nil
        self.applyUpsideComponent(nil, variableStates: variableStates)
        if variableStates.reportDetailState != nil {
            variableStates.reportDetailState = nil
        }
    }

    @MainActor
    /// 長押しを予約する関数。
    /// - Parameters:
    ///   - action: 長押しで起こる動作のタイプ。
    override func reserveLongPressAction(_ action: LongpressActionType, taskStartDuration: Double, variableStates: VariableStates, onStart: @escaping @MainActor () -> Bool = { true }) {
        if tasks.contains(where: {$0.type == action}) {
            return
        }
        let nanoseconds = UInt64(taskStartDuration * 1_000_000_000)
        let task = Task { @MainActor in
            try await Task.sleep(nanoseconds: nanoseconds)
            // 状態の確定と最初の入力の間に別のTaskやtouch-upを挟まない。
            guard !Task.isCancelled, onStart() else {
                return
            }
            action.start.first?.feedback(variableStates: variableStates, extension: AzooKeyKeyboardViewExtension.self)
            self.registerActions(action.start, variableStates: variableStates)
            while !Task.isCancelled, !action.repeat.isEmpty {
                action.repeat.first?.feedback(variableStates: variableStates, extension: AzooKeyKeyboardViewExtension.self)
                self.registerActions(action.repeat, variableStates: variableStates)
                try await Task.sleep(nanoseconds: 0_100_000_000)
            }
        }
        self.tasks.append((type: action, task: task))
    }

    /// 長押しを終了する関数。継続的な動作、例えば連続的な文字削除を行っていたタイマーを停止する。
    /// - Parameters:
    ///   - action: どの動作を終了するか判定するために用いる。
    override func registerLongPressActionEnd(_ action: LongpressActionType) {
        tasks = tasks.compactMap {task in
            if task.type == action {
                task.task.cancel()
                return nil
            }
            return task
        }
    }

    /// 何かが変化する前に状態の保存を行う関数。
    override func notifySomethingWillChange(left: String, center: String, right: String) {
        let before = ObservedTextState(left: left, center: center, right: right)
        if #available(iOS 27.0, *) {
            if self.textChangeContext.willChange(before: before) {
                self.inputManager.displayedTextManager.discardExpectedEditsReflected(in: before)
            }
        } else {
            // iOS 26以前は、内部編集の途中状態も従来のtempTextDataと同様に保持する。
            self.textChangeContext.willChange(before: before, replacingExpectedEditContext: false)
        }
    }
    // MARK: iOS16以降
    /*
     |はカーソル位置。二つある場合は選択範囲
     ---------------------
     |abc              :nil/nil/abc
     ---------------------
     abc|def           :abc/nil/def
     ---------------------
     abc|def|ghi       :abc/def/ghi
     ---------------------
     abc|              :abc/nil/nil
     ---------------------
     abc|              :abc/nil/nil  // MARK: ここが以前と違う。以前はこの場合afterInputにEmptyが来ていたが、nilになっている。

     ---------------------
     :\n/nil/def
     |def
     ---------------------
     abc|              :abc/nil/nil  // MARK: ここが以前と違う。以前はこの場合afterInputにEmptyが来ていたが、nilになっている。
     def
     ---------------------
     abc
     |def              :abc\n/nil/def  // MARK: ここが以前と違う。以前はこの場合afterInputにEmptyが来ていたが、\nabcになっている。
     ---------------------
     a|bc
     d|ef              :a/bc \n d/ef
     ---------------------
     */

    // MARK: iOS15以前でleft/center/rightとして得られる情報は以下の通り
    /*
     |はカーソル位置。二つある場合は選択範囲
     ---------------------
     |abc              :nil/nil/abc
     ---------------------
     abc|def           :abc/nil/def
     ---------------------
     abc|def|ghi       :abc/def/ghi
     ---------------------
     abc|              :abc/nil/nil
     ---------------------
     abc|              :abc/nil/empty

     ---------------------
     :\n/nil/def
     |def
     ---------------------
     abc|              :abc/nil/empty
     def
     ---------------------
     abc
     |def              :\n/nil/def
     ---------------------
     a|bc
     d|ef              :a/bc \n d/ef
     ---------------------
     */

    /// 通知の元
    private enum ChangeSource: Equatable {
        /// キーボード内の入力欄
        case keyboardTextField
        /// ホストの本文
        case host(isNewDocument: Bool)
    }

    /// ホスト側の変更の通知
    /// - Returns: 本文の通知として扱ったかどうか。検索欄を開いたことなどが原因の通知なら`false`
    @MainActor func notifyHostTextDidChange(left: String, center: String, right: String, isNewDocument: Bool, variableStates: VariableStates) -> Bool {
        if variableStates.upsideComponent != nil,
           self.hostNotificationFilter.shouldIgnore(before: self.textChangeContext.before, after: .init(left: left, center: center, right: right), isNewDocument: isNewDocument) {
            self.textChangeContext.reset()
            return false
        }
        self.handleTextDidChange(a_left: left, a_center: center, a_right: right, source: .host(isNewDocument: isNewDocument), variableStates: variableStates)
        // 検索中は候補バーが無いので、本文へ移ったら検索を終える
        if case .search = variableStates.upsideComponent, !self.inputManager.displayedTextManager.isEditingInKeyboardTextField {
            variableStates.leaveSearch()
            self.syncKeyboardLanguage(variableStates: variableStates)
            self.applyUpsideComponent(nil, variableStates: variableStates)
        }
        return true
    }

    override func notifySomethingDidChange(a_left: String, a_center: String, a_right: String, variableStates: VariableStates) {
        self.handleTextDidChange(a_left: a_left, a_center: a_center, a_right: a_right, source: .keyboardTextField, variableStates: variableStates)
    }

    override func notifyKeyboardTextFieldDidEdit(variableStates: VariableStates) {
        self.stopCompositionIfEditedExternally(variableStates: variableStates)
        variableStates.setEnterKeyState(self.inputManager.getEnterKeyState())
    }

    /// 検索欄が、自分の入力ではなく外部の操作（カット・貼り付けなど）で変わったとき、未確定と再変換を終える
    @MainActor private func stopCompositionIfEditedExternally(variableStates: VariableStates) {
        let displayedTextManager = self.inputManager.displayedTextManager
        guard displayedTextManager.isEditingInKeyboardTextField,
              !displayedTextManager.isApplyingEdit else {
            return
        }
        if !self.inputManager.composingText.isEmpty {
            self.inputManager.stopComposition()
        }
        variableStates.textChangedCount += 1
        self.discardStateAfterExternalChange(variableStates: variableStates)
    }

    /// 何かが変化した後に状態を比較し、どのような変化が起こったのか判断する関数。
    @MainActor private func handleTextDidChange(a_left: String, a_center: String, a_right: String, source: ChangeSource, variableStates: VariableStates) {
        let isNewDocument = source == .host(isNewDocument: true)
        // 検索欄の未確定を終えると、検索欄の通知が先に処理されて消えることがある
        let contextBefore = self.textChangeContext.before
        if isNewDocument {
            self.cancelDeleteAll()
            // 前の入力欄への取り消し・予測・未確定は使えない
            self.setTextDocumentProxy(.preference(.main))
            self.discardStateAfterExternalChange(variableStates: variableStates)
            let composingText = self.inputManager.composingText
            let liveConversionText = self.inputManager.displayedTextManager.displayedLiveConversionText
            let displayedLeft = liveConversionText ?? String(composingText.convertTargetBeforeCursor)
            let displayedRight = liveConversionText == nil ? String(composingText.convertTarget.dropFirst(composingText.convertTargetBeforeCursor.count)) : ""
            if !composingText.isEmpty, !a_left.hasSuffix(displayedLeft) || !a_right.hasPrefix(displayedRight) {
                self.inputManager.stopComposition()
            }
        }
        defer {
            variableStates.setSurroundingText(leftSide: a_left, center: a_center, rightSide: a_right)
            // エンターキーの状態の更新
            variableStates.setEnterKeyState(self.inputManager.getEnterKeyState())
            // Replacementの更新
            if !variableStates.tabManager.existentialTab().replacementTarget.isEmpty {
                self.inputManager.updateTextReplacementCandidates(left: a_left, center: a_center, right: a_right, target: variableStates.tabManager.existentialTab().replacementTarget)
            }
        }
        self.syncKeyboardLanguage(variableStates: variableStates)
        // 前のデータが保存されていない場合は操作しない
        guard let before = contextBefore else {
            debug("notifySomethingDidChange: Could not find a before-change context")
            if source != .keyboardTextField {
                self.setTextDocumentProxy(.preference(.main))
            }
            return
        }
        let (tempLeft, b_center, b_right) = (before.left, before.center, before.right)
        let expectedEditConsumption = self.inputManager.consumeExpectedEdit(
            beforeLeft: tempLeft,
            beforeCenter: b_center,
            beforeRight: b_right,
            afterLeft: a_left,
            afterCenter: a_center,
            afterRight: a_right
        )
        let displayedTextManager = self.inputManager.displayedTextManager
        switch expectedEditConsumption {
        case .matched(let hasMoreEdits):
            // 入力して消した記録は、変化のない通知とも一致する。本文を操作した通知なので、検索欄からは戻る
            if source != .keyboardTextField, before == .init(left: a_left, center: a_center, right: a_right) {
                self.setTextDocumentProxy(.preference(.main))
            }
            self.textChangeContext.didConsumeExpectedEdit(
                after: .init(left: a_left, center: a_center, right: a_right),
                hasMoreEdits: hasMoreEdits
            )
            return
        case .noMatch:
            // 全部を消している途中は、カーソルの移動や、手前の文字列が見えたことでも通知が届く
            if let deletion = self.deleteAllProcess?.deletion, !isNewDocument,
               (source == .keyboardTextField) == displayedTextManager.isEditingInKeyboardTextField,
               deletion.explainsChange(center: a_center, right: a_right) {
                self.textChangeContext.reset()
                return
            }
        }

        // 終了時に変更前のコンテキストをクリアする
        defer {
            self.textChangeContext.reset()
        }

        // 自分の編集でなければ利用者が本文を操作したので、検索欄から本文へ戻る。
        // 戻ると検索欄の未確定が終わるので、再変換より先に行う
        if source != .keyboardTextField {
            self.setTextDocumentProxy(.preference(.main))
        }

        // iOS16以降左側の文字列の設計が変わったので、adjustする
        let a_left = self.inputManager.adjustLeftString(a_left)
        let b_left = self.inputManager.adjustLeftString(tempLeft)

        let hasSomethingChanged = a_left != b_left || a_center != b_center || a_right != b_right
        if hasSomethingChanged {
            dismissReportInterfacesIfNeeded(variableStates: variableStates)
        }
        let a_wholeText = a_left + a_center + a_right
        // ライブ変換を行っていて入力中の場合、まずは確定してから話を進める
        if !self.inputManager.composingText.isEmpty && !self.inputManager.isSelected && self.inputManager.liveConversionManager.enabled && hasSomethingChanged {
            debug("in live conversion, user did change something: \((a_left, a_center, a_right)) \((b_left, b_center, b_right))")
            if a_wholeText.isEmpty {
                debug("it seems that the action is submission. just ignore it.")
                // 何もしない方が良い
                self.inputManager.stopComposition()
                self.discardStateAfterExternalChange(variableStates: variableStates)
                return
            }
            // ホスト側の位置がすでに変わっているので、ここで変換し直すと違う場所を編集してしまう
            _ = self.inputManager.enter(shouldModifyDisplayedText: false, requireSetResult: false)
        }

        // この場合はユーザによる操作であると考えられる
        debug("user operation happend: \((a_left, a_center, a_right)), \((b_left, b_center, b_right))")

        let b_wholeText = b_left + b_center + b_right
        let isWholeTextChanged = a_wholeText != b_wholeText
        let wasSelected = !b_center.isEmpty
        let isSelected = !a_center.isEmpty

        if isSelected {
            debug("user operation id: 0", a_center)
            // 検索フィールドなどでは再変換を抑制する
            let lengthLimit: Int = switch variableStates.keyboardType {
            case .default, .twitter:
                switch variableStates.returnKeyType {
                case .emergencyCall:
                    0
                case .search, .google, .yahoo, .route:
                    5
                default:
                    100
                }
            case .decimalPad, .URL, .asciiCapableNumberPad, .emailAddress, .phonePad, .namePhonePad, .alphabet, .numbersAndPunctuation, .numberPad, .asciiCapable:
                0
            case .webSearch:
                5
            @unknown default:
                50
            }
            self.inputManager.userSelectedText(text: a_center, lengthLimit: lengthLimit)
            // 取り消しは直前のカーソル位置に対する操作なので、選択した文字列を置き換えてしまう
            variableStates.undoAction = nil
            // barStateの更新
            variableStates.barState = .none
            return
        }

        // 全体としてテキストが変化せず、選択範囲が存在している場合→新たに選択した、または選択範囲を変更した
        if !isWholeTextChanged {
            // 全体としてテキストが変化せず、選択範囲が無くなっている場合→選択を解除した
            if wasSelected && !isSelected {
                self.inputManager.userDeselectedText()
                variableStates.undoAction = nil
                debug("user operation id: 1")
                return
            }

            // 全体としてテキストが変化せず、選択範囲は前後ともになく、左側(右側)の文字列だけが変わっていた場合→カーソルを移動した
            if !wasSelected && !isSelected && b_left != a_left {
                debug("user operation id: 2", b_left, a_left)
                let offset = a_left.count - b_left.count
                let actions = self.inputManager.userMovedCursor(count: offset)
                self.registerActions(actions, variableStates: variableStates)
                // カーソルが動いているのでtextChangedCountを増やす
                variableStates.textChangedCount += 1
                self.discardStateAfterExternalChange(variableStates: variableStates)
                return
            }

            // 前後の文字列が同じ別の入力欄へ移った場合
            if isNewDocument, !self.inputManager.composingText.isEmpty {
                self.inputManager.stopComposition()
                return
            }
            // ただタップしただけ、などの場合ここにくる事がある。
            debug("user operation id: 3")

            return
        }
        // 以降isWholeTextChangedは常にtrue
        // 全体としてテキストが変化しており、前は左は改行コードになっていて選択範囲が存在し、かつ前の選択範囲と後の全体が一致する場合→行全体の選択が解除された
        // 行全体を選択している場合は改行コードが含まれる。

        defer {
            variableStates.textChangedCount += 1
            // 予測変換と取り消しはテキストが変化したら解除する
            self.discardStateAfterExternalChange(variableStates: variableStates)
        }

        if b_left == "\n" && b_center == a_wholeText {
            debug("user operation id: 5")
            self.inputManager.userDeselectedText()
            return
        }

        // 全体としてテキストが変化しており、左右の文字列を合わせたものが不変である場合→カットしたのではないか？
        if b_left + b_right == a_left + a_right {
            debug("user operation id: 6")
            self.inputManager.userCutText(text: b_center)
            return
        }

        // 全体としてテキストが変化しており、右側の文字列が不変であった場合→Undoしたと推測できる
        if b_left.hasPrefix(a_left) && b_right == a_right {
            debug("user operation id: 7")
            self.inputManager.stopComposition()
            return
        }

        if b_right == a_right {
            debug("user operation id: 8")
            self.inputManager.stopComposition()
            return
        }

        if a_left == "\n" && b_left.isEmpty && a_right == b_right {
            debug("user operation id: 9")
            self.inputManager.stopComposition()
            return
        }

        // 上記のどれにも引っかからず、なおかつテキスト全体が変更された場合→ユーザがカーソルをジャンプした
        debug("user operation id: 10, \((a_left, a_center, a_right)), \((b_left, b_center, b_right))")
        let actions = self.inputManager.userJumpedCursor()
        self.registerActions(actions, variableStates: variableStates)
    }

    private func hideLearningMemory() {
        // TODO: Provide up-to-date implementation
    }
}
