//
//  VariableStates.swift
//  Keyboard
//
//  Created by ensan on 2021/02/06.
//  Copyright © 2021 ensan. All rights reserved.
//

import CustardKit
import Foundation
import enum KanaKanjiConverterModule.InputStyle
import enum KanaKanjiConverterModule.KeyboardLanguage
import SwiftUI
import SwiftUIUtils
import SwiftUtils
import UIKit

/// 実行中変更され、かつViewがvariationSpace(variableStates: VariableStates)変更を検知できるべき値。
@Observable
public final class VariableStates {
    @MainActor public init(
        interfaceWidth: CGFloat? = nil,
        orientation: KeyboardOrientation? = nil,
        clipboardHistoryManagerConfig: any ClipboardHistoryManagerConfiguration,
        tabManagerConfig: any TabManagerConfiguration,
        userDefaults: UserDefaults,
        sharedUserDefaults: UserDefaults? = nil,
        layoutIdiom: KeyboardLayoutIdiom? = nil
    ) {
        self.layoutIdiom = layoutIdiom ?? .current
        self.tabManager = TabManager(config: tabManagerConfig)
        self.clipboardHistoryManager = ClipboardHistoryManager(config: clipboardHistoryManagerConfig)
        self.keyboardInternalSettingManager = KeyboardInternalSettingManager(userDefaults: userDefaults)
        self.reportSuggestionState = if let sharedUserDefaults {
            ReportSuggestionState(storageUserDefaults: sharedUserDefaults)
        } else {
            nil
        }
        self.hasNumberRow = tabManagerConfig.showsNumberRow
        if let interfaceWidth {
            self.setContainerWidth(interfaceWidth, orientation: orientation ?? .vertical)
        } else if let orientation {
            // 小さめの値を適当に入れる
            self.setContainerWidth(200, orientation: orientation)
        }
    }

    @MainActor
    public func setTabForPreview(_ tab: KeyboardTab.ExistentialTab) {
        self.tabManager.moveTab(
            to: .existential(tab),
            variableStates: self
        )
    }

    public struct BoolStates: CustardExpressionEvaluatorContext {
        public func getValue(for key: String) -> ExpressionValue? {
            if let boolValue = self[key] {
                return .bool(boolValue)
            }
            return nil
        }

        var isTextMagnifying = false
        var hasUpsideComponent = false
        public var isCapsLocked = false
        public var isShifted = false

        static let isCapsLockedKey = "isCapsLocked"
        public static let isShiftedKey = "isShifted"
        static let hasUpsideComponentKey = "is_screen_expanded"
        static let hasFullAccessKey = "has_full_access"
        // ビルトインのステートとカスタムのステートの両方を適切に扱いたい
        fileprivate var custardStates: [String: Bool] = [:]

        public func evaluateExpression(_ compiledExpression: CompiledExpression) -> Bool? {
            debug(self.custardStates)
            do {
                let condition = try CustardExpressionEvaluator(context: self).evaluate(compiledExpression: compiledExpression)
                if case let .bool(value) = condition {
                    return value
                }
                return nil
            } catch {
                debug("evaluateExpression", error)
                return nil
            }
        }

        public subscript(_ key: String) -> Bool? {
            get {
                if key == "isTextMagnifying" {
                    return self.isTextMagnifying
                } else if key == Self.hasFullAccessKey {
                    return SemiStaticStates.shared.hasFullAccess
                } else if key == Self.isCapsLockedKey {
                    return self.isCapsLocked
                } else if key == Self.isShiftedKey {
                    return self.isShifted
                } else if key == Self.hasUpsideComponentKey {
                    return self.hasUpsideComponent
                }
                return custardStates[key]
            }
            set {
                if let newValue {
                    if key == Self.hasFullAccessKey || key == Self.hasUpsideComponentKey {
                        // subscript経由ではRead Onlyにする
                        return
                    } else if key == "isTextMagnifying" {
                        self.isTextMagnifying = newValue
                    } else if key == Self.isShiftedKey {
                        self.isCapsLocked = self.isCapsLocked && !newValue
                        self.isShifted = newValue
                    } else if key == Self.isCapsLockedKey {
                        self.isShifted = self.isShifted && !newValue
                        self.isCapsLocked = newValue
                    } else {
                        custardStates[key] = newValue
                    }
                }
            }
        }
    }
    @MainActor private(set) public var inputStyle: InputStyle = .direct
    private(set) public var tabManager: TabManager
    public var keyboardInternalSettingManager: KeyboardInternalSettingManager
    public var clipboardHistoryManager: ClipboardHistoryManager

    public var keyboardLanguage: KeyboardLanguage = .ja_JP
    private(set) public var keyboardOrientation: KeyboardOrientation = .vertical
    public let layoutIdiom: KeyboardLayoutIdiom

    public var layoutContext: KeyboardLayoutContext {
        makeLayoutContext(orientation: keyboardOrientation)
    }

    private func makeLayoutContext(orientation: KeyboardOrientation) -> KeyboardLayoutContext {
        KeyboardLayoutContext(
            containerWidth: containerWidth,
            orientation: orientation,
            idiom: layoutIdiom,
            hasNumberRow: hasNumberRow
        )
    }

    /// QWERTYの文字の上に数字の段を出すかどうか。高さは配列によらず同じにするので、フリックの表示中も値を持つ。
    private(set) public var hasNumberRow = false

    /// 設定が変わったときに増える値。設定は監視できないので、設定を使う部分をこの値で作り直す。
    private(set) var settingsRevision = 0

    @MainActor public func keyboardWillAppear() {
        self.settingsDidChange()
    }

    @MainActor public func settingsDidChange() {
        self.settingsRevision += 1
        self.keyboardInternalSettingManager.reloadTabBarPreference()
        self.updateNumberRow()
        self.tabManager.updateInputStyle(variableStates: self)
    }

    @MainActor private func updateNumberRow() {
        let hasNumberRow = self.tabManager.config.showsNumberRow
        guard self.hasNumberRow != hasNumberRow else {
            return
        }
        // 変更中の大きさは今の高さを基準にしているので、変更をやめてから高さを変える
        if self.resizingState == .resizing {
            self.updateResizingState()
        }
        self.hasNumberRow = hasNumberRow
        self.setContainerWidth(self.containerWidth, orientation: self.keyboardOrientation)
    }

    /// 今のタブの入力方法が変わったときに、入力の仕方を新しい配列に合わせる。
    @MainActor func keyboardLayoutDidChange() {
        self.tabManager.updateInputStyle(variableStates: self)
    }

    @MainActor private(set) public var keyboardType: UIKeyboardType = .default
    @MainActor private(set) public var textContentType: UITextContentType?

    /// `ResultModel`の変数
    public var resultModel = ResultModel()

    // Bool値の変数はここにまとめる
    public var boolStates = BoolStates()

    // 片手モードの実行時、キーボードの幅はinterfaceSizeによって決定できる。
    private(set) public var containerWidth: CGFloat = 0
    public var interfaceSize: CGSize = .zero
    public var interfacePosition: CGPoint = .zero
    public var interfaceBottomOffset: CGFloat = 0

    /// 外部では利用しないが、`enterKeyState`の更新時に必要になる
    @MainActor private(set) public var returnKeyType: UIReturnKeyType = .default
    private(set) var enterKeyState: EnterKeyState = .return(.default)

    /// 未確定の文字を入力しているかどうか
    @MainActor var isComposing: Bool {
        if case .complete = enterKeyState { true } else { false }
    }

    public var barState: BarState = .none

    /// 設定のパネルで最後に開いた分類
    var settingsSection = KeyboardSettingsSection.input

    var magnifyingText = ""

    /// 削除キーを左へ滑らせている間だけ値を持つ
    var slidingDeletion: SlidingDeletion?

    var isSlidingCursor = false

    public var isSlidingToDelete: Bool {
        self.slidingDeletion != nil
    }

    @ObservationIgnored private(set) var pressedCandidateIDs: Set<Int> = []

    public var isPressingCandidate: Bool {
        !self.pressedCandidateIDs.isEmpty
    }

    @MainActor func candidatePressDidChange(_ isPressed: Bool, id: Int, action: UserActionManager) {
        if isPressed {
            self.pressedCandidateIDs.insert(id)
            return
        }
        Task { @MainActor in
            self.pressedCandidateIDs.remove(id)
            if !self.isPressingCandidate {
                action.candidatePressDidEnd()
            }
        }
    }

    public var upsideComponent: UpsideComponent? {
        didSet {
            switch (oldValue, upsideComponent) {
            case (.search, .search): break
            case (_, .search): self.tabManager.beginSearch()
            default: self.tabManager.endSearch()
            }
        }
    }

    @MainActor public func setHasUpsideComponent(_ value: Bool) {
        self.boolStates.hasUpsideComponent = value
    }

    /// 片手モード編集状態
    public var resizingState: ResizingState = .fullwidth

    public var maximumHeight: CGFloat = 0

    public var heightScaleFromKeyboardHeightSetting: CGFloat = 1

    /// 周囲のテキストが変化した場合にインクリメントする値。変化の検出に利用する。
    /// - note: この値がどれだけ変化するかは実装によるので、変化量は意味をなさない。
    public var textChangedCount: Int = 0

    /// キーを押すたびに増える通し番号。間にほかのキーを押したかどうかを、続けて押す操作の判定に使う。
    @ObservationIgnored var keyPressCount = 0

    public struct UndoAction: Equatable {
        public init(action: ActionType, textChangedCount: Int) {
            self.action = action
            self.textChangedCount = textChangedCount
        }

        /// 貼り付けの取り消し。`action`はボタンを並べるためのもので、実行は`undoPaste`が行う。
        public init(pastedText: String, contextBeforePaste: String, textChangedCount: Int) {
            self.action = .delete(pastedText.count)
            self.pastedText = pastedText
            self.contextBeforePaste = contextBeforePaste
            self.textChangedCount = textChangedCount
        }

        var action: ActionType
        var pastedText: String?
        var contextBeforePaste = ""
        var textChangedCount: Int
    }

    /// 直前の削除を、まだ取り消せるときの操作。貼り付けの取り消しは含まない。
    public var availableDeletionUndo: ActionType? {
        guard let undoAction, undoAction.pastedText == nil, undoAction.textChangedCount == self.textChangedCount else {
            return nil
        }
        return undoAction.action
    }

    /// 削除を取り消す操作。直前の削除から何も変わっていなければ、まとめて1回で戻せるようにつなげる。
    /// - Parameters:
    ///   - deletedText: 新しく消した文字列
    ///   - simplyInsert: 確定した文字として戻すかどうか。入力中の文字は、入力中のまま戻す。
    public func undoAction(deletedText: String, simplyInsert: Bool) -> ActionType {
        guard case let .input(previous, previousSimplyInsert) = self.availableDeletionUndo else {
            return .input(deletedText, simplyInsert: simplyInsert)
        }
        return .input(deletedText + previous, simplyInsert: simplyInsert || previousSimplyInsert)
    }

    public var undoAction: UndoAction?

    public var canRestoreComposition: Bool {
        self.availableDeletionUndo == .restoreComposition
    }

    public struct SurroundingText: Equatable, Hashable, Sendable {
        public var leftSideText: String = ""
        public var centerText: String = ""
        public var rightSideText: String = ""
    }
    private(set) public var surroundingText = SurroundingText()

    public var temporalMessage: TemporalMessage?

    public var reportSuggestionState: ReportSuggestionState?
    public var reportDetailState: ReportDetailState?

    public func setSurroundingText(leftSide: String, center: String, rightSide: String) {
        self.surroundingText.leftSideText = leftSide
        self.surroundingText.centerText = center
        self.surroundingText.rightSideText = rightSide
    }

    @MainActor public var isShowingPrimaryResults: Bool {
        self.resultModel.displayState == .results
    }

    @MainActor public func primaryResultCandidate(at index: Int) -> (any ResultViewItemData)? {
        guard self.resultModel.displayState == .results else { return nil }
        guard self.resultModel.resultData.indices.contains(index) else { return nil }
        return self.resultModel.resultData[index].candidate
    }

    @MainActor var showsClipboardHistoryInTabBar: Bool {
        self.tabManager.existentialTab() == .special(.clipboard_history_tab)
            || self.clipboardHistoryManager.config.enabled && SemiStaticStates.shared.hasFullAccess
    }

    /// 予測候補を閉じて、タブバーを出す。次に文字を入力すると、また候補を表示する。
    @MainActor func closePredictions() {
        self.resultModel.setPredictionResults([])
        self.barState = .tab
    }

    @MainActor public func setResizingMode(_ state: ResizingState) {
        let baseHeight = Design.keyboardHeight(context: layoutContext)
        switch state {
        case .fullwidth:
            let height = storedHeight(orientation: keyboardOrientation)
            interfaceSize = .init(
                width: containerWidth,
                height: (height ?? baseHeight) * heightScale(orientation: keyboardOrientation)
            )
            interfacePosition = .zero
            interfaceBottomOffset = 0

        case .onehanded:
            break

        case .resizing:
            // リサイズ開始時は、保存された値から初期状態を読み込むので変更なし
            let frame = storedFrame(orientation: keyboardOrientation)
            let height = storedHeight(orientation: keyboardOrientation)
            interfaceSize = CGSize(width: frame.width, height: (height ?? baseHeight) * heightScale(orientation: keyboardOrientation))
            interfacePosition = CGPoint(x: frame.x, y: 0)
            interfaceBottomOffset = sizeSetting.bottomOffset(orientation: sizeOrientation(keyboardOrientation))
        }

        // 以下の処理は全ケースで共通
        self.resizingState = state
        self.updateMaximumHeight()
        self.fitInterfaceForResizing()
        let orientation = sizeOrientation(keyboardOrientation)
        keyboardInternalSettingManager.update(sizeSettingKeyPath) {value in
            switch state {
            case .fullwidth:
                value.resetToFullWidth(orientation: orientation)
            case .onehanded:
                value.update(orientation: orientation) {value in
                    value.isLastOnehandedMode = true
                }
            case .resizing:
                // 大きさを変えるまでは、始める前の状態を保つ
                break
            }
        }
    }

    @MainActor public func initialize() {
        self.tabManager.initialize(variableStates: self)
    }

    /// 絵文字の検索から絵文字のパネルへ戻る前に呼ぶ。
    @MainActor func returnToTabBeforeSearch() {
        self.tabManager.returnToTabBeforeSearch(variableStates: self)
    }

    /// 検索の途中で本文へ移ったときに呼ぶ。検索用のタブではなく、パネルを開く前のタブで本文に入力できるようにする。
    @MainActor public func leaveSearch() {
        self.tabManager.leaveSearch(variableStates: self)
    }

    @MainActor public func closeKeyboard() {
        // 同じ画面が再び表示されたときに、入力できない状態から始めない
        if self.resizingState == .resizing {
            self.updateResizingState()
        }
        self.tabManager.closeKeyboard(variableStates: self)
        self.barState = .none
        self.slidingDeletion = nil
        self.isSlidingCursor = false
        self.pressedCandidateIDs = []
        self.upsideComponent = nil
        self.boolStates.isTextMagnifying = false
        self.magnifyingText = ""
        // 次の入力欄では、前の欄への取り消しと予測を使わない
        self.undoAction = nil
        self.resultModel.setPredictionResults([])
        // 変更する
        self.textChangedCount += 1
        // このタイミングでクリップボードを確認する
        self.clipboardHistoryManager.checkUpdate()
        // 保存処理を行う
        self.clipboardHistoryManager.save()
    }

    @MainActor public func setKeyboardType(_ type: UIKeyboardType?) {
        debug("setKeyboardType:", type.debugDescription)
        guard let type else {
            return
        }
        self.keyboardType = type
        switch type {
        case .default:
            return
        case .asciiCapable:
            // 半角の英数字だけを受け付ける欄なので、英語から始める
            self.setTab(.user_dependent(.english), temporary: true)
        case .numbersAndPunctuation:
            return
        case .URL:
            self.setTab(.user_dependent(.english), temporary: true)
        case .numberPad:
            self.setTab(.existential(.custard(.numberPad)), temporary: true)
        case .phonePad:
            self.setTab(.existential(.custard(.phonePad)), temporary: true)
        case .namePhonePad:
            return
        case .emailAddress:
            self.setTab(.user_dependent(.english), temporary: true)
        case .decimalPad:
            self.setTab(.existential(.custard(.decimalPad)), temporary: true)
        case .twitter:
            return
        case .webSearch:
            return
        case .asciiCapableNumberPad:
            self.setTab(.existential(.custard(.numberPad)), temporary: true)
        @unknown default:
            return
        }
    }

    /// キーボードを開いたまま別の入力欄へ移ったときに、欄の種類を反映する
    @MainActor public func moveToField(keyboardType: UIKeyboardType?) {
        // 同じ種類の欄では、手で選んだタブを保つ
        guard let keyboardType, keyboardType != self.keyboardType else {
            return
        }
        self.tabManager.moveToAnotherField(variableStates: self)
        self.setKeyboardType(keyboardType)
        self.tabManager.updateTemporalTabBeforeSearch()
    }

    @MainActor public func setTextContentType(_ type: UITextContentType?) {
        guard self.textContentType != type else {
            return
        }
        self.textContentType = type
    }

    @MainActor public func setEnterKeyState(_ state: RoughEnterKeyState) {
        switch state {
        case .return:
            self.enterKeyState = .return(returnKeyType)
        case .complete:
            self.enterKeyState = .complete
        }
    }

    @MainActor private func setTab(_ tab: KeyboardTab, temporary: Bool = false) {
        if self.canRestoreComposition {
            self.undoAction = nil
        }
        if temporary {
            self.tabManager.setTemporalTab(tab, variableStates: self)
        } else {
            self.tabManager.moveTab(to: tab, variableStates: self)
        }
    }

    @MainActor public func setTab(_ tab: TabData, temporary: Bool = false) {
        let tab = tab.tab(config: self.tabManager.config)
        self.setTab(tab, temporary: temporary)
    }

    @MainActor public func moveToLetterTab(for language: KeyboardLanguage) {
        self.setTab(.system(self.tabManager.letterTab(for: language)), temporary: self.tabManager.isTemporary)
    }

    @MainActor public func setUIReturnKeyType(type: UIReturnKeyType) {
        self.returnKeyType = type
        if case let .return(prev) = self.enterKeyState, prev != type {
            self.setEnterKeyState(.return)
        }
    }

    /// 保存した状態に合わせる。大きさの変更中なら、変更をやめて始める前の大きさに戻す。
    @MainActor public func updateResizingState() {
        guard sizeSetting.item(orientation: sizeOrientation(keyboardOrientation)).isLastOnehandedMode else {
            self.setResizingMode(.fullwidth)
            return
        }
        if resizingState == .resizing {
            self.applyStoredFrame(orientation: keyboardOrientation)
        }
        self.setResizingMode(.onehanded)
    }

    @MainActor private func applyStoredFrame(orientation: KeyboardOrientation) {
        let height = storedHeight(orientation: orientation) ?? Design.keyboardHeight(context: makeLayoutContext(orientation: orientation))
        let frame = storedFrame(orientation: orientation)
        self.interfaceSize = CGSize(width: frame.width, height: height * heightScale(orientation: orientation))
        self.interfacePosition = CGPoint(x: frame.x, y: 0)
        self.interfaceBottomOffset = sizeSetting.bottomOffset(orientation: sizeOrientation(orientation))
    }

    /// 利用者が決めた大きさを保存する。
    @MainActor func storeFrame(_ frame: KeyboardResizeFrame, isDefaultHeight: Bool, isFullWidth: Bool) {
        let orientation = sizeOrientation(keyboardOrientation)
        // 数字の段の設定を切り替えても、キーの大きさが変わらないようにする
        let size = CGSize(width: frame.size.width, height: Design.heightRemovingNumberRow(frame.size.height, context: layoutContext))
        keyboardInternalSettingManager.update(sizeSettingKeyPath) {
            $0.set(
                orientation: orientation,
                size: size,
                position: CGPoint(x: frame.x, y: 0),
                bottomOffset: frame.bottomOffset,
                isDefaultHeight: isDefaultHeight,
                isFullWidth: isFullWidth
            )
        }
    }

    @MainActor public func setInputStyle(_ style: InputStyle) {
        self.inputStyle = style
    }

    @MainActor public func setContainerWidth(_ width: CGFloat, orientation: KeyboardOrientation) {
        guard width > 0 else {
            return
        }
        let wasFloating = isFloating
        let widthChanged = containerWidth != width
        containerWidth = width
        // フローティングに切り替わったときも、その表示用に保存した状態に合わせ直す
        let resetsState = self.keyboardOrientation != orientation || wasFloating != isFloating
        if resetsState {
            self.keyboardOrientation = orientation
            self.updateResizingState()
        }
        // 変更中の大きさは今の値だけが頼りなので、高さだけが変わった通知で消さない
        if !widthChanged, resizingState == .resizing {
            return
        }
        switch self.resizingState {
        case .fullwidth:
            let height = storedHeight(orientation: orientation) ?? Design.keyboardHeight(context: makeLayoutContext(orientation: orientation))
            self.interfaceSize = CGSize(width: width, height: height * heightScale(orientation: orientation))
            self.interfaceBottomOffset = 0
        case .onehanded, .resizing:
            self.applyStoredFrame(orientation: orientation)
        }
        if self.resizingState == .resizing, widthChanged {
            self.updateMaximumHeight()
        }
        self.fitInterfaceForResizing()
    }

    /// 以前の版で保存した大きさは範囲を外れていることがあるので、大きさを変える間は範囲の中に収める。
    @MainActor private func fitInterfaceForResizing() {
        guard self.resizingState == .resizing else {
            return
        }
        let frame = KeyboardResizeBounds(
            containerWidth: containerWidth,
            defaultHeight: Design.keyboardHeight(context: layoutContext),
            maximumHeight: maximumHeight - KeyboardResizeBounds.toolbarHeight
        ).fitted(.init(size: interfaceSize, x: interfacePosition.x, bottomOffset: interfaceBottomOffset))
        self.interfaceSize = frame.size
        self.interfacePosition = CGPoint(x: frame.x, y: 0)
        self.interfaceBottomOffset = frame.bottomOffset
    }

    /// 表示に使う高さの上限を、今の大きさに合わせる。大きさを変えている間は、広げられる分とボタンの段も含める。
    @MainActor private func updateMaximumHeight() {
        let currentHeight = interfaceSize.height + interfaceBottomOffset
        guard self.resizingState == .resizing else {
            self.maximumHeight = currentHeight
            return
        }
        let screenSize = UIScreen.main.bounds.size
        self.maximumHeight = KeyboardResizeBounds.regionHeight(
            currentHeight: currentHeight,
            defaultHeight: Design.keyboardHeight(context: layoutContext),
            screenHeight: keyboardOrientation == .vertical
                ? max(screenSize.width, screenSize.height)
                : min(screenSize.width, screenSize.height)
        )
    }

    /// 幅400未満のiPadはフローティング表示とみなし、全幅とは別の大きさを保存して使う
    private var isFloating: Bool {
        layoutIdiom == .pad && containerWidth > 0 && containerWidth < 400
    }

    private var sizeSettingKeyPath: KeyPath<KeyboardInternalSettingManager, OneHandedModeSetting> {
        isFloating ? \.floatingSizeSetting : \.oneHandedModeSetting
    }

    private var sizeSetting: OneHandedModeSetting {
        keyboardInternalSettingManager[keyPath: sizeSettingKeyPath]
    }

    /// フローティング表示は画面の向きで幅が変わらないので、同じ大きさを使う
    private func sizeOrientation(_ orientation: KeyboardOrientation) -> KeyboardOrientation {
        isFloating ? .vertical : orientation
    }

    /// 以前の「高さ」の設定は、大きさを決めていない表示にだけ掛ける
    private func heightScale(orientation: KeyboardOrientation) -> CGFloat {
        sizeSetting.heightItem(orientation: sizeOrientation(orientation)).userHasOverwrittenKeyboardHeightSetting
            ? 1
            : heightScaleFromKeyboardHeightSetting
    }

    private func storedFrame(orientation: KeyboardOrientation) -> (width: CGFloat, x: CGFloat) {
        sizeSetting.frame(orientation: sizeOrientation(orientation), containerWidth: containerWidth)
    }

    private func storedHeight(orientation: KeyboardOrientation) -> CGFloat? {
        let item = sizeSetting.heightItem(orientation: sizeOrientation(orientation))
        guard item.userHasOverwrittenKeyboardHeightSetting, let height = item.height else {
            return nil
        }
        let context = makeLayoutContext(orientation: orientation)
        if item.isNeverDefaultHeight == true {
            return Design.heightAddingNumberRow(height, context: context)
        }
        // 1.0.0は、利用者が変えていなくても既定の高さを保存した
        return abs(height - Design.legacyKeyboardHeight(context: context)) < 0.5
            ? nil
            : Design.heightAddingNumberRow(height, context: context)
    }
}
