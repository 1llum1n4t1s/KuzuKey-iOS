import Foundation
@testable import KeyboardViews
import Testing

struct KeyboardResizeFrameTests {
    private let bounds = KeyboardResizeBounds(containerWidth: 400, defaultHeight: 280, maximumHeight: 420)

    private func frame(width: CGFloat = 300, height: CGFloat = 280, x: CGFloat = 0, bottomOffset: CGFloat = 0) -> KeyboardResizeFrame {
        .init(size: .init(width: width, height: height), x: x, bottomOffset: bottomOffset)
    }

    private func drag(_ handle: KeyboardResizeBounds.Handle, _ start: KeyboardResizeFrame, x: CGFloat = 0, y: CGFloat = 0) -> KeyboardResizeFrame {
        bounds.frame(dragging: handle, from: start, by: .init(width: x, height: y))
    }

    @Test func topHandleKeepsTheBottomAndStopsAtTheLimits() {
        #expect(drag(.top, frame(bottomOffset: 40), y: -50) == frame(height: 330, bottomOffset: 40))
        #expect(drag(.top, frame(bottomOffset: 40), y: -500) == frame(height: 380, bottomOffset: 40))
        #expect(drag(.top, frame(), y: 500) == frame(height: 140))
    }

    @Test func topHandleSnapsToTheDefaultHeight() {
        #expect(drag(.top, frame(height: 330), y: 45).size.height == 280)
        #expect(drag(.top, frame(height: 330), y: 30).size.height == 300)
    }

    @Test func sideHandlesKeepTheOppositeEdge() {
        #expect(drag(.left, frame(), x: 40) == frame(width: 260, x: 20))
        #expect(drag(.right, frame(), x: -40) == frame(width: 260, x: -20))
    }

    @Test func sideHandlesStopAtTheMinimumWidthAndSnapToTheEdges() {
        #expect(drag(.left, frame(), x: 1_000) == frame(width: 120, x: 90))
        #expect(drag(.right, frame(), x: -1_000) == frame(width: 120, x: -90))
        #expect(drag(.left, frame(), x: -45) == frame(width: 350, x: -25))
        #expect(drag(.right, frame(), x: 1_000) == frame(width: 350, x: 25))
    }

    @Test func bodyMovesInsideTheRegionWithoutChangingTheSize() {
        #expect(drag(.body, frame(), x: 30, y: -60) == frame(x: 30, bottomOffset: 60))
        #expect(drag(.body, frame(), x: -1_000, y: -1_000) == frame(x: -50, bottomOffset: 140))
        #expect(drag(.body, frame(x: 30, bottomOffset: 60), x: -25, y: 55) == frame())
    }

    @Test func storedFrameOutsideTheRegionIsBroughtBack() {
        // 以前の版では、半分まで画面の外へ出した位置を保存できた
        let stored = frame(x: 150)
        let result = drag(.left, stored, x: 0)
        #expect(result == frame(x: 50))
        #expect(drag(.body, stored).x == 50)
    }

    @Test func fittedKeepsTheMinimumWidthAndTheRegion() {
        #expect(drag(.left, frame(width: 120, x: -200)) == frame(width: 120, x: -140))
        #expect(drag(.right, frame(width: 120, x: 200)) == frame(width: 120, x: 140))
        #expect(bounds.fitted(frame(height: 400, bottomOffset: 100)) == frame(height: 400, bottomOffset: 20))
        #expect(bounds.fitted(frame(height: 600, bottomOffset: 100)) == frame(height: 420))
        #expect(bounds.fitted(frame(x: 30, bottomOffset: 40)) == frame(x: 30, bottomOffset: 40))
    }

    @Test func alignmentKeepsANarrowedWidth() {
        let full = bounds.defaultFrame
        let left = bounds.frame(full, aligned: .left)
        #expect(left.size.width < 400)
        #expect(bounds.alignment(of: left) == .left)
        let right = bounds.frame(frame(width: 250), aligned: .right)
        #expect(right == frame(width: 250, x: 75))
        #expect(bounds.alignment(of: right) == .right)
        #expect(bounds.frame(right, aligned: .full) == full)
        #expect(bounds.alignment(of: frame()) == nil)
    }

    @Test func onlyTheUnchangedFrameIsDefault() {
        #expect(bounds.isDefault(bounds.defaultFrame))
        #expect(!bounds.isDefault(frame()))
        #expect(!bounds.isDefault(frame(width: 400, height: 300)))
        #expect(!bounds.isDefault(frame(width: 400, bottomOffset: 20)))
    }

    @Test func regionKeepsTheCurrentHeightAndStaysOnTheScreen() {
        let toolbar = KeyboardResizeBounds.toolbarHeight
        #expect(KeyboardResizeBounds.regionHeight(currentHeight: 280, defaultHeight: 280, screenHeight: 874) == toolbar + 420)
        #expect(KeyboardResizeBounds.regionHeight(currentHeight: 280, defaultHeight: 280, screenHeight: 400) == 360)
        #expect(KeyboardResizeBounds.regionHeight(currentHeight: 500, defaultHeight: 280, screenHeight: 874) == toolbar + 500)
        #expect(KeyboardResizeBounds.regionHeight(currentHeight: 396, defaultHeight: 268, screenHeight: 390) == 351)
    }
}
