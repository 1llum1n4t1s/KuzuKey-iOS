import SwiftUI

struct CursorSlideArea<Extension: ApplicationSpecificKeyboardViewExtension, Content: View>: View {
    @Environment(VariableStates.self) private var variableStates
    @Environment(\.userActionManager) private var action
    @Binding var isSliding: Bool
    var onTap: () -> Void = {}
    @ViewBuilder let content: Content

    @GestureState private var isTouching = false
    @State private var drag: CursorDrag?
    @State private var line = CursorBarState()
    @State private var awaitsLineChange = false

    private var slideGesture: some Gesture {
        DragGesture(minimumDistance: 0, coordinateSpace: .global)
            .updating($isTouching) { _, isTouching, _ in
                isTouching = true
            }
            .onChanged { value in
                if var drag {
                    let steps = drag.advance(to: value.location.x)
                    self.drag = drag
                    move(-steps)
                } else if value.startLocation.distance(to: value.location) > CursorDrag.activationDistance {
                    drag = CursorDrag(x: value.location.x)
                }
            }
            .onEnded { _ in
                if drag == nil {
                    onTap()
                }
            }
    }

    private func startTouch() {
        drag = nil
        awaitsLineChange = false
        updateLine()
        KeyboardFeedback<Extension>.prepareSlideTick()
    }

    private func move(_ count: Int) {
        guard count != 0 else {
            return
        }
        let step: CursorBarState.Step
        if variableStates.surroundingText.centerText.isEmpty {
            step = line.step(count)
        } else {
            step = .init(distance: count.signum(), leavesLine: true)
        }
        awaitsLineChange = step.leavesLine
        if !step.leavesLine {
            KeyboardFeedback<Extension>.slideTick()
        }
        action.registerAction(.moveCursor(step.distance), variableStates: variableStates)
    }

    @discardableResult
    private func updateLine() -> Bool {
        let text = variableStates.surroundingText
        return line.updateLine(leftText: text.leftSideText + text.centerText, rightText: text.rightSideText)
    }

    private func surroundingTextDidChange() {
        let text = variableStates.surroundingText
        if awaitsLineChange {
            if updateLine() {
                awaitsLineChange = false
                KeyboardFeedback<Extension>.slideTick()
            }
        } else if !line.showsSameLine(leftText: text.leftSideText + text.centerText, rightText: text.rightSideText) {
            updateLine()
        }
    }

    var body: some View {
        content
            .contentShape(Rectangle())
            .gesture(slideGesture)
            .onChange(of: isTouching) { _, isTouching in
                if isTouching {
                    startTouch()
                } else {
                    drag = nil
                }
                isSliding = isTouching
            }
            .onChange(of: variableStates.surroundingText) { _, _ in
                surroundingTextDidChange()
            }
            .onDisappear {
                isSliding = false
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("カーソル移動")
            .accessibilityAdjustableAction { direction in
                updateLine()
                switch direction {
                case .increment: move(1)
                case .decrement: move(-1)
                @unknown default: break
                }
            }
    }
}

struct CursorSlideKnob: View {
    let size: CGFloat

    var body: some View {
        HStack(spacing: size * 0.2) {
            Image(systemName: "chevron.left")
            Image(systemName: "circle.fill")
            Image(systemName: "chevron.right")
        }
        .font(.system(size: size * 0.6, weight: .semibold))
    }
}

struct CursorSlideHint: View {
    let size: CGFloat

    var body: some View {
        Text("ドラッグ ◁ ▷ で移動")
            .font(.system(size: size))
            .lineLimit(1)
            .minimumScaleFactor(0.5)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

struct CursorSlideBar<Extension: ApplicationSpecificKeyboardViewExtension>: View {
    @Environment(Extension.Theme.self) private var theme
    let height: CGFloat
    @State private var isSliding = false

    var body: some View {
        CursorSlideArea<Extension, _>(isSliding: $isSliding) {
            ZStack {
                if isSliding {
                    CursorSlideHint(size: height * 0.4)
                } else {
                    CursorSlideKnob(size: height * 0.5)
                }
            }
            .foregroundStyle(theme.resultTextColor.color)
            .frame(maxWidth: .infinity)
            .frame(height: height)
        }
    }
}
