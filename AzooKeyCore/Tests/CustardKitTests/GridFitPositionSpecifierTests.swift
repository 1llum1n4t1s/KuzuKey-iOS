@testable import CustardKit
import Testing

struct GridFitPositionSpecifierTests {
    private let bounds = GridFitPositionSpecifier(
        x: 0,
        y: 0,
        width: 5,
        height: 4
    )

    @Test func intersectsWhenFullyInsideBounds() {
        #expect(
            GridFitPositionSpecifier(x: 1, y: 1).intersects(bounds)
        )
    }

    @Test func intersectsWhenPartiallyOutsideBounds() {
        #expect(
            GridFitPositionSpecifier(
                x: -0.5,
                y: 3.5,
                width: 1,
                height: 1
            ).intersects(bounds)
        )
    }

    @Test func doesNotIntersectWhenFullyOutsideBounds() {
        #expect(
            !GridFitPositionSpecifier(x: 5, y: 0).intersects(bounds)
        )
        #expect(
            !GridFitPositionSpecifier(x: -1, y: 0).intersects(bounds)
        )
        #expect(
            !GridFitPositionSpecifier(x: 0, y: 4).intersects(bounds)
        )
        #expect(
            !GridFitPositionSpecifier(x: 0, y: -1).intersects(bounds)
        )
    }
}
