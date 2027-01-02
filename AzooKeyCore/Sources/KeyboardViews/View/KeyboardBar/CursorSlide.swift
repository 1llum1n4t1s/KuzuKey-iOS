import CoreGraphics

struct CursorSlide: Equatable {
    private var line = CursorBarState()
    private var drag: CursorDrag?
    private var awaitsLineChange = false

    init(text: VariableStates.SurroundingText) {
        updateLine(text)
    }

    mutating func advance(to x: CGFloat) -> Int {
        guard var drag else {
            self.drag = CursorDrag(x: x)
            return 0
        }
        let steps = drag.advance(to: x)
        self.drag = drag
        return -steps
    }

    @MainActor
    mutating func move<Extension: ApplicationSpecificKeyboardViewExtension>(_ count: Int, action: UserActionManager, variableStates: VariableStates, extension _: Extension.Type) {
        guard count != 0 else {
            return
        }
        let step: CursorBarState.Step = if variableStates.surroundingText.centerText.isEmpty {
            line.step(count)
        } else {
            .init(distance: count.signum(), leavesLine: true)
        }
        awaitsLineChange = step.leavesLine
        if !step.leavesLine {
            KeyboardFeedback<Extension>.slideTick()
        }
        action.registerActions([.moveCursor(step.distance)], variableStates: variableStates)
    }

    mutating func crossesLine(to text: VariableStates.SurroundingText) -> Bool {
        if awaitsLineChange {
            let changes = updateLine(text)
            awaitsLineChange = !changes
            return changes
        }
        if !line.showsSameLine(leftText: text.leftSideText + text.centerText, rightText: text.rightSideText) {
            updateLine(text)
        }
        return false
    }

    @discardableResult
    private mutating func updateLine(_ text: VariableStates.SurroundingText) -> Bool {
        line.updateLine(leftText: text.leftSideText + text.centerText, rightText: text.rightSideText)
    }
}
