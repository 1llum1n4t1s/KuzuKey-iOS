import SwiftUI

struct KeyPressValue {
    var time: Date
    var startLocation: CGPoint
    var location: CGPoint

    init(_ value: DragGesture.Value) {
        time = value.time
        startLocation = value.startLocation
        location = value.location
    }

    init(time: Date, startLocation: CGPoint, location: CGPoint) {
        self.time = time
        self.startLocation = startLocation
        self.location = location
    }
}

@MainActor
struct KeyPressHandlers {
    var onChanged: (KeyPressValue) -> Void
    var onEnded: () -> Void
}

@MainActor
struct KeyPressGestureModifier: ViewModifier {
    var hitSize: CGSize
    var hitOffset: CGSize = .zero
    var flick: KeyPressHandlers
    var linear: KeyPressHandlers
    var onCancelled: () -> Void
    // memberwise initを保つため`private`を付けない
    @GestureState var isTouching = false

    @ViewBuilder
    func body(content: Content) -> some View {
        #if os(iOS)
        if #available(iOS 27.0, *) {
            content.overlay {
                ImmediateKeyGesture(
                    onChanged: { value in
                        flick.onChanged(value)
                        linear.onChanged(value)
                    },
                    onEnded: {
                        flick.onEnded()
                        linear.onEnded()
                    },
                    onCancelled: onCancelled
                )
                .frame(width: hitSize.width, height: hitSize.height)
                .offset(hitOffset)
            }
        } else {
            legacyGesture(content: content)
        }
        #else
        legacyGesture(content: content)
        #endif
    }

    private func legacyGesture(content: Content) -> some View {
        content
            .contentShape(HitArea(size: hitSize, offset: hitOffset))
            .gesture(
            DragGesture(minimumDistance: .zero, coordinateSpace: .global)
                .onChanged { flick.onChanged(KeyPressValue($0)) }
                .onEnded { _ in flick.onEnded() }
                .simultaneously(with:
                    DragGesture(minimumDistance: .zero)
                        .onChanged { linear.onChanged(KeyPressValue($0)) }
                        .onEnded { _ in linear.onEnded() }
                )
                .updating($isTouching) { _, state, _ in state = true }
        )
        // 取り消されると`onEnded`が呼ばれないため、状態の復帰で検出する。
        // 通常の終了でも呼ばれるので、受け手は終了済みなら何もしない。
        .onChange(of: isTouching) { _, isTouching in
            if !isTouching {
                onCancelled()
            }
        }
    }
}

/// キーの枠の外にあるすき間と余白も含めた、押せる範囲。
private struct HitArea: Shape {
    var size: CGSize
    var offset: CGSize

    func path(in rect: CGRect) -> Path {
        Path(CGRect(
            x: rect.midX + offset.width - size.width / 2,
            y: rect.midY + offset.height - size.height / 2,
            width: size.width,
            height: size.height
        ))
    }
}

#if os(iOS)
import UIKit

// iOS 27 can defer zero-distance DragGesture updates near system gestures.
// Give each key a concrete UIKit hit-test surface, including its share of the
// spacing between keys. A recognizer bridged onto the SwiftUI hosting view can
// miss touches near the candidate bar before touchesBegan is ever called.
// Deliver the lifecycle directly from UIKit to preserve immediate touch-down.
struct ImmediateKeyGesture: UIViewRepresentable {
    var onChanged: (KeyPressValue) -> Void
    var onEnded: () -> Void
    var onCancelled: () -> Void

    func makeUIView(context: Context) -> TouchSurface {
        let view = TouchSurface()
        updateUIView(view, context: context)
        return view
    }

    func updateUIView(_ view: TouchSurface, context: Context) {
        view.recognizer.onChanged = onChanged
        view.recognizer.onEnded = onEnded
        view.recognizer.onCancelled = onCancelled
    }

    static func dismantleUIView(_ view: TouchSurface, coordinator: ()) {
        view.recognizer.cancel()
        view.recognizer.isEnabled = false
    }

    final class TouchSurface: UIView {
        let recognizer = Recognizer()

        init() {
            super.init(frame: .zero)
            backgroundColor = .clear
            isOpaque = false
            isMultipleTouchEnabled = true
            recognizer.cancelsTouchesInView = false
            recognizer.delaysTouchesBegan = false
            recognizer.delaysTouchesEnded = false
            addGestureRecognizer(recognizer)
        }

        required init?(coder: NSCoder) {
            fatalError("init(coder:) has not been implemented")
        }
    }

    final class Recognizer: UIGestureRecognizer {
        var onChanged: ((KeyPressValue) -> Void)?
        var onEnded: (() -> Void)?
        var onCancelled: (() -> Void)?
        private var trackedTouch: UITouch?
        private var startLocation: CGPoint = .zero

        // Observe the key's touch without preventing other recognizers.
        override func canPrevent(_ other: UIGestureRecognizer) -> Bool { false }
        override func canBePrevented(by other: UIGestureRecognizer) -> Bool { false }

        override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
            guard trackedTouch == nil, let touch = touches.first else {
                return
            }
            trackedTouch = touch
            startLocation = touch.location(in: nil)
            onChanged?(KeyPressValue(time: Date(), startLocation: startLocation, location: startLocation))
            state = .began
        }

        override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent) {
            guard let touch = trackedTouch, touches.contains(touch) else {
                return
            }
            onChanged?(KeyPressValue(time: Date(), startLocation: startLocation, location: touch.location(in: nil)))
            state = .changed
        }

        override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent) {
            guard let touch = trackedTouch, touches.contains(touch) else {
                return
            }
            trackedTouch = nil
            onEnded?()
            state = .ended
        }

        override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent) {
            guard let touch = trackedTouch, touches.contains(touch) else {
                return
            }
            cancel()
            state = .cancelled
        }

        override func reset() {
            cancel()
            super.reset()
        }

        fileprivate func cancel() {
            guard trackedTouch != nil else {
                return
            }
            trackedTouch = nil
            onCancelled?()
        }
    }
}

#endif
