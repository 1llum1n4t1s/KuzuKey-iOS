import AzooKeyUtils
import CustardKit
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

            override func registerActions(_ actions: [ActionType], variableStates: VariableStates) {
                inputs += actions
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
            let touch = Touch()

            func down() { surface.recognizer.touchesBegan([touch], with: UIEvent()) }
            func move(to point: CGPoint) {
                touch.point = point
                surface.recognizer.touchesMoved([touch], with: UIEvent())
            }
            func up() { surface.recognizer.touchesEnded([touch], with: UIEvent()) }
            func cancel() { surface.recognizer.touchesCancelled([touch], with: UIEvent()) }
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
            let design = TabDependentDesign(width: 5, height: 4, interfaceSize: .init(width: 320, height: 200), layoutContext: .init(containerWidth: 320, orientation: .vertical, idiom: .phone))
            let key = UnifiedGenericKeyView<AzooKeyKeyboardViewExtension>(model: model, tabDesign: design, size: .init(width: 60, height: 40), isSuggesting: .constant(false))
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
            return Fixture(window: window, surface: surface, actions: actions)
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
