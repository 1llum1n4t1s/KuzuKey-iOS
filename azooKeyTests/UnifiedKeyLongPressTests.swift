import AzooKeyUtils
import CustardKit
import KeyboardExtensionUtils
@testable import KeyboardViews
import SwiftUI
import Testing
import UIKit

extension KeyboardExtensionTests {
    @MainActor
    struct UnifiedKeyLongPressTests {
        private struct Configuration: ClipboardHistoryManagerConfiguration, TabManagerConfiguration {
            var enabled: Bool { false }
            var saveDirectory: URL? { nil }
            var maxCount: Int { 0 }
            var japaneseLayout: LanguageLayout { .flick }
            var englishLayout: LanguageLayout { .qwerty }
        }

        @MainActor private final class RecordingActions: UserActionManager, @unchecked Sendable {
            struct Reservation {
                let action: LongpressActionType
                let delay: Double
                let onStart: @MainActor () -> Bool
            }
            var reservations: [Reservation] = []
            var inputs: [ActionType] = []
            var slidDeletions: [[String]] = []
            var isSelection = false

            override func slidingDeletionScope() -> (units: [SlidingDeletionUnit], isSelection: Bool) {
                (SlidingDeletionUnit.units(in: "今日は天気がいい"), isSelection)
            }

            override func deleteBySliding(_ units: [SlidingDeletionUnit], count: Int, variableStates: VariableStates) {
                slidDeletions.append(units.prefix(count).map(\.source))
            }

            override func registerActions(_ actions: [ActionType], variableStates: VariableStates) {
                inputs += actions
                for case let .setBoolState(key, operation) in actions {
                    switch operation {
                    case .on: variableStates.boolStates[key] = true
                    case .off: variableStates.boolStates[key] = false
                    case .toggle: variableStates.boolStates[key]?.toggle()
                    }
                }
            }

            override func reserveLongPressAction(_ action: LongpressActionType, taskStartDuration: Double, variableStates: VariableStates, onStart: @escaping @MainActor () -> Bool) {
                reservations.append(.init(action: action, delay: taskStartDuration, onStart: onStart))
            }

            override func registerLongPressActionEnd(_ action: LongpressActionType) {
                reservations.removeAll { $0.action == action }
            }

            // Fire the first input before touch-up, without waiting for another View task.
            func fire(_ reservation: Reservation) {
                guard reservation.onStart() else {
                    return
                }
                inputs += reservation.action.start + reservation.action.repeat
            }
        }

        @MainActor private final class SlidingFlag {
            var isSliding = false
        }

        private final class Touch: UITouch {
            var point = CGPoint(x: 100, y: 100)
            override func location(in view: UIView?) -> CGPoint { point }
        }

        @available(iOS 27.0, *)
        @MainActor
        private struct Fixture {
            let window: UIWindow
            let surface: ImmediateKeyGesture.TouchSurface
            let actions: RecordingActions
            let sliding: SlidingFlag
            let touch = Touch()

            func down() { surface.recognizer.touchesBegan([touch], with: UIEvent()) }
            func move(to point: CGPoint) {
                touch.point = point
                surface.recognizer.touchesMoved([touch], with: UIEvent())
            }
            func up() { surface.recognizer.touchesEnded([touch], with: UIEvent()) }
            func cancel() { surface.recognizer.touchesCancelled([touch], with: UIEvent()) }
            /// 続けて押すときに使う。UIKitが終わった押下を片付けるまで待たないと、次の押下が取り消される。
            func finish(_ end: (Fixture) -> Void) async throws {
                end(self)
                try await Task.sleep(for: .milliseconds(50))
            }
            /// 画面に出していないウィンドウは自動では描き直されないので、押している途中の見た目の変化を反映させる
            func redraw() async throws {
                for _ in 0..<3 {
                    window.rootViewController?.view.setNeedsLayout()
                    window.rootViewController?.view.layoutIfNeeded()
                    try await Task.sleep(for: .milliseconds(100))
                }
            }
            func close() { window.rootViewController = nil; window.isHidden = true }
        }

        private struct Candidate: ResultViewItemData {
            var label: ResultViewItemLabelStyle { .text("候補") }
            var inputable: Bool { true }
            #if DEBUG
            func getDebugInformation() -> String { "" }
            #endif
        }

        private func makeStates() -> VariableStates {
            VariableStates(
                interfaceWidth: 320, orientation: .vertical,
                clipboardHistoryManagerConfig: Configuration(),
                tabManagerConfig: Configuration(), userDefaults: UserDefaults(suiteName: UUID().uuidString)!
            )
        }

        @available(iOS 27.0, *)
        private func fixture(flick: Bool, emptyVariation: Bool = false, repeatOnly: Bool = false) async throws -> Fixture {
            let model = UnifiedGeneralKeyModel<AzooKeyKeyboardViewExtension>(
                labelType: .text("か"), pressActions: [.input("か")],
                longPressActions: .init(duration: .light, start: repeatOnly ? [] : [.input("が")], repeat: repeatOnly ? [.delete(1)] : []),
                flick: flick ? [
                    .top: .init(label: .text("き"), pressActions: [.input("き")], longPressActions: emptyVariation ? .none : .init(start: [.input("ぎ")])),
                    .left: .init(label: .text("く"), pressActions: [.input("く")], longPressActions: .init(start: [.input("ぐ")])),
                ] : [:],
                linearVariations: [], showsTapBubble: false, colorRole: .normal
            )
            return try await fixture(model: model, states: makeStates())
        }

        @available(iOS 27.0, *)
        private func fixture(model: any UnifiedKeyModelProtocol<AzooKeyKeyboardViewExtension>, states: VariableStates) async throws -> Fixture {
            let actions = RecordingActions()
            let sliding = SlidingFlag()
            let design = TabDependentDesign(width: 5, height: 4, interfaceSize: .init(width: 320, height: 200), layoutContext: .init(containerWidth: 320, orientation: .vertical, idiom: .phone))
            let key = UnifiedGenericKeyView<AzooKeyKeyboardViewExtension>(model: model, tabDesign: design, size: .init(width: 60, height: 40), isSuggesting: .constant(false), isSliding: Binding(get: { sliding.isSliding }, set: { sliding.isSliding = $0 }))
            return try await fixture(key, states: states, actions: actions, sliding: sliding)
        }

        @available(iOS 27.0, *)
        private func fixture(_ content: some View, states: VariableStates, actions: RecordingActions, sliding: SlidingFlag) async throws -> Fixture {
            let key = content
                .environment(states)
                .environment(\.userActionManager, actions)
            let controller = UIHostingController(rootView: key)
            let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 320, height: 200))
            window.rootViewController = controller
            window.isHidden = false
            controller.view.frame = window.bounds
            controller.view.layoutIfNeeded()
            await Task.yield()
            controller.view.layoutIfNeeded()
            func surfaces(in view: UIView) -> [ImmediateKeyGesture.TouchSurface] {
                view.subviews.flatMap { child in
                    (child as? ImmediateKeyGesture.TouchSurface).map { [$0] } ?? surfaces(in: child)
                }
            }
            let surface = try #require(surfaces(in: controller.view).first)
            return Fixture(window: window, surface: surface, actions: actions, sliding: sliding)
        }

        @available(iOS 27.0, *)
        @Test func centerLongPressCannotAlsoCommitTapForFlickOrQwerty() async throws {
            for flick in [true, false] {
                let key = try await fixture(flick: flick)
                defer { key.close() }
                key.down()
                let reservation = try #require(key.actions.reservations.first)
                #expect(reservation.delay == 0.125)
                key.actions.fire(reservation)
                key.up()
                #expect(key.actions.inputs == [.input("が")])
                #expect(key.actions.reservations.isEmpty)
            }
        }

        @available(iOS 27.0, *)
        @Test func tapBeforeLongPressCompletionIsNotLost() async throws {
            for flick in [true, false] {
                let key = try await fixture(flick: flick)
                defer { key.close() }
                key.down()
                let reservation = try #require(key.actions.reservations.first)
                key.up()
                // Even an already-queued completion must reject the ended press.
                key.actions.fire(reservation)
                #expect(key.actions.inputs == [.input("か")])
            }
        }

        @available(iOS 27.0, *)
        @Test func flickLongPressCannotAlsoCommitVariationTap() async throws {
            let key = try await fixture(flick: true)
            defer { key.close() }
            key.down()
            key.move(to: .init(x: 100, y: 0))
            let reservation = try #require(key.actions.reservations.first)
            #expect(reservation.delay == 0.400)
            key.actions.fire(reservation)
            key.up()
            #expect(key.actions.inputs == [.input("ぎ")])
        }

        @available(iOS 27.0, *)
        @Test func changingFlickDirectionRejectsOldCompletion() async throws {
            let key = try await fixture(flick: true)
            defer { key.close() }
            key.down()
            let center = try #require(key.actions.reservations.first)
            key.move(to: .init(x: 100, y: 0))
            let top = try #require(key.actions.reservations.first)
            key.move(to: .init(x: 0, y: 100))
            key.actions.fire(center)
            key.actions.fire(top)
            #expect(key.actions.inputs.isEmpty)
            key.up()
            #expect(key.actions.inputs == [.input("く")])
        }

        @available(iOS 27.0, *)
        @Test func emptyFlickLongPressStillCommitsVariationTap() async throws {
            let key = try await fixture(flick: true, emptyVariation: true)
            defer { key.close() }
            key.down()
            key.move(to: .init(x: 100, y: 0))
            key.actions.fire(try #require(key.actions.reservations.first))
            key.up()
            #expect(key.actions.inputs == [.input("き")])
        }

        @available(iOS 27.0, *)
        @Test func changingDirectionAfterLongPressStartsNewVariation() async throws {
            let key = try await fixture(flick: true)
            defer { key.close() }
            key.down()
            key.move(to: .init(x: 100, y: 0))
            key.actions.fire(try #require(key.actions.reservations.first))
            key.move(to: .init(x: 0, y: 100))
            key.actions.fire(try #require(key.actions.reservations.first))
            key.up()
            #expect(key.actions.inputs == [.input("ぎ"), .input("ぐ")])
        }

        @available(iOS 27.0, *)
        @Test func repeatOnlyLongPressSuppressesTap() async throws {
            let key = try await fixture(flick: false, repeatOnly: true)
            defer { key.close() }
            key.down()
            key.actions.fire(try #require(key.actions.reservations.first))
            key.up()
            #expect(key.actions.inputs == [.delete(1)])
        }

        @available(iOS 27.0, *)
        private func deleteKeyFixture(custard: Custard, states: VariableStates) async throws -> Fixture {
            let models = custard.interface.unifiedKeyModels(extension: AzooKeyKeyboardViewExtension.self)
            let model = try #require(models.first { $0.model.pressActions(variableStates: states) == [.delete(1)] }).model
            #expect(!model.hasLongPressAction(variableStates: states))
            return try await fixture(model: model, states: states)
        }

        /// 押し続けても続けて消さず、離したときに選んでいた範囲だけを消すこと
        @available(iOS 27.0, *)
        @Test func deleteKeySlidesInFlickAndQwerty() async throws {
            @KeyboardSetting(.deleteKeyFlick) var deleteKeyFlick
            let previous = deleteKeyFlick
            deleteKeyFlick = true
            defer { deleteKeyFlick = previous }
            for custard in [Custard.flickJapanese, .qwertyJapanese] {
                let states = makeStates()
                let key = try await deleteKeyFixture(custard: custard, states: states)
                defer { key.close() }

                key.down()
                try await key.finish { $0.up() }
                #expect(key.actions.inputs == [.delete(1)])

                key.down()
                try await Task.sleep(for: .milliseconds(600))
                #expect(states.slidingDeletion?.steps == 0)
                #expect(key.actions.inputs == [.delete(1)])
                key.move(to: .init(x: -20, y: 100))
                #expect(states.slidingDeletion?.steps == 3)
                key.move(to: .init(x: 30, y: 100))
                #expect(states.slidingDeletion?.deletedText == "天気がいい")
                #expect(key.actions.slidDeletions.isEmpty)
                try await key.finish { $0.up() }
                #expect(key.actions.slidDeletions == [["いい", "天気が"]])
                #expect(states.slidingDeletion == nil)

                // 右へ戻してから離すと、何も消さない
                key.touch.point = .init(x: 100, y: 100)
                key.down()
                key.move(to: .init(x: 20, y: 100))
                key.move(to: .init(x: 100, y: 100))
                try await key.finish { $0.up() }
                key.touch.point = .init(x: 100, y: 100)
                key.down()
                key.move(to: .init(x: 20, y: 100))
                try await key.finish { $0.cancel() }
                #expect(states.slidingDeletion == nil)
                #expect(key.actions.slidDeletions.count == 1)
                #expect(key.actions.inputs == [.delete(1)])

                // 滑らせている間にキーボードが閉じても、キーの表示を元に戻し、何も消さない
                key.touch.point = .init(x: 100, y: 100)
                key.down()
                key.move(to: .init(x: 20, y: 100))
                #expect(key.sliding.isSliding)
                states.closeKeyboard()
                try await Task.sleep(for: .milliseconds(100))
                key.move(to: .init(x: 10, y: 100))
                key.move(to: .init(x: 0, y: 100))
                try await key.finish { $0.up() }
                #expect(!key.sliding.isSliding)
                #expect(key.actions.slidDeletions.count == 1)
                #expect(key.actions.inputs == [.delete(1)])

                // 押し続けてから上へ滑らせて離すと全部を消し、戻してから離すと消さない
                for (end, expected) in [(CGFloat(100), [ActionType]()), (40, [.deleteAll])] {
                    key.actions.inputs = []
                    key.touch.point = .init(x: 100, y: 100)
                    key.down()
                    try await Task.sleep(for: .milliseconds(600))
                    key.move(to: .init(x: 90, y: 40))
                    #expect(states.slidingDeletion?.deletesAll == true)
                    #expect(states.slidingDeletion?.remainingText == "")
                    #expect(key.actions.inputs.isEmpty)
                    key.move(to: .init(x: 100, y: end))
                    try await key.finish { $0.up() }
                    #expect(key.actions.inputs == expected)
                }
                // 選択中の「全部」は、調べたときの選択だけを消す
                key.actions.isSelection = true
                key.touch.point = .init(x: 100, y: 100)
                key.down()
                key.move(to: .init(x: 100, y: 40))
                try await key.finish { $0.up() }
                #expect(key.actions.inputs == [.deleteAll])
                #expect(key.actions.slidDeletions.last?.reversed().joined() == "今日は天気がいい")
                key.actions.isSelection = false
                key.actions.inputs = [.delete(1)]

                // 動かさずに長く押したときは、1文字だけ消す
                key.touch.point = .init(x: 100, y: 100)
                key.down()
                try await Task.sleep(for: .milliseconds(600))
                try await key.finish { $0.up() }
                #expect(key.actions.inputs == [.delete(1), .delete(1)])
            }
        }

        /// 滑らせている間にキーの地が消えても、押下が取り消されず、離したときに消すこと
        @available(iOS 27.0, *)
        @Test(arguments: [false, true]) func deleteKeyKeepsThePressWhileItsBackgroundIsHidden(usesLiquidGlass: Bool) async throws {
            @KeyboardSetting(.deleteKeyFlick) var deleteKeyFlick
            let previous = deleteKeyFlick
            deleteKeyFlick = true
            defer { deleteKeyFlick = previous }
            let states = makeStates()
            let models = Custard.flickJapanese.interface.unifiedKeyModels(extension: AzooKeyKeyboardViewExtension.self)
                .filter { $0.model.pressActions(variableStates: states) == [.delete(1)] }
            try #require(models.count == 1)
            let design = TabDependentDesign(width: 5, height: 4, interfaceSize: .init(width: 320, height: 200), layoutContext: .init(containerWidth: 320, orientation: .vertical, idiom: .phone))
            let keys = UnifiedKeysView<AzooKeyKeyboardViewExtension, _>(models: models, tabDesign: design) { key, _ in key }
                .environment(\.usesLiquidGlass, usesLiquidGlass)
            let key = try await fixture(keys, states: states, actions: RecordingActions(), sliding: SlidingFlag())
            defer { key.close() }
            key.down()
            key.move(to: .init(x: 30, y: 100))
            try await key.redraw()
            #expect(key.surface.window != nil)
            key.move(to: .init(x: -20, y: 100))
            key.move(to: .init(x: 30, y: 100))
            #expect(states.slidingDeletion?.deletedText == "天気がいい")
            try await key.finish { $0.up() }
            #expect(key.actions.slidDeletions == [["いい", "天気が"]])
        }

        @available(iOS 27.0, *)
        @Test func heldDeleteKeyDeletesOnceWithoutFlicks() async throws {
            @KeyboardSetting(.deleteKeyFlick) var deleteKeyFlick
            let previous = deleteKeyFlick
            deleteKeyFlick = false
            defer { deleteKeyFlick = previous }
            for custard in [Custard.flickJapanese, .qwertyJapanese] {
                let key = try await deleteKeyFixture(custard: custard, states: makeStates())
                defer { key.close() }
                key.down()
                try await Task.sleep(for: .milliseconds(600))
                #expect(key.actions.inputs.isEmpty)
                key.up()
                #expect(key.actions.inputs == [.delete(1)])
            }
        }

        @available(iOS 27.0, *)
        @Test func cancellationRejectsLongPressAndDoesNotCommitTap() async throws {
            let key = try await fixture(flick: true)
            defer { key.close() }
            key.down()
            let reservation = try #require(key.actions.reservations.first)
            key.cancel()
            key.actions.fire(reservation)
            #expect(key.actions.inputs.isEmpty)
            #expect(key.actions.reservations.isEmpty)
        }

        @available(iOS 27.0, *)
        @Test func releaseEndsReservedLongPressEvenIfStateChanged() async throws {
            let states = makeStates()
            states.resultModel.setResults([Candidate()])
            let key = try await fixture(model: QwertyNextCandidateKeyModel<AzooKeyKeyboardViewExtension>(), states: states)
            defer { key.close() }
            key.down()
            #expect(key.actions.reservations.count == 1)
            states.resultModel.setResults([])
            key.up()
            #expect(key.actions.reservations.isEmpty)
        }

        /// 普通の速さで続けて押すと、大文字に固定する
        @available(iOS 27.0, *)
        @Test(arguments: [false, true]) func doubleTappingShiftLocksCapitals(startsShifted: Bool) async throws {
            let states = makeStates()
            states.boolStates.isShifted = startsShifted
            let key = try await fixture(model: QwertyShiftKeyModel<AzooKeyKeyboardViewExtension>(), states: states)
            defer { key.close() }
            key.down()
            try await key.finish { $0.up() }
            #expect(states.boolStates.isShifted == !startsShifted)
            try await Task.sleep(for: .milliseconds(130))
            key.down()
            try await key.finish { $0.up() }
            #expect(states.boolStates.isCapsLocked)
        }

        /// 間に大文字を1つ打ったときは、2回目のシフトも1文字分にする
        @available(iOS 27.0, *)
        @Test func shiftTappedAroundALetterDoesNotLockCapitals() async throws {
            let states = makeStates()
            let key = try await fixture(model: QwertyShiftKeyModel<AzooKeyKeyboardViewExtension>(), states: states)
            defer { key.close() }
            key.down()
            try await key.finish { $0.up() }
            states.boolStates.isShifted = false
            key.down()
            try await key.finish { $0.up() }
            #expect(states.boolStates.isShifted)
            #expect(!states.boolStates.isCapsLocked)
        }

        /// シフトを外して小文字を1つ打った後のシフトも、1文字分にする。小文字ではシフトの状態が変わらない。
        @available(iOS 27.0, *)
        @Test func shiftTappedAroundALowercaseLetterDoesNotLockCapitals() async throws {
            let states = makeStates()
            states.boolStates.isShifted = true
            let shift = try await fixture(model: QwertyShiftKeyModel<AzooKeyKeyboardViewExtension>(), states: states)
            defer { shift.close() }
            let letter = try await fixture(model: QwertySpaceKeyModel<AzooKeyKeyboardViewExtension>(), states: states)
            defer { letter.close() }
            for key in [shift, letter, shift] {
                key.down()
                try await key.finish { $0.up() }
            }
            #expect(!letter.actions.inputs.isEmpty)
            #expect(states.boolStates.isShifted)
            #expect(!states.boolStates.isCapsLocked)
        }

        /// 固定を解除した勢いで続けて押しても、固定し直さない
        @available(iOS 27.0, *)
        @Test func tapsAfterUnlockingDoNotLockCapitalsAgain() async throws {
            let states = makeStates()
            states.boolStates.isCapsLocked = true
            let key = try await fixture(model: QwertyShiftKeyModel<AzooKeyKeyboardViewExtension>(), states: states)
            defer { key.close() }
            key.down()
            try await key.finish { $0.up() }
            key.down()
            try await key.finish { $0.up() }
            #expect(!states.boolStates.isCapsLocked)
        }

        @available(iOS 27.0, *)
        @Test func flickingShiftUpAndDownLocksAndReleasesCapitals() async throws {
            let states = makeStates()
            let key = try await fixture(model: QwertyShiftKeyModel<AzooKeyKeyboardViewExtension>(), states: states)
            defer { key.close() }
            func flick(to y: CGFloat) async throws {
                key.touch.point = CGPoint(x: 100, y: 100)
                key.down()
                key.move(to: CGPoint(x: 100, y: y))
                try await key.finish { $0.up() }
            }
            try await flick(to: 40)
            #expect(states.boolStates.isCapsLocked)
            try await flick(to: 160)
            #expect(!states.boolStates.isCapsLocked)
            states.boolStates.isShifted = true
            try await flick(to: 160)
            #expect(!states.boolStates.isShifted)
        }

        /// フリックでもローマ字でも、変換中でも、同じ向きで同じ空白が入る
        @available(iOS 27.0, *)
        @Test(arguments: [false, true]) func spaceKeyFlicksEnterTheSameSpaces(hasCandidates: Bool) async throws {
            typealias Extension = AzooKeyKeyboardViewExtension
            let models: [any UnifiedKeyModelProtocol<Extension>] = [
                FlickNextCandidateKeyModel<Extension>(), QwertyNextCandidateKeyModel<Extension>(), QwertySpaceKeyModel<Extension>(),
            ]
            let moves: [(CGPoint, String)] = [
                (CGPoint(x: 100, y: 40), "　"), (CGPoint(x: 160, y: 100), " "), (CGPoint(x: 100, y: 160), "\t"),
            ]
            for model in models {
                let states = makeStates()
                if hasCandidates {
                    states.resultModel.setResults([Candidate()])
                }
                let key = try await fixture(model: model, states: states)
                defer { key.close() }
                for (point, text) in moves {
                    key.actions.inputs = []
                    key.touch.point = CGPoint(x: 100, y: 100)
                    key.down()
                    key.move(to: point)
                    try await key.finish { $0.up() }
                    #expect(key.actions.inputs == [.input(text)])
                }
            }
        }

        @available(iOS 27.0, *)
        @Test(arguments: [false, true], [false, true]) func cursorKeySlidesOnlyWhileTouched(isCancelled: Bool, hasFlick: Bool) async throws {
            let previous = UsesSlideCursorMode.value
            defer { UsesSlideCursorMode.value = previous }
            UsesSlideCursorMode.value = true
            let states = makeStates()
            states.setSurroundingText(leftSide: "あいうえお", center: "", rightSide: "かきくけこ")
            let model = UnifiedGeneralKeyModel<AzooKeyKeyboardViewExtension>(
                labelType: .text("移動"), pressActions: [.setCursorBar(.toggle)], longPressActions: .none,
                flick: hasFlick ? [.right: .init(label: .text("右"), pressActions: [.input("右")])] : [:],
                linearVariations: [], showsTapBubble: false, colorRole: .special
            )
            let key = try await fixture(model: model, states: states)
            defer { key.close() }
            key.down()
            #expect(states.isSlidingCursor)
            key.move(to: CGPoint(x: 124, y: 100))
            key.move(to: CGPoint(x: 112, y: 100))
            #expect(key.actions.inputs == [.moveCursor(2), .moveCursor(-1)])
            try await key.finish { isCancelled ? $0.cancel() : $0.up() }
            #expect(!states.isSlidingCursor)
            #expect(states.barState == .none)
            key.actions.inputs = []
            key.touch.point = CGPoint(x: 100, y: 100)
            key.down()
            try await key.finish { $0.up() }
            #expect(key.actions.inputs.isEmpty)
            #expect(!states.isSlidingCursor)
        }

        @available(iOS 27.0, *)
        @Test(arguments: [false, true]) func heldSpaceKeySlidesTheCursorUntilRelease(usesSlideCursorMode: Bool) async throws {
            typealias Extension = AzooKeyKeyboardViewExtension
            let previous = UsesSlideCursorMode.value
            defer { UsesSlideCursorMode.value = previous }
            UsesSlideCursorMode.value = usesSlideCursorMode
            let models: [any UnifiedKeyModelProtocol<Extension>] = [
                FlickNextCandidateKeyModel<Extension>(), QwertyNextCandidateKeyModel<Extension>(), QwertySpaceKeyModel<Extension>(),
            ]
            for model in models {
                let states = makeStates()
                states.setSurroundingText(leftSide: "あいうえお", center: "", rightSide: "")
                let key = try await fixture(model: model, states: states)
                defer { key.close() }
                key.down()
                key.actions.fire(try #require(key.actions.reservations.first))
                #expect(states.isSlidingCursor)
                key.move(to: CGPoint(x: 100, y: 100))
                key.move(to: CGPoint(x: 64, y: 100))
                try await key.finish { $0.up() }
                #expect(key.actions.inputs == [.moveCursor(-3)])
                #expect(!states.isSlidingCursor)
                #expect(states.barState == .none)
            }
        }

        @available(iOS 27.0, *)
        @Test func dismantlingSurfaceRejectsPendingLongPress() async throws {
            let key = try await fixture(flick: true)
            defer { key.close() }
            key.down()
            let reservation = try #require(key.actions.reservations.first)
            ImmediateKeyGesture.dismantleUIView(key.surface, coordinator: ())
            key.actions.fire(reservation)
            #expect(key.actions.inputs.isEmpty)
            #expect(key.actions.reservations.isEmpty)
        }
    }
}
