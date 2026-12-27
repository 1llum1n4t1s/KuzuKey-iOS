import CoreGraphics
@testable import KeyboardViews
import XCTest

final class KeyboardResizeFrameTests: XCTestCase {
    private let bounds = KeyboardResizeBounds(containerWidth: 400, defaultHeight: 280, maximumHeight: 420)

    private func frame(width: CGFloat = 300, height: CGFloat = 280, x: CGFloat = 0, bottomOffset: CGFloat = 0) -> KeyboardResizeFrame {
        .init(size: .init(width: width, height: height), x: x, bottomOffset: bottomOffset)
    }

    private func drag(_ handle: KeyboardResizeBounds.Handle, _ start: KeyboardResizeFrame, x: CGFloat = 0, y: CGFloat = 0) -> KeyboardResizeFrame {
        bounds.frame(dragging: handle, from: start, by: .init(width: x, height: y))
    }

    func test_topHandleKeepsTheBottomAndStopsAtTheLimits() {
        XCTAssertEqual(drag(.top, frame(bottomOffset: 40), y: -50), frame(height: 330, bottomOffset: 40))
        XCTAssertEqual(drag(.top, frame(bottomOffset: 40), y: -500), frame(height: 380, bottomOffset: 40))
        XCTAssertEqual(drag(.top, frame(), y: 500), frame(height: 140))
    }

    func test_topHandleSnapsToTheDefaultHeight() {
        XCTAssertEqual(drag(.top, frame(height: 330), y: 45).size.height, 280)
        XCTAssertEqual(drag(.top, frame(height: 330), y: 30).size.height, 300)
    }

    func test_sideHandlesKeepTheOppositeEdge() {
        XCTAssertEqual(drag(.left, frame(), x: 40), frame(width: 260, x: 20))
        XCTAssertEqual(drag(.right, frame(), x: -40), frame(width: 260, x: -20))
    }

    func test_sideHandlesStopAtTheMinimumWidthAndSnapToTheEdges() {
        XCTAssertEqual(drag(.left, frame(), x: 1_000), frame(width: 120, x: 90))
        XCTAssertEqual(drag(.right, frame(), x: -1_000), frame(width: 120, x: -90))
        XCTAssertEqual(drag(.left, frame(), x: -45), frame(width: 350, x: -25))
        XCTAssertEqual(drag(.right, frame(), x: 1_000), frame(width: 350, x: 25))
    }

    func test_bodyMovesInsideTheRegionWithoutChangingTheSize() {
        XCTAssertEqual(drag(.body, frame(), x: 30, y: -60), frame(x: 30, bottomOffset: 60))
        XCTAssertEqual(drag(.body, frame(), x: -1_000, y: -1_000), frame(x: -50, bottomOffset: 140))
        XCTAssertEqual(drag(.body, frame(x: 30, bottomOffset: 60), x: -25, y: 55), frame())
    }

    func test_storedFrameOutsideTheRegionIsBroughtBack() {
        // 以前の版では、半分まで画面の外へ出した位置を保存できた
        let stored = frame(x: 150)
        let result = drag(.left, stored, x: 0)
        XCTAssertEqual(result, frame(x: 50))
        XCTAssertEqual(drag(.body, stored).x, 50)
    }

    func test_fittedKeepsTheMinimumWidthAndTheRegion() {
        XCTAssertEqual(drag(.left, frame(width: 120, x: -200)), frame(width: 120, x: -140))
        XCTAssertEqual(drag(.right, frame(width: 120, x: 200)), frame(width: 120, x: 140))
        XCTAssertEqual(bounds.fitted(frame(height: 400, bottomOffset: 100)), frame(height: 400, bottomOffset: 20))
        XCTAssertEqual(bounds.fitted(frame(height: 600, bottomOffset: 100)), frame(height: 420))
        XCTAssertEqual(bounds.fitted(frame(x: 30, bottomOffset: 40)), frame(x: 30, bottomOffset: 40))
    }

    func test_alignmentKeepsANarrowedWidth() {
        let full = bounds.defaultFrame
        let left = bounds.frame(full, aligned: .left)
        XCTAssertLessThan(left.size.width, 400)
        XCTAssertEqual(bounds.alignment(of: left), .left)
        let right = bounds.frame(frame(width: 250), aligned: .right)
        XCTAssertEqual(right, frame(width: 250, x: 75))
        XCTAssertEqual(bounds.alignment(of: right), .right)
        XCTAssertEqual(bounds.frame(right, aligned: .full), full)
        XCTAssertNil(bounds.alignment(of: frame()))
    }

    func test_onlyTheUnchangedFrameIsDefault() {
        XCTAssertTrue(bounds.isDefault(bounds.defaultFrame))
        XCTAssertFalse(bounds.isDefault(frame()))
        XCTAssertFalse(bounds.isDefault(frame(width: 400, height: 300)))
        XCTAssertFalse(bounds.isDefault(frame(width: 400, bottomOffset: 20)))
    }

    func test_regionKeepsTheCurrentHeightAndStaysOnTheScreen() {
        let toolbar = KeyboardResizeBounds.toolbarHeight
        XCTAssertEqual(KeyboardResizeBounds.regionHeight(currentHeight: 280, defaultHeight: 280, screenHeight: 874), toolbar + 420)
        XCTAssertEqual(KeyboardResizeBounds.regionHeight(currentHeight: 280, defaultHeight: 280, screenHeight: 400), 360)
        XCTAssertEqual(KeyboardResizeBounds.regionHeight(currentHeight: 500, defaultHeight: 280, screenHeight: 874), toolbar + 500)
        XCTAssertEqual(KeyboardResizeBounds.regionHeight(currentHeight: 396, defaultHeight: 268, screenHeight: 390), 351)
    }
}
