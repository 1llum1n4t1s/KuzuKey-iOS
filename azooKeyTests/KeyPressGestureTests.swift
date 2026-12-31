@testable import KeyboardViews
import SwiftUI
import Testing
import UIKit

/// 設定や画面をテストどうしで共有するので、1つずつ動かす。
@Suite(.serialized)
enum KeyboardExtensionTests {}

extension KeyboardExtensionTests {
    @MainActor
    struct KeyPressGestureTests {
        private final class Touch: UITouch {
            var point = CGPoint(x: 10, y: 20)
            override func location(in view: UIView?) -> CGPoint { point }
        }

        @available(iOS 27.0, *)
        @Test func keySurfaceOwnsUpperEdgeAndSpacingWithoutCoveringCandidateBar() async throws {
            let handlers = KeyPressHandlers(onChanged: { _ in }, onEnded: {})
            let content = VStack(spacing: 0) {
                ScrollView(.horizontal) {
                    Button("候補") {}.contextMenu { Button("操作") {} }
                }
                .frame(height: 40)
                .contentShape(Rectangle())
                .padding(.vertical, 6)
                HStack(spacing: 0) {
                    ForEach(0..<5) { _ in
                        Color.white
                            .frame(width: 57.142857, height: 40.335135)
                            .modifier(KeyPressGestureModifier(
                                hitSize: CGSize(width: 64, height: 46.735135),
                                flick: handlers, linear: handlers, onCancelled: {}
                            ))
                            .frame(width: 64, height: 46.735135)
                            .contentShape(Rectangle())
                    }
                }
                .zIndex(1)
            }
            .frame(width: 320)
            let controller = UIHostingController(rootView: content)
            let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 320, height: 240))
            window.rootViewController = controller
            window.isHidden = false
            defer { window.isHidden = true }
            controller.view.frame = window.bounds
            controller.view.setNeedsLayout()
            controller.view.layoutIfNeeded()
            await Task.yield()
            controller.view.layoutIfNeeded()

            func surfaces(in view: UIView) -> [ImmediateKeyGesture.TouchSurface] {
                view.subviews.flatMap { child in
                    (child as? ImmediateKeyGesture.TouchSurface).map { [$0] } ?? surfaces(in: child)
                }
            }
            let keys = surfaces(in: controller.view).sorted { $0.convert(.zero, to: window).x < $1.convert(.zero, to: window).x }
            #expect(keys.count == 5)
            let key = try #require(keys.dropFirst().first)
            let frame = key.convert(key.bounds, to: window)
            #expect(abs(frame.width - 64) <= 0.1)
            #expect(abs(frame.height - 46.735135) <= 0.1)
            // Include the upper part lost near the candidate strip, and the spacing
            // outside the painted key. Each point must resolve to this UIKit view.
            for point in [
                CGPoint(x: frame.midX, y: frame.minY + 1),
                CGPoint(x: frame.midX, y: frame.minY + 15),
                CGPoint(x: frame.minX + 1, y: frame.midY),
            ] {
                #expect(window.hitTest(point, with: nil) === key, "\(point)")
            }
            #expect(!(window.hitTest(CGPoint(x: frame.midX, y: frame.minY - 20), with: nil) is ImmediateKeyGesture.TouchSurface))
            #expect(window.hitTest(CGPoint(x: frame.maxX + 1, y: frame.midY), with: nil) === keys[2])
        }

        @Test func removingSurfaceCancelsPendingPressWithoutCommitting() throws {
            let surface = ImmediateKeyGesture.TouchSurface()
            var cancellations = 0
            var endings = 0
            surface.recognizer.onCancelled = { cancellations += 1 }
            surface.recognizer.onEnded = { endings += 1 }
            surface.recognizer.touchesBegan([Touch()], with: UIEvent())
            ImmediateKeyGesture.dismantleUIView(surface, coordinator: ())
            ImmediateKeyGesture.dismantleUIView(surface, coordinator: ())
            #expect(cancellations == 1)
            #expect(endings == 0)
        }

        @Test func touchDownStartsImmediatelyAndMovesKeepOrigin() throws {
            let recognizer = ImmediateKeyGesture.Recognizer()
            let touch = Touch()
            let event = UIEvent()
            var changes: [KeyPressValue] = []
            recognizer.onChanged = { changes.append($0) }
            recognizer.touchesBegan([touch], with: event)
            #expect(changes.count == 1)
            #expect(changes.first?.location == CGPoint(x: 10, y: 20))
            touch.point = CGPoint(x: 30, y: 40)
            recognizer.touchesMoved([touch], with: event)
            #expect(changes.last?.startLocation == CGPoint(x: 10, y: 20))
            #expect(changes.last?.location == CGPoint(x: 30, y: 40))
        }

        @Test func cancellationDoesNotCommitAndOnlyNotifiesOnce() throws {
            let recognizer = ImmediateKeyGesture.Recognizer()
            let touch = Touch()
            let event = UIEvent()
            var endings = 0
            var cancellations = 0
            recognizer.onEnded = { endings += 1 }
            recognizer.onCancelled = { cancellations += 1 }
            recognizer.touchesBegan([touch], with: event)
            recognizer.touchesCancelled([touch], with: event)
            recognizer.reset()
            recognizer.touchesEnded([touch], with: event)
            #expect(endings == 0)
            #expect(cancellations == 1)
        }

        @Test func resetCancelsActivePressButNotCompletedPress() throws {
            let recognizer = ImmediateKeyGesture.Recognizer()
            let touch = Touch()
            let event = UIEvent()
            var endings = 0
            var cancellations = 0
            recognizer.onEnded = { endings += 1 }
            recognizer.onCancelled = { cancellations += 1 }
            recognizer.touchesBegan([touch], with: event)
            recognizer.touchesEnded([touch], with: event)
            recognizer.reset()
            #expect(endings == 1)
            #expect(cancellations == 0)
            let activeRecognizer = ImmediateKeyGesture.Recognizer()
            activeRecognizer.onCancelled = { cancellations += 1 }
            activeRecognizer.touchesBegan([touch], with: event)
            activeRecognizer.reset()
            #expect(cancellations == 1)
        }

        @Test func additionalTouchDoesNotRestartOrCancelTheTrackedPress() throws {
            let recognizer = ImmediateKeyGesture.Recognizer()
            let first = Touch(), second = Touch()
            let event = UIEvent()
            var changes = 0
            var endings = 0
            var cancellations = 0
            recognizer.onChanged = { _ in changes += 1 }
            recognizer.onEnded = { endings += 1 }
            recognizer.onCancelled = { cancellations += 1 }
            recognizer.touchesBegan([first], with: event)
            recognizer.touchesBegan([second], with: event)
            recognizer.touchesEnded([second], with: event)
            recognizer.touchesCancelled([second], with: event)
            #expect(changes == 1)
            #expect(endings == 0)
            #expect(cancellations == 0)
            recognizer.touchesEnded([first], with: event)
            #expect(endings == 1)
        }

        /// OSが後から付けるタップの認識器だけを止め、ほかの認識器とタッチには影響しないこと
        @Test func suppressorDisablesOnlySystemTapRecognizersAddedLater() {
            final class SystemTap: UITapGestureRecognizer {}
            let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 320, height: 240))
            let view = UIView(frame: window.bounds)
            window.addSubview(view)
            let suppressor = SystemTapSuppressor()
            view.addGestureRecognizer(suppressor)
            let systemTap = SystemTap(), plainTap = UITapGestureRecognizer(), pan = UIPanGestureRecognizer()
            for recognizer in [systemTap, plainTap, pan] { window.addGestureRecognizer(recognizer) }
            #expect(!suppressor.shouldReceive(UIEvent()))
            #expect(!systemTap.isEnabled)
            #expect(plainTap.isEnabled)
            #expect(pan.isEnabled)
        }
    }
}
