@testable import KeyboardViews
import XCTest

final class TabDependentDesignTests: XCTestCase {
    private let interfaceSize = CGSize(width: 1_000, height: 300)

    private func design(
        horizontalKeyCount: CGFloat = 10,
        verticalKeyCount: CGFloat = 4,
        orientation: KeyboardOrientation,
        idiom: KeyboardLayoutIdiom = .phone,
        size: CGSize? = nil
    ) -> TabDependentDesign {
        TabDependentDesign(
            width: horizontalKeyCount,
            height: verticalKeyCount,
            interfaceSize: size ?? interfaceSize,
            layoutContext: KeyboardLayoutContext(
                containerWidth: (size ?? interfaceSize).width,
                orientation: orientation,
                idiom: idiom
            )
        )
    }

    func test_horizontalSizingKeepsTenKeyRatiosForLargerLayouts() {
        for orientation in [KeyboardOrientation.vertical, .horizontal] {
            let tenKeyDesign = design(horizontalKeyCount: 10, orientation: orientation)
            let twentyKeyDesign = design(horizontalKeyCount: 20, orientation: orientation)

            XCTAssertEqual(
                tenKeyDesign.keyViewWidth * 10,
                twentyKeyDesign.keyViewWidth * 20,
                accuracy: 0.001
            )
            XCTAssertEqual(
                tenKeyDesign.horizontalSpacing * 9,
                twentyKeyDesign.horizontalSpacing * 19,
                accuracy: 0.001
            )
            XCTAssertEqual(tenKeyDesign.keysWidth, twentyKeyDesign.keysWidth, accuracy: 0.001)
        }
    }

    func test_horizontalSizingPreservesExistingFormulaBelowTenKeysOnPad() {
        let verticalDesign = design(horizontalKeyCount: 5, orientation: .vertical, idiom: .pad)
        let horizontalDesign = design(horizontalKeyCount: 5, orientation: .horizontal, idiom: .pad)
        let keyCount: CGFloat = 5
        let verticalKeyWidth = interfaceSize.width / keyCount * (5 / (5.1 + keyCount / 10))
        let verticalSpacing = (interfaceSize.width - verticalKeyWidth * keyCount) / (keyCount - 1)
            * ((5 + keyCount) / (7.5 + keyCount))
        let horizontalKeyWidth = interfaceSize.width / keyCount * (10 / (10.2 + keyCount * 0.28))
        let horizontalSpacing = (interfaceSize.width - horizontalKeyWidth * keyCount) / (keyCount - 1)
            * ((8 + keyCount) / (10 + keyCount * 1.3))

        XCTAssertEqual(verticalDesign.keyViewWidth, verticalKeyWidth, accuracy: 0.001)
        XCTAssertEqual(verticalDesign.horizontalSpacing, verticalSpacing, accuracy: 0.001)
        XCTAssertEqual(horizontalDesign.keyViewWidth, horizontalKeyWidth, accuracy: 0.001)
        XCTAssertEqual(horizontalDesign.horizontalSpacing, horizontalSpacing, accuracy: 0.001)
    }

    @MainActor func test_verticalSizingKeepsFourKeyRatiosForLargerLayouts() {
        for orientation in [KeyboardOrientation.vertical, .horizontal] {
            let fourKeyDesign = design(verticalKeyCount: 4, orientation: orientation)
            let eightKeyDesign = design(verticalKeyCount: 8, orientation: orientation)

            XCTAssertEqual(
                fourKeyDesign.keyViewHeight * 4,
                eightKeyDesign.keyViewHeight * 8,
                accuracy: 0.001
            )
            XCTAssertEqual(
                fourKeyDesign.verticalSpacing * 3,
                eightKeyDesign.verticalSpacing * 7,
                accuracy: 0.001
            )
        }
    }

    func test_verticalSpacingPreservesExistingFormulaUpToFourKeysOnPad() {
        let verticalDesign = design(verticalKeyCount: 3, orientation: .vertical, idiom: .pad)
        let horizontalDesign = design(verticalKeyCount: 3, orientation: .horizontal, idiom: .pad)

        XCTAssertEqual(verticalDesign.verticalSpacing, interfaceSize.width / 50, accuracy: 0.001)
        XCTAssertEqual(horizontalDesign.verticalSpacing, interfaceSize.width / 107, accuracy: 0.001)
    }

    /// iPhone 17 Pro（幅402pt）で測ったiOS標準のキーボードの寸法と一致すること
    @MainActor func test_phoneSpacingMatchesSystemKeyboard() {
        let size = CGSize(width: 402, height: 260)
        let flick = design(horizontalKeyCount: 5, orientation: .vertical, size: size)
        XCTAssertEqual(flick.horizontalSpacing, 6, accuracy: 0.001)
        XCTAssertEqual(flick.verticalSpacing, 7, accuracy: 0.001)
        XCTAssertEqual(flick.keyViewWidth, 72.6, accuracy: 0.1)
        XCTAssertEqual(flick.keyViewHeight, 47, accuracy: 0.1)
        XCTAssertEqual(flick.keysHeight, 209, accuracy: 0.1)

        let qwerty = design(horizontalKeyCount: 10, orientation: .vertical, size: size)
        XCTAssertEqual(qwerty.horizontalSpacing, 6, accuracy: 0.001)
        XCTAssertEqual(qwerty.verticalSpacing, 11, accuracy: 0.001)
        XCTAssertEqual(qwerty.keyViewWidth, 33.5, accuracy: 0.1)

        let landscape = design(horizontalKeyCount: 10, orientation: .horizontal, size: CGSize(width: 874, height: 186))
        XCTAssertEqual(landscape.horizontalSpacing, 6, accuracy: 0.001)
        XCTAssertEqual(landscape.verticalSpacing, 7, accuracy: 0.001)
    }

    @MainActor func test_hitFramesCoverMarginsAndGaps() throws {
        for columns in [CGFloat(5), 10] {
            let tabDesign = design(horizontalKeyCount: columns, orientation: .vertical, size: CGSize(width: 402, height: 260))
            var edge = -(402 - tabDesign.keysWidth) / 2
            for index in 0 ..< Int(columns) {
                let x = CGFloat(index)
                let frame = CGRect(
                    x: (tabDesign.keyViewWidth + tabDesign.horizontalSpacing) * x,
                    y: 0,
                    width: tabDesign.keyViewWidth,
                    height: tabDesign.keyViewHeight
                )
                let hitFrame = tabDesign.hitFrame(keyFrame: frame, position: .init(x: x, y: 0))
                XCTAssertEqual(hitFrame.minX, edge, accuracy: 0.001)
                XCTAssertEqual(hitFrame.minY, 0, accuracy: 0.001)
                XCTAssertEqual(hitFrame.maxY, frame.maxY + tabDesign.verticalSpacing / 2, accuracy: 0.001)
                edge = hitFrame.maxX
            }
            XCTAssertEqual(edge, tabDesign.keysWidth + (402 - tabDesign.keysWidth) / 2, accuracy: 0.001)
        }
    }

    func test_variationSelectionFollowsFinger() {
        let tabDesign = design(orientation: .vertical, size: CGSize(width: 402, height: 260))
        let pitch = tabDesign.keyViewWidth + tabDesign.horizontalSpacing
        let variations = (0 ..< 5).map { QwertyVariationsModel.VariationElement(label: .text("\($0)"), actions: []) }
        for (direction, keyIndex) in [(VariationsViewDirection.left, 4), (.center, 2), (.right, 0)] {
            let model = QwertyVariationsModel(variations, direction: direction)
            for index in 0 ..< 5 {
                XCTAssertEqual(model.getSelection(dx: pitch * CGFloat(index - keyIndex), tabDesign: tabDesign), index)
            }
        }
    }

    func test_keyFontSizeMatchesSystemKeyboard() {
        func size(_ text: String, _ strategy: Design.Fonts.LabelFontSizeStrategy = .large, _ orientation: KeyboardOrientation = .vertical) -> CGFloat {
            Design.fonts.standardKeyFontSize(for: text, strategy: strategy, orientation: orientation)
        }
        XCTAssertEqual(size("あ"), 23)
        XCTAssertEqual(size("、。?!"), 23)
        XCTAssertEqual(size("空白"), 16)
        XCTAssertEqual(size("ABC"), 17)
        XCTAssertEqual(size("q"), 25)
        XCTAssertEqual(size("Q"), 22)
        XCTAssertEqual(size("1"), 22)
        XCTAssertEqual(size("1", .medium), 20)
        XCTAssertEqual(size("q", .large, .horizontal), 22)
        XCTAssertEqual(size("Q", .large, .horizontal), 19)
    }
}
