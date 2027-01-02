import CoreGraphics
@testable import KeyboardViews
import Testing

@Suite struct CursorBarStateTests {
    private func makeState(left: String, right: String) -> CursorBarState {
        var state = CursorBarState()
        state.updateItemCount(viewWidth: 100, itemWidth: 10)
        state.updateLine(leftText: left, rightText: right)
        return state
    }

    @Test func stepStopsAtBothEndsOfTheLine() {
        var state = makeState(left: "あい", right: "う")
        #expect(state.step(-5) == .init(distance: -2, leavesLine: false))
        #expect(state.centerIndex == 0)
        #expect(state.step(5) == .init(distance: 3, leavesLine: false))
        #expect(state.centerIndex == 3)
    }

    @Test func stepBeyondTheLineKeepsThePosition() {
        var state = makeState(left: "あい", right: "")
        #expect(state.step(3) == .init(distance: 1, leavesLine: true))
        #expect(state.centerIndex == 2)
        #expect(state.step(-1) == .init(distance: -1, leavesLine: false))
        #expect(state.centerIndex == 1)
    }

    @Test func sameLineIsRecognizedAfterMoving() {
        let state = makeState(left: "あい", right: "う")
        #expect(state.showsSameLine(leftText: "あ", rightText: "いう"))
        #expect(!state.showsSameLine(leftText: "あ", rightText: "う"))
    }

    @Test func dragMovesOneCharacterPerWidthAndFollowsFastSwipes() {
        var drag = CursorDrag(x: 100)
        #expect(drag.advance(to: 100 - CursorDrag.pointsPerCharacter / 2) == 0)
        #expect(drag.advance(to: 100 - CursorDrag.pointsPerCharacter) == 1)
        #expect(drag.advance(to: 100 - CursorDrag.pointsPerCharacter * 5) == 4)
        #expect(drag.advance(to: 100) == -5)
    }

    @Test func dragDoesNotFlickerAroundTheBoundary() {
        var drag = CursorDrag(x: 0)
        let width = CursorDrag.pointsPerCharacter
        #expect(drag.advance(to: -width * 0.65) == 1)
        #expect(drag.advance(to: -width * 0.5) == 0)
        #expect(drag.advance(to: -width * 0.65) == 0)
    }
}
