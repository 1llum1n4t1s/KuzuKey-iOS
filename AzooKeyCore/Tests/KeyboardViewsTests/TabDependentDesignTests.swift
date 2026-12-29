import Foundation
@testable import KeyboardViews
import Testing

struct TabDependentDesignTests {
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

    @Test func horizontalSizingKeepsTenKeyRatiosForLargerLayouts() {
        for orientation in [KeyboardOrientation.vertical, .horizontal] {
            let tenKeyDesign = design(horizontalKeyCount: 10, orientation: orientation)
            let twentyKeyDesign = design(horizontalKeyCount: 20, orientation: orientation)

            #expect(
                abs(tenKeyDesign.keyViewWidth * 10 - twentyKeyDesign.keyViewWidth * 20) <= 0.001
            )
            #expect(
                abs(tenKeyDesign.horizontalSpacing * 9 - twentyKeyDesign.horizontalSpacing * 19) <= 0.001
            )
            #expect(abs(tenKeyDesign.keysWidth - twentyKeyDesign.keysWidth) <= 0.001)
        }
    }

    @MainActor @Test func verticalSizingKeepsFourKeyRatiosForLargerLayouts() {
        for orientation in [KeyboardOrientation.vertical, .horizontal] {
            let fourKeyDesign = design(verticalKeyCount: 4, orientation: orientation)
            let eightKeyDesign = design(verticalKeyCount: 8, orientation: orientation)

            #expect(
                abs(fourKeyDesign.keyViewHeight * 4 - eightKeyDesign.keyViewHeight * 8) <= 0.001
            )
            #expect(
                abs(fourKeyDesign.verticalSpacing * 3 - eightKeyDesign.verticalSpacing * 7) <= 0.001
            )
        }
    }

    /// 11インチのiPad Airで測ったiPadOS標準のキーボードのすき間と一致すること
    @MainActor @Test func padSpacingMatchesSystemKeyboard() {
        for columns in [CGFloat(5), 10] {
            let portrait = design(horizontalKeyCount: columns, orientation: .vertical, idiom: .pad, size: CGSize(width: 820, height: 409))
            #expect(abs(portrait.horizontalSpacing - 10) <= 0.5)
            #expect(abs(portrait.verticalSpacing - 9) <= 0.5)
            #expect(abs(portrait.horizontalMargin - portrait.horizontalSpacing) <= 0.001)

            let landscape = design(horizontalKeyCount: columns, orientation: .horizontal, idiom: .pad, size: CGSize(width: 1_180, height: 340))
            #expect(abs(landscape.horizontalSpacing - 14) <= 0.5)
            #expect(abs(landscape.verticalSpacing - 12) <= 0.5)
            #expect(abs(landscape.horizontalMargin - landscape.horizontalSpacing) <= 0.001)
        }
    }

    /// iPadでは、キーに対する文字の大きさがiPhoneと同じになること
    @MainActor @Test func padKeyLabelsGrowWithKeys() {
        for (width, orientation) in [(CGFloat(744), KeyboardOrientation.vertical), (820, .vertical), (1_032, .vertical), (1_180, .horizontal), (1_376, .horizontal)] {
            let context = KeyboardLayoutContext(containerWidth: width, orientation: orientation, idiom: .pad)
            let size = CGSize(width: width, height: Design.keyboardHeight(context: context))
            let scale = Design.keyLabelScale(interfaceSize: size, context: context)
            let keys = design(horizontalKeyCount: 5, orientation: orientation, idiom: .pad, size: size)
            #expect(scale > 1.2)
            #expect(abs(scale - keys.keysHeight / 209) <= 0.001)

            // 数字の段を出しても、文字の大きさは変わらない
            var numberRow = context
            numberRow.hasNumberRow = true
            let taller = CGSize(width: width, height: Design.keyboardHeight(context: numberRow))
            #expect(abs(Design.keyLabelScale(interfaceSize: taller, context: numberRow) - scale) <= 0.001)
        }
        // 片手モードで幅を縮めたときは、幅に合わせて抑える
        let pad = KeyboardLayoutContext(containerWidth: 820, orientation: .vertical, idiom: .pad)
        #expect(Design.keyLabelScale(interfaceSize: CGSize(width: 300, height: 409), context: pad) == 1)
        // iPhoneとフローティング表示では変えない
        for context in [KeyboardLayoutContext(containerWidth: 402, orientation: .vertical, idiom: .phone), .init(containerWidth: 320, orientation: .vertical, idiom: .pad)] {
            #expect(Design.keyLabelScale(interfaceSize: CGSize(width: context.containerWidth, height: 400), context: context) == 1)
        }
    }

    /// iPhone 17 Pro（幅402pt）で測ったiOS標準のキーボードの寸法と一致すること
    @MainActor @Test func phoneSpacingMatchesSystemKeyboard() {
        let context = KeyboardLayoutContext(containerWidth: 402, orientation: .vertical, idiom: .phone)
        let size = CGSize(width: 402, height: Design.keyboardHeight(context: context))
        let flick = design(horizontalKeyCount: 5, orientation: .vertical, size: size)
        #expect(abs(flick.horizontalSpacing - 6) <= 0.001)
        #expect(abs(flick.verticalSpacing - 7) <= 0.001)
        #expect(abs(flick.keyViewWidth - 72.6) <= 0.1)
        #expect(abs(flick.keyViewHeight - 47) <= 0.1)
        #expect(abs(flick.keysHeight - 209) <= 0.1)
        // 候補とタブバーは、押しやすいように44ptより細くしない
        #expect(abs(size.height - flick.keysHeight - 45) <= 0.1)

        let qwerty = design(horizontalKeyCount: 10, orientation: .vertical, size: size)
        #expect(abs(qwerty.horizontalSpacing - 6) <= 0.001)
        #expect(abs(qwerty.verticalSpacing - 11) <= 0.001)
        #expect(abs(qwerty.keyViewWidth - 33.5) <= 0.1)

        let landscape = design(horizontalKeyCount: 10, orientation: .horizontal, size: CGSize(width: 874, height: 186))
        #expect(abs(landscape.horizontalSpacing - 6) <= 0.001)
        #expect(abs(landscape.verticalSpacing - 7) <= 0.001)
    }

    @MainActor @Test func hitFramesCoverMarginsAndGaps() throws {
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
                #expect(abs(hitFrame.minX - edge) <= 0.001)
                #expect(abs(hitFrame.minY - 0) <= 0.001)
                #expect(abs(hitFrame.maxY - (frame.maxY + tabDesign.verticalSpacing / 2)) <= 0.001)
                edge = hitFrame.maxX
            }
            #expect(abs(edge - (tabDesign.keysWidth + (402 - tabDesign.keysWidth) / 2)) <= 0.001)
        }
    }

    /// 一番上の段を押したときの拡大表示が、キーボードの上端からはみ出さず、下の段では下がらないこと
    @MainActor @Test func suggestionsStayInsideTheKeyboard() {
        for hasNumberRow in [false, true] {
            for columns in [CGFloat(5), 10] {
                let context = KeyboardLayoutContext(containerWidth: 402, orientation: .vertical, idiom: .phone, hasNumberRow: hasNumberRow)
                let height = Design.keyboardHeight(context: context)
                let tabDesign = TabDependentDesign(width: columns, height: hasNumberRow && columns == 10 ? 5 : 4, interfaceSize: CGSize(width: 402, height: height), layoutContext: context)
                let extent = tabDesign.keyViewHeight + tabDesign.verticalSpacing
                let barHeight = height - tabDesign.keysHeight
                let inset = tabDesign.suggestInset(extent: extent, keyMinY: 0)
                #expect(extent - inset <= barHeight + 0.001)
                #expect(inset < tabDesign.keyViewHeight)
                #expect(tabDesign.suggestInset(extent: extent, keyMinY: extent) == 0)
            }
        }
        let landscape = design(orientation: .horizontal, size: CGSize(width: 874, height: 186))
        #expect(landscape.suggestInset(extent: landscape.keyViewHeight + landscape.verticalSpacing, keyMinY: 0) == 0)
    }

    @Test func variationSelectionFollowsFinger() {
        let tabDesign = design(orientation: .vertical, size: CGSize(width: 402, height: 260))
        let pitch = tabDesign.keyViewWidth + tabDesign.horizontalSpacing
        let variations = (0 ..< 5).map { QwertyVariationsModel.VariationElement(label: .text("\($0)"), actions: []) }
        for (direction, keyIndex) in [(VariationsViewDirection.left, 4), (.center, 2), (.right, 0)] {
            let model = QwertyVariationsModel(variations, direction: direction)
            for index in 0 ..< 5 {
                #expect(model.getSelection(dx: pitch * CGFloat(index - keyIndex), tabDesign: tabDesign) == index)
            }
        }
    }

    @Test func keyFontSizeMatchesSystemKeyboard() {
        func size(_ text: String, _ strategy: Design.Fonts.LabelFontSizeStrategy = .large, _ orientation: KeyboardOrientation = .vertical) -> CGFloat {
            Design.fonts.standardKeyFontSize(for: text, strategy: strategy, orientation: orientation)
        }
        #expect(size("あ") == 23)
        #expect(size("、。?!") == 23)
        #expect(size("空白") == 16)
        #expect(size("ABC") == 17)
        #expect(size("q") == 25)
        #expect(size("Q") == 22)
        #expect(size("1") == 22)
        #expect(size("1", .medium) == 20)
        #expect(size("q", .large, .horizontal) == 22)
        #expect(size("Q", .large, .horizontal) == 19)
    }
}
