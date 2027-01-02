import SwiftUI

struct CursorSlideArea<Extension: ApplicationSpecificKeyboardViewExtension, Content: View>: View {
    @Environment(VariableStates.self) private var variableStates
    @Environment(\.userActionManager) private var action
    @ViewBuilder let content: Content

    @GestureState private var isTouching = false
    @State private var slide: CursorSlide?

    private var slideGesture: some Gesture {
        DragGesture(minimumDistance: 0, coordinateSpace: .global)
            .updating($isTouching) { _, isTouching, _ in
                isTouching = true
            }
            .onChanged { value in
                if slide == nil {
                    slide = CursorSlide(text: variableStates.surroundingText)
                    variableStates.isSlidingCursor = true
                    KeyboardFeedback<Extension>.prepareSlideTick()
                }
                guard variableStates.isSlidingCursor, var slide else {
                    return
                }
                let count = slide.advance(to: value.location.x)
                slide.move(count, action: action, variableStates: variableStates, extension: Extension.self)
                self.slide = slide
            }
            .onEnded { _ in
                endSlide()
            }
    }

    private func endSlide() {
        guard slide != nil else {
            return
        }
        slide = nil
        variableStates.isSlidingCursor = false
    }

    private func adjust(_ count: Int) {
        var slide = CursorSlide(text: variableStates.surroundingText)
        slide.move(count, action: action, variableStates: variableStates, extension: Extension.self)
    }

    var body: some View {
        content
            .contentShape(Rectangle())
            .gesture(slideGesture)
            .onChange(of: isTouching) { _, isTouching in
                if !isTouching {
                    endSlide()
                }
            }
            .onChange(of: variableStates.surroundingText) { _, text in
                if slide?.crossesLine(to: text) == true {
                    KeyboardFeedback<Extension>.slideTick()
                }
            }
            .onDisappear {
                endSlide()
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("カーソル移動")
            .accessibilityAdjustableAction { direction in
                switch direction {
                case .increment: adjust(1)
                case .decrement: adjust(-1)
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

struct CursorSlideHintModifier<Extension: ApplicationSpecificKeyboardViewExtension>: ViewModifier {
    let height: CGFloat
    @Environment(VariableStates.self) private var variableStates
    @Environment(Extension.Theme.self) private var theme

    func body(content: Content) -> some View {
        content
            .opacity(variableStates.isSlidingCursor ? 0 : 1)
            .overlay {
                if variableStates.isSlidingCursor {
                    Text("ドラッグ ◁ ▷ で移動")
                        .font(.system(size: height * 0.4))
                        .foregroundStyle(theme.resultTextColor.color)
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
            }
    }
}
