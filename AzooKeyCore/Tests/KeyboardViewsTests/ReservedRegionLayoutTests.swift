import Foundation
@testable import KeyboardViews
import SwiftUIUtils
import Testing

struct ReservedRegionLayoutTests {
    @Test func barKeepsAllControlsInOneUnobstructedRectangle() {
        let bounds = CGRect(x: 0, y: 0, width: 760, height: 56)
        let fold = CGRect(x: 360, y: -20, width: 40, height: 100)
        #expect(AvailableLayoutRegion.largest(in: bounds, avoiding: [fold]) == CGRect(x: 0, y: 0, width: 360, height: 56))
    }

    @Test func multipleAndOverlappingRegionsDoNotCoverControls() {
        let bounds = CGRect(x: 0, y: 0, width: 1_024, height: 214)
        let obstacles = [
            CGRect(x: 500, y: -50, width: 30, height: 400),
            CGRect(x: 900, y: 0, width: 200, height: 60),
            CGRect(x: 510, y: 0, width: 30, height: 300),
        ]
        let frame = AvailableLayoutRegion.largest(in: bounds, avoiding: obstacles)
        #expect(bounds.contains(frame))
        assertSafe([frame], obstacles: obstacles)
    }

    @Test func invalidAndOutsideRegionsAreIgnored() {
        let bounds = CGRect(x: 0, y: 0, width: 760, height: 56)
        let regions = [
            CGRect.null, CGRect.infinite, .zero,
            CGRect(x: CGFloat.nan, y: 0, width: 50, height: 56),
            CGRect(x: 800, y: 0, width: 20, height: 56),
        ]
        #expect(AvailableLayoutRegion.largest(in: bounds, avoiding: regions) == bounds)
        #expect(AvailableLayoutRegion.largest(in: .zero, avoiding: []) == .zero)
    }

    @Test func horizontalFoldSelectsAFullWidthAreaInsteadOfCrossingTheFold() {
        let bounds = CGRect(x: 0, y: 0, width: 760, height: 500)
        let fold = CGRect(x: -10, y: 200, width: 780, height: 40)
        #expect(AvailableLayoutRegion.largest(in: bounds, avoiding: [fold]) == CGRect(x: 0, y: 240, width: 760, height: 260))
    }

    @Test func fullyCoveredBoundsHaveNoInteractionArea() {
        let bounds = CGRect(x: 0, y: 0, width: 760, height: 56)
        #expect(AvailableLayoutRegion.largest(in: bounds, avoiding: [bounds]) == .zero)
    }

    private func assertSafe(_ frames: [CGRect], obstacles: [CGRect], sourceLocation: SourceLocation = #_sourceLocation) {
        for frame in frames {
            #expect(frame.width > 0, sourceLocation: sourceLocation)
            #expect(frame.height > 0, sourceLocation: sourceLocation)
            for obstacle in obstacles {
                let overlap = frame.intersection(obstacle)
                #expect(overlap.isNull || overlap.isEmpty, "Control overlaps reserved region", sourceLocation: sourceLocation)
            }
        }
    }
}
