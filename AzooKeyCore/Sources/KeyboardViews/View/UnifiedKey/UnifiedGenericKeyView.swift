import CustardKit
import Foundation
import KeyboardThemes
import SwiftUI

// Unified press lifecycle to support both Flick and Linear interactions (scaffolding)
private struct PressLifecycle: Sendable {
    enum Mode {
        case none
        case flick
        case linear
    }
    enum State: Equatable, Sendable {
        case idle
        case started(Date)
        case longPressed
        // Flick-specific
        case flickOneSuggested(FlickDirection, Date)
        case longFlicked(FlickDirection)
        // Linear-specific
        case linearVariations(selection: Int?)
        /// 削除キーを左へ滑らせている。`threshold`は1段目が始まる距離。
        case slidingDeletion(threshold: CGFloat, pressedAt: Date)
        case slidingCursor(CursorSlide)

        var isActive: Bool {
            switch self {
            case .idle: false
            default: true
            }
        }
    }

    // Double-press tracker (restored to original QwertyKeyView state machine semantics)
    struct DoublePressTracker: Sendable {
        enum State {
            case inactive
            case firstPressStarted
            case firstPressCompleted
            case secondPressStarted
            case secondPressCompleted
        }
        /// 1回目を離してから2回目を押すまでと、1回ごとに押している時間の上限。普通の速さの連打を2回押しとして受け付け、長押しとは重ねない。
        private static let maximumInterval: TimeInterval = 0.35
        private static let maximumPressDuration: TimeInterval = 0.4
        private var state: State = .inactive
        private(set) var updateDate: Date = Date()
        private var pressCount = 0
        var secondPressCompleted: Bool {
            state == .secondPressCompleted
        }
        /// - Parameter pressCount: すべてのキーを通した、押下の通し番号。間にほかのキーを押したときは、2回目とみなさない。
        mutating func update(touchDownDate: Date, pressCount: Int) {
            switch state {
            case .inactive, .firstPressStarted, .secondPressStarted:
                state = .firstPressStarted
            case .firstPressCompleted:
                if touchDownDate.timeIntervalSince(updateDate) > Self.maximumInterval || pressCount != self.pressCount + 1 {
                    state = .firstPressStarted
                } else {
                    state = .secondPressStarted
                }
            case .secondPressCompleted:
                state = .firstPressStarted
            }
            updateDate = touchDownDate
            self.pressCount = pressCount
        }
        mutating func update(touchUpDate: Date) {
            switch state {
            case .inactive, .firstPressCompleted, .secondPressCompleted:
                state = .inactive
            case .firstPressStarted:
                state = if touchUpDate.timeIntervalSince(updateDate) > Self.maximumPressDuration {
                    .inactive
                } else {
                    .firstPressCompleted
                }
            case .secondPressStarted:
                state = if touchUpDate.timeIntervalSince(updateDate) > Self.maximumPressDuration {
                    .inactive
                } else {
                    .secondPressCompleted
                }
            }
            updateDate = touchUpDate
        }
        /// 2回目として扱わなかった押下を、次の1回目として数え直す
        mutating func restartFromSecondPress() {
            if state == .secondPressCompleted {
                state = .firstPressCompleted
            }
        }
        mutating func reset() {
            state = .inactive
            updateDate = Date()
        }
    }

    var mode: Mode = .none
    var state: State = .idle

    // Common scheduling
    var longPressTask: Task<Void, Never>?
    // Flick scheduling
    var flickAllSuggestTask: Task<Void, Never>?
    var flickSuggestDismissTask: Task<Void, Never>?

    // Pointers
    var flickStartLocation: CGPoint?
    var doublePress = DoublePressTracker()
    /// 1回目を離した直後に、次の押下で行うはずだった操作。間にほかのキーを打つと変わるので、2回押しと見分けられる。
    var pressActionsAfterFirstPress: [ActionType] = []
    /// このキーが予約した長押し。離す時点では状態が変わり得るので、予約した値で終了する。
    var reservedLongPress: LongpressActionType?
    enum Outcome: Sendable, Equatable {
        case linearVariation
        case action
        case allFlickSuggest
    }
    var lockedOutcome: Outcome?

    mutating func reset(cancelTasks: Bool = true, preserveDoublePress: Bool = false) {
        if cancelTasks {
            longPressTask?.cancel()
            longPressTask = nil

            flickAllSuggestTask?.cancel()
            flickAllSuggestTask = nil

            flickSuggestDismissTask?.cancel()
            flickSuggestDismissTask = nil
        }
        state = .idle
        mode = .none
        flickStartLocation = nil
        lockedOutcome = nil

        if !preserveDoublePress {
            doublePress.reset()
        }
    }
}

@MainActor
public struct UnifiedGenericKeyView<Extension: ApplicationSpecificKeyboardViewExtension>: View {
    private let model: any UnifiedKeyModelProtocol<Extension>
    private let tabDesign: TabDependentDesign
    private let size: CGSize
    private let hitRect: CGRect?
    /// キーの並びの中での上端の位置
    private let minY: CGFloat
    /// キーの並びの中での右端の位置
    private let maxX: CGFloat
    @Binding private var isSuggesting: Bool
    /// 削除キーを左へ滑らせているかどうか
    @Binding private var isSliding: Bool
    /// 滑らせている間に出す溝の幅と、上へ折れた部分の長さ
    private let trackWidth: CGFloat
    private let trackRise: CGFloat
    /// つまみが左と上へ動いた距離。シフトノブのように、どちらか一方にだけ動かす。
    @State private var slidingTranslation: CGSize = .zero
    // サジェストの種類（View側の表示用）
    @State private var flickSuggestType: FlickSuggestType?
    @State private var qwertySuggestType: QwertySuggestType?

    @Environment(VariableStates.self) private var variableStates
    @Environment(Extension.Theme.self) private var theme
    @Environment(\.userActionManager) private var action

    public init(model: any UnifiedKeyModelProtocol<Extension>, tabDesign: TabDependentDesign, size: CGSize, isSuggesting: Binding<Bool>, hitRect: CGRect? = nil, minY: CGFloat = .infinity, maxX: CGFloat = 0, isSliding: Binding<Bool> = .constant(false), trackWidth: CGFloat = 0, trackRise: CGFloat = 0) {
        self.model = model
        self.tabDesign = tabDesign
        self.size = size
        self.hitRect = hitRect
        self.minY = minY
        self.maxX = maxX
        self._isSuggesting = isSuggesting
        self._isSliding = isSliding
        self.trackWidth = trackWidth
        self.trackRise = trackRise
    }

    // Unified lifecycle state
    @State private var lifecycle = PressLifecycle()

    private var longpressDuration: TimeInterval {
        switch self.model.longPressActions(variableStates: variableStates).duration {
        case .light: 0.125
        case .normal: 0.400
        }
    }

    private func longpressDuration(_ action: LongpressActionType) -> TimeInterval {
        switch action.duration {
        case .light: 0.125
        case .normal: 0.400
        }
    }

    private func flickMap() -> [FlickDirection: UnifiedVariation] { model.getFlickVariationMap(variableStates: variableStates) }

    private func variation(for direction: FlickDirection) -> UnifiedVariation? { flickMap()[direction] }

    private func linearVariations() -> (arr: [QwertyVariationsModel.VariationElement], direction: VariationsViewDirection) { model.getLinearVariations(variableStates: variableStates) }

    private func commitFlickLongPress() {
        guard case .started = lifecycle.state else { return }
        if slidesToDelete {
            beginSlidingDeletion(threshold: model.flickSensitivity(to: .left), pressedAt: .distantPast)
            return
        }
        lifecycle.longPressTask = nil
        lifecycle.state = .longPressed
        guard lifecycle.lockedOutcome == nil else { return }
        lifecycle.flickAllSuggestTask?.cancel()
        if let outcome = decideLongPressOutcome() {
            lifecycle.lockedOutcome = outcome
            switch outcome {
            case .linearVariation:
                let (arr, _) = linearVariations()
                if !arr.isEmpty {
                    qwertySuggestType = .variation(selection: nil)
                    isSuggesting = true
                    lifecycle.state = .linearVariations(selection: nil)
                }
            case .action:
                break
            case .allFlickSuggest:
                if !flickMap().isEmpty {
                    qwertySuggestType = nil
                    flickSuggestType = .all
                    isSuggesting = true
                }
            }
        }
    }

    private func reserveFlickLongPress(for direction: FlickDirection) {
        guard let variation = variation(for: direction) else {
            return
        }
        let duration = longpressDuration(variation.longPressActions)
        lifecycle.longPressTask?.cancel()
        lifecycle.longPressTask = nil
        lifecycle.reservedLongPress = variation.longPressActions
        action.reserveLongPressAction(
            variation.longPressActions,
            taskStartDuration: duration,
            variableStates: variableStates,
            onStart: {
                guard case let .flickOneSuggested(currentDirection, _) = lifecycle.state,
                      currentDirection == direction else {
                    return false
                }
                lifecycle.state = .longFlicked(direction)
                return true
            }
        )
    }

    private func endReservedLongPress() {
        guard let reserved = lifecycle.reservedLongPress else {
            return
        }
        lifecycle.reservedLongPress = nil
        action.registerLongPressActionEnd(reserved)
    }

    // Fixed policy: decide long-press outcome with priority
    private func decideLongPressOutcome() -> PressLifecycle.Outcome? {
        if model.hasLinearVariations(variableStates: variableStates) {
            return .linearVariation
        } else if model.hasLongPressAction(variableStates: variableStates) {
            return .action
        } else if model.hasFlickVariations(variableStates: variableStates) {
            return .allFlickSuggest
        } else {
            return nil
        }
    }

    // MARK: Sliding deletion
    /// 削除キーは、離すまで消す範囲を選べるようにする
    private var slidesToDelete: Bool {
        variation(for: .left)?.pressActions == [.deleteBunsetsu]
    }

    private func beginSlidingDeletion(threshold: CGFloat, pressedAt: Date) {
        self.lifecycle.longPressTask?.cancel()
        self.lifecycle.longPressTask = nil
        self.lifecycle.flickAllSuggestTask?.cancel()
        self.endReservedLongPress()
        self.qwertySuggestType = nil
        self.flickSuggestType = nil
        // 目盛りを、ほかのキーより手前に出す
        self.isSuggesting = true
        self.lifecycle.state = .slidingDeletion(threshold: threshold, pressedAt: pressedAt)
        let scope = self.action.slidingDeletionScope()
        var deletion = SlidingDeletion(units: scope.units, isSelection: scope.isSelection)
        if minY < trackRise {
            deletion.trailingInset = size.width + 16
        }
        self.variableStates.slidingDeletion = deletion
        KeyboardFeedback<Extension>.prepareSlideTick()
        self.isSliding = true
    }

    private func beginSlidingDeletion(from start: CGPoint, to location: CGPoint, pressedAt: Date) {
        let sensitivity = self.model.flickSensitivity(to: .left)
        // 斜めに動かしても、左へのフリックが成立した時点で1段目に入れる
        let threshold = start.direction(to: location) == .left ? min(sensitivity, start.x - location.x) : sensitivity
        self.beginSlidingDeletion(threshold: threshold, pressedAt: pressedAt)
        self.updateSlidingDeletion(from: start, to: location)
    }

    private func updateSlidingDeletion(from start: CGPoint, to location: CGPoint) {
        guard case let .slidingDeletion(threshold, pressedAt) = lifecycle.state, var deletion = variableStates.slidingDeletion else {
            return
        }
        let offset = start.x - location.x
        let isRising = start.direction(to: location) == .top
        self.slidingTranslation = isRising ? CGSize(width: 0, height: start.y - location.y) : CGSize(width: offset, height: 0)
        let previous = (deletion.selectedUnits.count, deletion.deletesAll)
        let deletesAll = isRising && start.distance(to: location) > self.model.flickSensitivity(to: .top)
        deletion.deletesAll = deletesAll
        deletion.steps = deletesAll ? 0 : SlidingDeletion.steps(offset: offset, threshold: threshold, elapsed: Date().timeIntervalSince(pressedAt))
        guard deletion != variableStates.slidingDeletion else {
            return
        }
        variableStates.slidingDeletion = deletion
        if (deletion.selectedUnits.count, deletion.deletesAll) != previous {
            KeyboardFeedback<Extension>.slideTick()
        }
    }

    private func commitSlidingDeletion() {
        let current = variableStates.slidingDeletion
        // 滑らせている間にキーボードが閉じて値が消えていても、キーの表示は元に戻す
        self.endSlidingDeletion()
        guard let deletion = current else {
            return
        }
        if deletion.deletesAll, !deletion.isSelection || deletion.units.isEmpty {
            self.action.registerActions(variation(for: .top)?.pressActions ?? [], variableStates: variableStates)
            return
        }
        let count = deletion.selectedUnits.count
        guard deletion.steps > 0 || count > 0 else {
            // 選んでから右へ戻したときは、何も消さない
            if !deletion.hasAdvanced {
                self.action.registerActions(self.model.pressActions(variableStates: variableStates), variableStates: variableStates)
            }
            return
        }
        if deletion.units.isEmpty {
            // 行の先頭などで前の文字列が見えないときも、1文字の削除は試す。離すまでに見えるようになったら、消さない。
            if self.action.slidingDeletionScope().units.isEmpty {
                self.action.registerActions([.deleteBunsetsu], variableStates: variableStates)
            }
        } else {
            KeyboardFeedback<Extension>.smoothDelete()
            self.action.deleteBySliding(deletion.units, count: count, variableStates: variableStates)
        }
    }

    private func endSlidingDeletion() {
        self.variableStates.slidingDeletion = nil
        self.isSliding = false
        self.slidingTranslation = .zero
    }

    // MARK: Sliding cursor
    private var slidesCursorFromTouch: Bool {
        Extension.SettingProvider.usesSlideCursorMode && model.pressActions(variableStates: variableStates) == [.setCursorBar(.toggle)]
    }

    private func beginSlidingCursor() {
        self.lifecycle.longPressTask?.cancel()
        self.lifecycle.longPressTask = nil
        self.lifecycle.flickAllSuggestTask?.cancel()
        self.endReservedLongPress()
        self.qwertySuggestType = nil
        self.flickSuggestType = nil
        self.isSuggesting = false
        self.lifecycle.state = .slidingCursor(CursorSlide(text: variableStates.surroundingText))
        self.variableStates.isSlidingCursor = true
        KeyboardFeedback<Extension>.prepareSlideTick()
    }

    private func beginSlidingCursorByLongPress() -> Bool {
        guard model.longPressActions(variableStates: variableStates).start == [.setCursorBar(.toggle)] else {
            return false
        }
        KeyboardFeedback<Extension>.tabOrOtherKey()
        beginSlidingCursor()
        return true
    }

    private func updateSlidingCursor(to location: CGPoint) {
        guard variableStates.isSlidingCursor, case var .slidingCursor(slide) = lifecycle.state else {
            return
        }
        let count = slide.advance(to: location.x)
        slide.move(count, action: action, variableStates: variableStates, extension: Extension.self)
        if case .slidingCursor = lifecycle.state {
            lifecycle.state = .slidingCursor(slide)
        }
    }

    private func slidingCursorTextDidChange() {
        guard case var .slidingCursor(slide) = lifecycle.state else {
            return
        }
        if slide.crossesLine(to: variableStates.surroundingText) {
            KeyboardFeedback<Extension>.slideTick()
        }
        lifecycle.state = .slidingCursor(slide)
    }

    private func beginPress(at date: Date) {
        self.variableStates.keyPressCount += 1
        self.lifecycle.doublePress.update(touchDownDate: date, pressCount: variableStates.keyPressCount)
    }

    /// 押して離したときの操作。続けて2回押したときの操作があるキーでは、2回目をそれに替える。
    private func commitPress() {
        self.lifecycle.doublePress.update(touchUpDate: Date())
        let pressActions = self.model.pressActions(variableStates: variableStates)
        let doublePressActions = self.model.doublePressActions(variableStates: variableStates)
        if !doublePressActions.isEmpty, lifecycle.doublePress.secondPressCompleted, lifecycle.pressActionsAfterFirstPress == pressActions {
            self.action.registerActions(doublePressActions, variableStates: variableStates)
            self.lifecycle.doublePress.reset()
            return
        }
        self.action.registerActions(pressActions, variableStates: variableStates)
        if doublePressActions.isEmpty {
            self.lifecycle.doublePress.reset()
        } else {
            self.lifecycle.doublePress.restartFromSecondPress()
            self.lifecycle.pressActionsAfterFirstPress = self.model.pressActions(variableStates: variableStates)
        }
    }

    // MARK: FourWay (Flick) gesture
    private var flickGesture: KeyPressHandlers {
        KeyPressHandlers(
            onChanged: { value in
                // Enable only when flick variations exist
                guard !self.flickMap().isEmpty else { return }
                if lifecycle.mode == .none {
                    lifecycle.mode = .flick
                }
                let startLocation = self.lifecycle.flickStartLocation ?? value.startLocation
                let d = startLocation.direction(to: value.location)
                switch lifecycle.state {
                case .idle:
                    // 開始時にタスク/状態を整理
                    self.lifecycle.lockedOutcome = nil
                    self.lifecycle.flickSuggestDismissTask?.cancel()
                    self.lifecycle.flickAllSuggestTask?.cancel()
                    self.flickSuggestType = nil
                    self.isSuggesting = false
                    // Flickでも必要に応じて単押しバブルを表示する
                    if self.model.showsTapBubble(variableStates: variableStates) {
                        self.qwertySuggestType = .normal
                        self.isSuggesting = true
                    } else {
                        self.qwertySuggestType = nil
                    }

                    let now = Date()
                    self.lifecycle.state = .started(now)
                    self.beginPress(at: now)
                    self.lifecycle.flickStartLocation = value.startLocation
                    // フィードバック/長押し予約
                    self.model.feedback(variableStates: variableStates)
                    if slidesCursorFromTouch {
                        beginSlidingCursor()
                        updateSlidingCursor(to: value.location)
                        return
                    }
                    self.lifecycle.longPressTask?.cancel()
                    self.lifecycle.longPressTask = nil
                    if self.decideLongPressOutcome() == .action {
                        let longpressActions = self.model.longPressActions(variableStates: variableStates)
                        self.lifecycle.reservedLongPress = longpressActions
                        self.action.reserveLongPressAction(longpressActions, taskStartDuration: self.longpressDuration, variableStates: variableStates, onStart: {
                            guard case .started = lifecycle.state else {
                                return false
                            }
                            if beginSlidingCursorByLongPress() {
                                return false
                            }
                            self.commitFlickLongPress()
                            return true
                        })
                    } else {
                        self.lifecycle.longPressTask = Task { @MainActor in
                            do {
                                try await Task.sleep(nanoseconds: UInt64(self.longpressDuration * 1_000_000_000))
                            } catch {
                                return
                            }
                            guard !Task.isCancelled else {
                                return
                            }
                            self.commitFlickLongPress()
                        }
                    }
                    // 全サジェスト（一定時間後、ポリシーが allFlickSuggest の場合のみ）
                    self.lifecycle.flickAllSuggestTask?.cancel()
                    let task = Task { @MainActor in
                        try? await Task.sleep(nanoseconds: 500_000_000)
                        if !Task.isCancelled,
                           case .started = lifecycle.state,
                           self.decideLongPressOutcome() == .allFlickSuggest {
                            withAnimation(.easeIn(duration: 0.1)) {
                                // Flickサジェスト表示へ移行するため小バブルを閉じる
                                self.qwertySuggestType = nil
                                self.flickSuggestType = .all
                                self.isSuggesting = true
                            }
                        }
                    }
                    self.lifecycle.flickAllSuggestTask = task
                case let .started(pressedAt):
                    if self.model.isFlickAble(to: d, variableStates: variableStates), startLocation.distance(to: value.location) > self.model.flickSensitivity(to: d) {
                        if slidesToDelete {
                            beginSlidingDeletion(from: startLocation, to: value.location, pressedAt: pressedAt)
                            return
                        }
                        self.lifecycle.longPressTask?.cancel()
                        self.lifecycle.longPressTask = nil
                        // 一方向サジェスト表示に切り替えるため小バブルを閉じる
                        self.qwertySuggestType = nil
                        self.flickSuggestType = .flick(d)
                        self.isSuggesting = true
                        self.lifecycle.state = .flickOneSuggested(d, Date())
                        self.lifecycle.flickSuggestDismissTask?.cancel()
                        self.endReservedLongPress()
                        self.lifecycle.flickAllSuggestTask?.cancel()
                        reserveFlickLongPress(for: d)
                    }
                case let .flickOneSuggested(prevDirection, _):
                    if self.model.isFlickAble(to: d, variableStates: variableStates) {
                        let distance = startLocation.distance(to: value.location)
                        if distance > self.model.flickSensitivity(to: d) {
                            // Update suggest only if actually changed or not same
                            if case .flick(let current) = self.flickSuggestType, current == d {
                                // same, skip
                            } else {
                                // 一方向サジェスト時は小バブルを閉じる
                                self.qwertySuggestType = nil
                                self.flickSuggestType = .flick(d)
                                self.isSuggesting = true
                            }
                            // Reflect latest direction into state and marker
                            if d != prevDirection {
                                // end previous direction's reserved longpress
                                self.endReservedLongPress()
                                self.lifecycle.state = .flickOneSuggested(d, Date())
                                // reserve for new direction
                                reserveFlickLongPress(for: d)
                            }
                        }
                    }
                case let .longFlicked(direction):
                    if d != direction && self.model.isFlickAble(to: d, variableStates: variableStates) {
                        let distance = startLocation.distance(to: value.location)
                        if distance > self.model.flickSensitivity(to: d) {
                            if case .flick(let current) = self.flickSuggestType, current == d {
                                // same
                            } else {
                                self.flickSuggestType = .flick(d)
                            }
                            // end previous longpress and start new one
                            self.endReservedLongPress()
                            self.lifecycle.state = .flickOneSuggested(d, Date())
                            reserveFlickLongPress(for: d)
                        }
                    }
                case .longPressed:
                    // When long-press (all suggestions) is showing, and the finger moves sufficiently
                    // to a flickable direction, transition to one-direction suggest like original FlickKeyView.
                    if self.lifecycle.lockedOutcome == .allFlickSuggest,
                       self.model.isFlickAble(to: d, variableStates: variableStates),
                       startLocation.distance(to: value.location) > self.model.flickSensitivity(to: d),
                       !self.flickMap().isEmpty {
                        if case .flick = self.flickSuggestType {} else {
                            // 一方向サジェストに切り替えるので小バブルを閉じる
                            self.qwertySuggestType = nil
                            self.flickSuggestType = .flick(d)
                            self.isSuggesting = true
                            // Enter one-direction suggested state
                            self.lifecycle.state = .flickOneSuggested(d, Date())
                            // End long-press reservation now that we moved into a direction
                            self.endReservedLongPress()
                            self.lifecycle.flickAllSuggestTask?.cancel()
                            reserveFlickLongPress(for: d)
                        }
                    }
                case .linearVariations:
                    // Flickハンドラでは特に処理しない
                    break
                case .slidingDeletion:
                    updateSlidingDeletion(from: startLocation, to: value.location)
                case .slidingCursor:
                    updateSlidingCursor(to: value.location)
                }
            },
            onEnded: {
                guard !self.flickMap().isEmpty else { return }
                let dismiss: Task<Void, Never> = Task { @MainActor in
                    try? await Task.sleep(nanoseconds: 70_000_000)
                    // 次の押下で取り消された場合は、新しい拡大表示を消さない
                    guard !Task.isCancelled else { return }
                    self.qwertySuggestType = nil
                    self.flickSuggestType = nil
                    self.isSuggesting = false
                }
                self.lifecycle.flickSuggestDismissTask = dismiss
                self.lifecycle.longPressTask?.cancel()
                self.lifecycle.longPressTask = nil
                self.endReservedLongPress()
                self.lifecycle.flickAllSuggestTask?.cancel()
                var isPress = false
                switch lifecycle.state {
                case .idle:
                    break
                case .started:
                    isPress = true
                    commitPress()
                case let .flickOneSuggested(direction, _):
                    if let v = variation(for: direction) {
                        self.action.registerActions(v.pressActions, variableStates: variableStates)
                    }
                case .longPressed:
                    break
                case .slidingDeletion:
                    commitSlidingDeletion()
                case .slidingCursor:
                    self.variableStates.isSlidingCursor = false
                case .longFlicked:
                    do {
                        let map = flickMap()
                        // 長フリックで長押しが設定されていない場合はpressActions
                        // ここでは長押しは予約解除済みなので発火せず、pressのみ
                        // 長押しの有無までは表層から取れないため、pressのみ実施
                        // 既存FlickKeyViewに近い操作感を維持
                        // (詳細制御が必要になればUnifiedVariationにフラグを追加)
                        // fall through to oneDirection behavior when longpress is empty
                        if case let .longFlicked(direction) = lifecycle.state, let v = map[direction], v.longPressActions.isEmpty {
                            self.action.registerActions(v.pressActions, variableStates: variableStates)
                        }
                    }
                case let .linearVariations(selection):
                    let (arr, _) = linearVariations()
                    if !arr.isEmpty {
                        if let selection {
                            let sel = min(max(selection, 0), arr.count - 1)
                            self.action.registerActions(arr[sel].actions, variableStates: variableStates)
                        } else {
                            self.action.registerActions(self.model.pressActions(variableStates: variableStates), variableStates: variableStates)
                        }
                    } else {
                        self.action.registerActions(self.model.pressActions(variableStates: variableStates), variableStates: variableStates)
                    }
                }
                // keep dismiss task alive; don't cancel it here
                // フリックや長押しは、2回押しの1回目に数えない
                self.lifecycle.reset(cancelTasks: false, preserveDoublePress: isPress)
            }
        )
    }

    // MARK: Linear (Qwerty) gesture
    private var qwertyGesture: KeyPressHandlers {
        KeyPressHandlers(
            onChanged: { value in
                // For keys with flick variations, allow linear handling only when linear mode is locked/active
                if !self.flickMap().isEmpty && lifecycle.lockedOutcome != .linearVariation {
                    if case .linearVariations = lifecycle.state {} else {
                        return
                    }
                }
                // Linear handler for non-flick keys; UI follows fixed policy
                if lifecycle.mode == .none {
                    lifecycle.mode = .linear
                }
                switch self.lifecycle.state {
                case .idle:
                    self.lifecycle.lockedOutcome = nil
                    self.model.feedback(variableStates: variableStates)
                    // 単押しバブル（ジェスチャ非依存）
                    if self.model.showsTapBubble(variableStates: variableStates) {
                        self.qwertySuggestType = .normal
                        self.isSuggesting = true
                    }
                    let now = Date()
                    // lifecycle handles started and double-press tracking
                    self.lifecycle.state = .started(now)
                    self.beginPress(at: now)
                    if slidesCursorFromTouch {
                        beginSlidingCursor()
                        updateSlidingCursor(to: value.location)
                        return
                    }
                    if self.decideLongPressOutcome() == .action {
                        let longpressActions = self.model.longPressActions(variableStates: variableStates)
                        self.lifecycle.reservedLongPress = longpressActions
                        self.action.reserveLongPressAction(longpressActions, taskStartDuration: longpressDuration, variableStates: variableStates, onStart: {
                            guard case .started = lifecycle.state else {
                                return false
                            }
                            if beginSlidingCursorByLongPress() {
                                return false
                            }
                            self.lifecycle.lockedOutcome = .action
                            self.lifecycle.state = .longPressed
                            return true
                        })
                        return
                    }
                    let task = Task { [longpressDuration] in
                        do {
                            try await Task.sleep(nanoseconds: UInt64(longpressDuration * 1_000_000_000))
                        } catch {
                            return
                        }
                        if !Task.isCancelled && self.lifecycle.state.isActive {
                            if self.lifecycle.lockedOutcome == nil {
                                if let outcome = decideLongPressOutcome() {
                                    self.lifecycle.lockedOutcome = outcome
                                    switch outcome {
                                    case .linearVariation:
                                        let (arr, _) = linearVariations()
                                        if !arr.isEmpty {
                                            self.qwertySuggestType = .variation(selection: nil)
                                            self.isSuggesting = true
                                            self.lifecycle.state = .linearVariations(selection: nil)
                                        } else {
                                            self.lifecycle.state = .longPressed
                                        }
                                    case .action:
                                        self.lifecycle.state = .longPressed
                                    case .allFlickSuggest:
                                        if !self.flickMap().isEmpty {
                                            self.qwertySuggestType = nil
                                            self.flickSuggestType = .all
                                            self.isSuggesting = true
                                            self.lifecycle.state = .longPressed
                                        } else {
                                            self.lifecycle.state = .longPressed
                                        }
                                    }
                                } else {
                                    self.lifecycle.state = .longPressed
                                }
                            }
                        }
                    }
                    self.lifecycle.longPressTask = task
                case .started:
                    break
                case .longPressed:
                    break
                case .linearVariations:
                    let dx = value.location.x - value.startLocation.x
                    let (arr, direction) = linearVariations()
                    let selection: Int = QwertyVariationsModel(arr, direction: direction).getSelection(dx: dx, tabDesign: tabDesign)

                    self.qwertySuggestType = .variation(selection: selection)
                    self.isSuggesting = true
                    self.lifecycle.state = .linearVariations(selection: selection)
                case .slidingCursor:
                    updateSlidingCursor(to: value.location)
                case .flickOneSuggested, .longFlicked, .slidingDeletion:
                    break
                }
            },
            onEnded: {
                // Commit only if linear mode is active or key has no flicks
                if !self.flickMap().isEmpty && lifecycle.lockedOutcome != .linearVariation {
                    if case .linearVariations = lifecycle.state {} else {
                        return
                    }
                }
                // Linear専用ハンドラ
                self.endReservedLongPress()
                // 押している間にフリックの無いキーへ変わると、フリック側の終了処理が呼ばれない
                self.flickSuggestType = nil
                self.qwertySuggestType = nil
                self.isSuggesting = false
                self.lifecycle.longPressTask?.cancel()
                self.lifecycle.longPressTask = nil
                var isPress = false
                switch self.lifecycle.state {
                case .idle:
                    break
                case .started:
                    isPress = true
                    commitPress()
                case .longPressed:
                    // 削除キーは、ゆっくり押しても1文字消す
                    let pressActions = self.model.pressActions(variableStates: variableStates)
                    if self.lifecycle.lockedOutcome == nil, pressActions == [.delete(1)] {
                        self.action.registerActions(pressActions, variableStates: variableStates)
                    }
                case let .linearVariations(selection):
                    let (arr, _) = linearVariations()
                    if !arr.isEmpty {
                        if let selection {
                            let sel = min(max(selection, 0), arr.count - 1)
                            self.action.registerActions(arr[sel].actions, variableStates: variableStates)
                        } else {
                            self.action.registerActions(self.model.pressActions(variableStates: variableStates), variableStates: variableStates)
                        }
                    } else {
                        self.action.registerActions(self.model.pressActions(variableStates: variableStates), variableStates: variableStates)
                    }
                case .slidingCursor:
                    self.variableStates.isSlidingCursor = false
                case .flickOneSuggested, .longFlicked, .slidingDeletion:
                    break
                }
                // ダブルタップ判定のため、直近のUp情報は維持
                self.lifecycle.reset(preserveDoublePress: isPress)
            }
        )
    }

    private func cancelPress() {
        // 通常の終了後に呼ばれても、doublePressと拡大表示の終了処理を壊さない
        guard lifecycle.state.isActive else { return }
        if case .slidingDeletion = lifecycle.state {
            self.endSlidingDeletion()
        }
        if case .slidingCursor = lifecycle.state {
            self.variableStates.isSlidingCursor = false
        }
        self.endReservedLongPress()
        self.lifecycle.reset()
        self.flickSuggestType = nil
        self.qwertySuggestType = nil
        self.isSuggesting = false
    }

    // MARK: background/label
    private var keyBackgroundStyle: UnifiedKeyBackgroundStyleValue {
        let isActive: Bool = lifecycle.state.isActive
        return if isActive {
            model.backgroundStyleWhenPressed(theme: theme)
        } else {
            model.backgroundStyleWhenUnpressed(states: variableStates, theme: theme)
        }
    }

    public var body: some View {
        let hitRect = hitRect ?? CGRect(
            x: -tabDesign.horizontalSpacing / 2,
            y: -tabDesign.verticalSpacing / 2,
            width: size.width + tabDesign.horizontalSpacing,
            height: size.height + tabDesign.verticalSpacing
        )
        KeyBackground(
            backgroundColor: isSliding ? .clear : keyBackgroundStyle.color,
            borderColor: isSliding ? .clear : theme.borderColor.color,
            borderWidth: theme.borderWidth,
            size: size,
            shadow: (
                color: isSliding ? .clear : theme.keyShadow?.color.color ?? .clear,
                radius: theme.keyShadow?.radius ?? 0.0,
                x: theme.keyShadow?.x ?? 0,
                y: theme.keyShadow?.y ?? 0
            ),
            blendMode: keyBackgroundStyle.blendMode,
            glass: theme.keyGlassStyle(fill: keyBackgroundStyle.color, isPressed: lifecycle.state.isActive)
        )
        .modifier(KeyPressGestureModifier(
            hitSize: hitRect.size,
            hitOffset: CGSize(width: hitRect.midX - size.width / 2, height: hitRect.midY - size.height / 2),
            flick: flickGesture,
            linear: qwertyGesture,
            onCancelled: cancelPress
        ))
        .onDisappear {
            // 長押しでタブが替わると、指を離した通知がこのViewに届かない
            cancelPress()
        }
        .onChange(of: isSliding && variableStates.slidingDeletion == nil) { _, isClosed in
            // キーボードが閉じると、指を離した通知が届かないことがある。
            // 押下の状態は残す。待機に戻すと、まだ離れていない指の動きが新しい押下になり、本文を消す。
            if isClosed {
                endSlidingDeletion()
                isSuggesting = false
            }
        }
        .background {
            if case .slidingCursor = lifecycle.state {
                Color.clear
                    .onChange(of: variableStates.surroundingText) { _, _ in
                        slidingCursorTextDidChange()
                    }
            }
        }
        .overlay {
            self.model.label(width: size.width, theme: theme, states: variableStates, color: nil)
                .opacity(isSliding ? 0 : 1)
        }
        .overlay(alignment: .bottomTrailing) {
            if isSliding, case let .slidingDeletion(threshold, _) = lifecycle.state {
                SlidingDeletionTrack<Extension>(width: trackWidth, keySize: size, rise: trackRise, translation: slidingTranslation, threshold: threshold, deletesAll: variableStates.slidingDeletion?.deletesAll == true)
            }
        }
        .overlay(alignment: .center) {
            if let flickSuggestType, !self.flickMap().isEmpty {
                UnifiedFlickSuggestView<Extension>(model: model, tabDesign: tabDesign, size: size, keyMinY: minY, keyMaxX: maxX, suggestType: flickSuggestType)
            }
        }
        .overlay(alignment: .bottom) {
            if let qwertySuggestType {
                let (arr, direction) = linearVariations()
                let variationsModel = QwertyVariationsModel(arr, direction: direction)
                let baseLabel = self.model.label(width: size.width, theme: theme, states: variableStates, color: nil)
                UnifiedQwertySuggestView<Extension>(baseLabel: baseLabel, variationsModel: variationsModel, tabDesign: tabDesign, size: size, keyMinY: minY, suggestType: qwertySuggestType)
            }
        }
    }
}
