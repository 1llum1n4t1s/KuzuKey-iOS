@testable import KeyboardViews
import Testing

struct VariationsViewDirectionTests {
    @Test func automaticUsesRightAtLeadingEdge() {
        #expect(
            VariationsViewDirection.automatic(
                position: .init(x: 0, y: 0),
                variationCount: 4,
                horizontalKeyCount: 10
            ) == .right
        )
    }

    @Test func automaticUsesLeftAtTrailingEdge() {
        #expect(
            VariationsViewDirection.automatic(
                position: .init(x: 9, y: 0),
                variationCount: 4,
                horizontalKeyCount: 10
            ) == .left
        )
    }

    @Test func automaticCentersThreeVariationsAtSampleKeyPosition() {
        #expect(
            VariationsViewDirection.automatic(
                position: .init(x: 8, y: 0),
                variationCount: 3,
                horizontalKeyCount: 10
            ) == .center
        )
    }

    @Test func automaticUsesCenterWhenVariationsFit() {
        #expect(
            VariationsViewDirection.automatic(
                position: .init(x: 4, y: 0),
                variationCount: 4,
                horizontalKeyCount: 10
            ) == .center
        )
    }

    @Test func automaticAccountsForWideKeys() {
        #expect(
            VariationsViewDirection.automatic(
                position: .init(x: 7.2, y: 0, width: 2.8),
                variationCount: 6,
                horizontalKeyCount: 10
            ) == .left
        )
    }

    @Test func automaticMinimizesOverflowWhenNoDirectionFits() {
        #expect(
            VariationsViewDirection.automatic(
                position: .init(x: 0, y: 0),
                variationCount: 12,
                horizontalKeyCount: 10
            ) == .right
        )
        #expect(
            VariationsViewDirection.automatic(
                position: .init(x: 4.5, y: 0),
                variationCount: 12,
                horizontalKeyCount: 10
            ) == .center
        )
    }
}
