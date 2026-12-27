import Foundation
@testable import KeyboardViews
import XCTest

final class OneHandedModeBottomOffsetTests: XCTestCase {
    func test_legacyHeightSettingDecodesWithoutBottomOffset() throws {
        let data = Data(
            #"{"height":240,"userHasOverwrittenKeyboardHeightSetting":true}"#.utf8
        )

        let item = try JSONDecoder().decode(OneHandedModeHeightSettingItem.self, from: data)

        XCTAssertNil(item.bottomOffset)
    }

    func test_settingStoresBottomOffsetAndDiscardsLegacyVerticalPosition() {
        var setting = OneHandedModeSetting()

        setting.set(
            orientation: .vertical,
            size: CGSize(width: 300, height: 200),
            position: CGPoint(x: -30, y: 50),
            bottomOffset: 40
        )

        XCTAssertEqual(setting.bottomOffset(orientation: .vertical), 40)
        XCTAssertEqual(setting.item(orientation: .vertical).position, CGPoint(x: -30, y: 0))
        XCTAssertEqual(setting.bottomOffset(orientation: .horizontal), 0)
    }

    private struct TabConfig: TabManagerConfiguration {
        var japaneseLayout: LanguageLayout { .flick }
        var englishLayout: LanguageLayout { .qwerty }
    }

    private final class NumberRowConfig: TabManagerConfiguration {
        @MainActor var showsNumberRow = false
        var japaneseLayout: LanguageLayout { .flick }
        var englishLayout: LanguageLayout { .qwerty }
    }

    private struct ClipboardConfig: ClipboardHistoryManagerConfiguration {
        var enabled: Bool { false }
        var saveDirectory: URL? { nil }
        var maxCount: Int { 0 }
    }

    @MainActor private func makeStates(
        width: CGFloat,
        orientation: KeyboardOrientation = .vertical,
        idiom: KeyboardLayoutIdiom,
        userDefaults: UserDefaults? = nil,
        tabConfig: any TabManagerConfiguration = TabConfig()
    ) -> VariableStates {
        VariableStates(
            interfaceWidth: width,
            orientation: orientation,
            clipboardHistoryManagerConfig: ClipboardConfig(),
            tabManagerConfig: tabConfig,
            userDefaults: userDefaults ?? UserDefaults(suiteName: "OneHandedModeTests.\(UUID().uuidString)")!,
            layoutIdiom: idiom
        )
    }

    /// 1.0.0が保存した既定の高さと決める前の値は使わず、利用者が決めた大きさだけを使うこと
    @MainActor func test_onlyTheSizeChosenByTheUserReplacesTheDefault() throws {
        let states = makeStates(width: 402, idiom: .phone)
        let defaultHeight = Design.keyboardHeight(context: states.layoutContext)
        let legacyHeight = Design.legacyKeyboardHeight(context: states.layoutContext)
        func apply(_ setting: OneHandedModeSetting) -> [CGFloat] {
            states.keyboardInternalSettingManager.update(\.oneHandedModeSetting) { $0 = setting }
            states.setResizingMode(.resizing)
            states.setResizingMode(.onehanded)
            states.setContainerWidth(402, orientation: .vertical)
            return [states.interfaceSize.height, states.interfaceBottomOffset]
        }
        func legacy(height: CGFloat, chosen: Bool) throws -> OneHandedModeSetting {
            let json = #"{"vertical":{"isLastOnehandedMode":true,"hasUsed":true,"width":402,"position":[0,0]},"#
                + #""verticalHeight":{"height":\#(height),"bottomOffset":30,"userHasOverwrittenKeyboardHeightSetting":\#(chosen)}}"#
            return try JSONDecoder().decode(OneHandedModeSetting.self, from: Data(json.utf8))
        }
        XCTAssertEqual(apply(try legacy(height: 200, chosen: false)), [defaultHeight, 0])
        XCTAssertEqual(apply(try legacy(height: legacyHeight, chosen: true)), [defaultHeight, 30])
        XCTAssertEqual(apply(try legacy(height: 300, chosen: true)), [300, 30])

        var setting = OneHandedModeSetting()
        setting.set(orientation: .vertical, size: CGSize(width: 402, height: legacyHeight), position: .zero, bottomOffset: 0)
        XCTAssertEqual(apply(setting), [legacyHeight, 0])
    }

    /// 数字の段を出すと、どの配列でも同じ1段分だけ高くなり、バーの高さは変わらないこと
    @MainActor func test_numberRowAddsOneRowToEveryLayout() {
        let cases: [(CGFloat, KeyboardOrientation, KeyboardLayoutIdiom)] = [
            (402, .vertical, .phone), (440, .vertical, .phone), (874, .horizontal, .phone),
            (820, .vertical, .pad), (1180, .horizontal, .pad), (320, .vertical, .pad),
        ]
        for (width, orientation, idiom) in cases {
            let config = NumberRowConfig()
            let states = makeStates(width: width, orientation: orientation, idiom: idiom, tabConfig: config)
            let height = states.interfaceSize.height
            func keysHeight(rows: CGFloat) -> CGFloat {
                TabDependentDesign(width: 10, height: rows, interfaceSize: states.interfaceSize, layoutContext: states.layoutContext).keysHeight
            }
            func barHeight() -> CGFloat {
                Design.keyboardBarHeight(interfaceHeight: states.interfaceSize.height, context: states.layoutContext)
            }
            func searchHeight() -> CGFloat {
                Design.upsideComponentHeight(.search([]), context: states.layoutContext)
            }
            let (keys, bar, search) = (keysHeight(rows: 4), barHeight(), searchHeight())

            config.showsNumberRow = true
            states.settingsDidChange()
            for tab in [KeyboardTab.ExistentialTab.flick_hira, .qwerty_abc, .qwerty_numbers, .flick_numbersymbols] {
                states.setTabForPreview(tab)
                XCTAssertEqual(states.interfaceSize.height, height + keys / 4, accuracy: 0.01)
            }
            XCTAssertEqual(keysHeight(rows: 4), keys * 5 / 4, accuracy: 0.01)
            XCTAssertEqual(keysHeight(rows: 5), keys * 5 / 4, accuracy: 0.01)
            XCTAssertEqual(barHeight(), bar, accuracy: 0.01)
            XCTAssertEqual(searchHeight(), search, accuracy: 0.01)

            config.showsNumberRow = false
            states.settingsDidChange()
            XCTAssertEqual(states.interfaceSize.height, height, accuracy: 0.01)
        }
    }

    /// 決めた高さが、数字の段のオンとオフを繰り返しても、段の分だけ変わって元に戻ること
    @MainActor func test_chosenHeightSurvivesTogglingTheNumberRow() throws {
        let config = NumberRowConfig()
        let states = makeStates(width: 402, idiom: .phone, tabConfig: config)
        states.setResizingMode(.resizing)
        finishResizing(states, width: 402, height: 300)

        config.showsNumberRow = true
        states.settingsDidChange()
        let raised = states.interfaceSize.height
        XCTAssertEqual(raised, Design.heightAddingNumberRow(300, context: states.layoutContext), accuracy: 0.01)
        XCTAssertGreaterThan(raised, 340)

        states.setResizingMode(.resizing)
        XCTAssertEqual(states.interfaceSize.height, raised, accuracy: 0.01)
        finishResizing(states, width: 402, height: raised)
        states.setContainerWidth(390, orientation: .vertical)
        XCTAssertEqual(states.interfaceSize.height, raised, accuracy: 0.01)
        let stored = try XCTUnwrap(states.keyboardInternalSettingManager.oneHandedModeSetting.heightItem(orientation: .vertical).height)
        XCTAssertEqual(stored, 300, accuracy: 0.01)

        config.showsNumberRow = false
        states.settingsDidChange()
        XCTAssertEqual(states.interfaceSize.height, 300, accuracy: 0.01)
    }

    /// 大きさの変更中に設定が変わったら、決めていない大きさを残さないこと
    @MainActor func test_togglingTheNumberRowEndsResizing() {
        let config = NumberRowConfig()
        let states = makeStates(width: 402, idiom: .phone, tabConfig: config)
        states.setResizingMode(.resizing)
        states.interfaceSize = CGSize(width: 300, height: 200)
        config.showsNumberRow = true
        states.settingsDidChange()
        XCTAssertNotEqual(states.resizingState, .resizing)
        XCTAssertEqual(states.interfaceSize, CGSize(width: 402, height: Design.keyboardHeight(context: states.layoutContext)))
    }

    /// サイズ変更の画面が大きさを決めたときの保存
    @MainActor private func finishResizing(_ states: VariableStates, width: CGFloat, height: CGFloat, x: CGFloat = 0, bottomOffset: CGFloat = 0) {
        let bounds = KeyboardResizeBounds(
            containerWidth: states.containerWidth,
            defaultHeight: Design.keyboardHeight(context: states.layoutContext),
            maximumHeight: states.maximumHeight - KeyboardResizeBounds.toolbarHeight
        )
        let frame = KeyboardResizeFrame(size: CGSize(width: width, height: height), x: x, bottomOffset: bottomOffset)
        states.storeFrame(frame, isDefaultHeight: bounds.isDefaultHeight(frame), isFullWidth: bounds.alignment(of: frame) == .full)
        states.interfaceSize = frame.size
        states.interfacePosition.x = frame.x
        states.interfaceBottomOffset = frame.bottomOffset
        states.setResizingMode(.onehanded)
    }

    /// 幅いっぱいのまま高さだけを決めたときは、画面の幅が変わると幅も追従すること
    @MainActor func test_fullWidthFollowsTheContainerWhenOnlyTheHeightIsChosen() {
        let states = makeStates(width: 375, idiom: .phone)
        states.setResizingMode(.resizing)
        finishResizing(states, width: 375, height: 300)
        XCTAssertEqual(states.interfaceSize, CGSize(width: 375, height: 300))

        states.setContainerWidth(402, orientation: .vertical)
        XCTAssertEqual(states.interfaceSize, CGSize(width: 402, height: 300))
        states.setResizingMode(.resizing)
        XCTAssertEqual(states.interfaceSize.width, 402)
    }

    @MainActor func test_chosenWidthIsKeptWhenTheContainerWidens() {
        let states = makeStates(width: 375, idiom: .phone)
        states.setResizingMode(.resizing)
        finishResizing(states, width: 300, height: 250, x: -37.5)

        states.setContainerWidth(402, orientation: .vertical)
        XCTAssertEqual(states.interfaceSize, CGSize(width: 300, height: 250))
        XCTAssertEqual(states.interfacePosition.x, -37.5)
    }

    /// 大きさを決める前に画面の幅が変わっても、サイズ変更は今の幅から始まること
    @MainActor func test_resizingStartsFromTheCurrentWidthBeforeAnySizeIsChosen() {
        let states = makeStates(width: 375, idiom: .phone)
        states.setContainerWidth(375, orientation: .vertical)
        states.setContainerWidth(402, orientation: .vertical)
        states.setResizingMode(.resizing)
        XCTAssertEqual(states.interfaceSize.width, 402)
    }

    @MainActor func test_defaultHeightIsNotStoredAsAValue() {
        let states = makeStates(width: 402, idiom: .phone)
        let height = Design.keyboardHeight(context: states.layoutContext)
        states.setResizingMode(.resizing)
        finishResizing(states, width: 320, height: height, x: 41)
        XCTAssertNil(states.keyboardInternalSettingManager.oneHandedModeSetting.heightItem(orientation: .vertical).height)
        XCTAssertEqual(states.interfaceSize, CGSize(width: 320, height: height))
    }

    /// 全幅に戻した後のサイズ変更が、前の幅と余白から始まらないこと
    @MainActor func test_resizingAfterReturningToFullWidthStartsFromFullWidth() {
        let states = makeStates(width: 402, idiom: .phone)
        states.setResizingMode(.resizing)
        finishResizing(states, width: 300, height: 300, x: 51, bottomOffset: 20)
        states.setResizingMode(.fullwidth)
        XCTAssertEqual(states.interfaceSize, CGSize(width: 402, height: 300))

        states.setResizingMode(.resizing)
        XCTAssertEqual(states.interfaceSize, CGSize(width: 402, height: 300))
        XCTAssertEqual(states.interfacePosition.x, 0)
        XCTAssertEqual(states.interfaceBottomOffset, 0)
    }

    @MainActor func test_closingTheKeyboardEndsResizing() {
        let states = makeStates(width: 402, idiom: .phone)
        states.setResizingMode(.fullwidth)
        let height = states.maximumHeight
        states.setResizingMode(.resizing)
        states.closeKeyboard()
        XCTAssertEqual(states.resizingState, .fullwidth)
        XCTAssertEqual(states.maximumHeight, height)

        finishResizing(states, width: 300, height: 250)
        states.setResizingMode(.resizing)
        states.closeKeyboard()
        XCTAssertEqual(states.resizingState, .onehanded)
        XCTAssertEqual(states.interfaceSize, CGSize(width: 300, height: 250))
    }

    /// 「完了」を押す前に閉じたら、動かした大きさを残さず、始める前の大きさに戻ること
    @MainActor func test_closingTheKeyboardDiscardsTheUnfinishedSize() {
        func resizeAndClose(_ states: VariableStates) {
            states.setResizingMode(.resizing)
            states.interfaceSize = CGSize(width: 250, height: 230)
            states.interfacePosition.x = 20
            states.interfaceBottomOffset = 10
            // 変更中に届く、幅の変わらない通知では消さない
            states.setContainerWidth(states.containerWidth, orientation: .vertical)
            XCTAssertEqual(states.interfaceSize, CGSize(width: 250, height: 230))
            states.closeKeyboard()
            states.setContainerWidth(states.containerWidth, orientation: .vertical)
        }

        let phone = makeStates(width: 402, idiom: .phone)
        let floating = makeStates(width: 800, idiom: .pad)
        // 全幅用に保存した状態は、フローティングの大きさに影響しない
        floating.setResizingMode(.onehanded)
        floating.setContainerWidth(320, orientation: .vertical)
        floating.setResizingMode(.fullwidth)
        for states in [phone, floating] {
            let size = states.interfaceSize
            resizeAndClose(states)
            XCTAssertEqual(states.resizingState, .fullwidth)
            XCTAssertEqual(states.interfaceSize, size)
            XCTAssertEqual(states.interfaceBottomOffset, 0)

            states.setResizingMode(.resizing)
            finishResizing(states, width: 300, height: 250, x: -10, bottomOffset: 15)
            resizeAndClose(states)
            XCTAssertEqual(states.resizingState, .onehanded)
            XCTAssertEqual(states.interfaceSize, CGSize(width: 300, height: 250))
            XCTAssertEqual(states.interfacePosition.x, -10)
            XCTAssertEqual(states.interfaceBottomOffset, 15)
            XCTAssertEqual(states.maximumHeight, 265)
        }
    }

    /// 変更中に画面を回したら変更をやめ、向きを戻すと始める前の大きさになること
    @MainActor func test_rotatingDiscardsTheUnfinishedSize() {
        let phone = makeStates(width: 402, idiom: .phone)
        phone.setResizingMode(.resizing)
        finishResizing(phone, width: 300, height: 250, bottomOffset: 15)
        phone.setResizingMode(.resizing)
        phone.interfaceSize = CGSize(width: 260, height: 230)
        phone.setContainerWidth(874, orientation: .horizontal)
        XCTAssertEqual(phone.resizingState, .fullwidth)
        XCTAssertEqual(phone.interfaceSize.width, 874)
        phone.setContainerWidth(402, orientation: .vertical)
        XCTAssertEqual(phone.resizingState, .onehanded)
        XCTAssertEqual(phone.interfaceSize, CGSize(width: 300, height: 250))
        XCTAssertEqual(phone.interfaceBottomOffset, 15)

        // フローティングは、幅が同じまま向きだけが変わることがある
        let floating = makeStates(width: 320, idiom: .pad)
        finishResizing(floating, width: 280, height: 250)
        floating.setResizingMode(.resizing)
        floating.interfaceSize = CGSize(width: 250, height: 230)
        floating.setContainerWidth(320, orientation: .horizontal)
        XCTAssertEqual(floating.resizingState, .onehanded)
        XCTAssertEqual(floating.interfaceSize, CGSize(width: 280, height: 250))
    }

    @MainActor func test_floatingPadIgnoresTheHeightStoredForFullWidth() {
        let states = makeStates(width: 800, idiom: .pad)
        states.keyboardInternalSettingManager.update(\.oneHandedModeSetting) {
            $0.set(orientation: .vertical, size: CGSize(width: 800, height: 500), position: .zero, bottomOffset: 0)
        }

        states.setContainerWidth(320, orientation: .vertical)
        states.setResizingMode(.fullwidth)

        XCTAssertEqual(states.interfaceSize.height, Design.keyboardHeight(context: states.layoutContext))
    }

    @MainActor func test_floatingPadResizesFromTheContainerWidth() {
        let states = makeStates(width: 800, idiom: .pad)
        states.setContainerWidth(320, orientation: .vertical)

        states.setResizingMode(.resizing)
        XCTAssertEqual(states.interfaceSize.width, 320)
        states.setContainerWidth(330, orientation: .vertical)
        XCTAssertEqual(states.interfaceSize.width, 330)
        finishResizing(states, width: 300, height: 250)

        XCTAssertFalse(states.keyboardInternalSettingManager.oneHandedModeSetting.item(orientation: .vertical).isLastOnehandedMode)
    }

    /// フローティングで決めた大きさは、全幅の大きさとは別に保存し、次に開いたときや向きを変えたときも使うこと
    @MainActor func test_floatingPadKeepsItsOwnSize() {
        let userDefaults = UserDefaults(suiteName: "OneHandedModeTests.\(UUID().uuidString)")!
        let states = makeStates(width: 800, idiom: .pad, userDefaults: userDefaults)
        finishResizing(states, width: 600, height: 300, x: 50)
        states.setContainerWidth(320, orientation: .vertical)
        XCTAssertEqual(states.interfaceSize, CGSize(width: 320, height: Design.keyboardHeight(context: states.layoutContext)))
        states.setResizingMode(.resizing)
        finishResizing(states, width: 250, height: 220, x: 35, bottomOffset: 10)

        states.setContainerWidth(800, orientation: .vertical)
        XCTAssertEqual(states.interfaceSize, CGSize(width: 600, height: 300))
        XCTAssertEqual(states.interfacePosition.x, 50)

        let reopened = makeStates(width: 320, idiom: .pad, userDefaults: userDefaults)
        reopened.updateResizingState()
        for orientation in [KeyboardOrientation.vertical, .horizontal] {
            reopened.setContainerWidth(320, orientation: orientation)
            XCTAssertEqual(reopened.resizingState, .onehanded)
            XCTAssertEqual(reopened.interfaceSize, CGSize(width: 250, height: 220))
            XCTAssertEqual(reopened.interfacePosition.x, 35)
            XCTAssertEqual(reopened.interfaceBottomOffset, 10)
        }

        // 幅が狭くなっても、画面からはみ出さない
        reopened.setContainerWidth(300, orientation: .vertical)
        XCTAssertEqual(reopened.interfacePosition.x, 25)
    }

    /// 以前の「高さ」の設定は、大きさを決めた表示には掛けず、決めていない表示には掛け続けること
    @MainActor func test_legacyHeightScaleAppliesOnlyWhereNoSizeIsChosen() {
        let states = makeStates(width: 800, idiom: .pad)
        states.heightScaleFromKeyboardHeightSetting = 1.2
        states.setContainerWidth(320, orientation: .vertical)
        states.setResizingMode(.resizing)
        finishResizing(states, width: 280, height: 220)
        states.setContainerWidth(320, orientation: .vertical)
        XCTAssertEqual(states.interfaceSize.height, 220)

        states.setContainerWidth(800, orientation: .vertical)
        XCTAssertEqual(states.interfaceSize.height, Design.keyboardHeight(context: states.layoutContext) * 1.2, accuracy: 0.01)
    }

    @MainActor func test_resizingFitsAStoredFrameIntoTheRegion() {
        let states = makeStates(width: 390, idiom: .phone)
        states.keyboardInternalSettingManager.update(\.oneHandedModeSetting) {
            $0.set(orientation: .vertical, size: CGSize(width: 120, height: 5_000), position: CGPoint(x: -195, y: 0), bottomOffset: 40)
        }

        states.setResizingMode(.resizing)
        for _ in 0..<2 {
            XCTAssertEqual(states.interfacePosition.x, -135)
            XCTAssertEqual(states.interfaceSize.height + states.interfaceBottomOffset + KeyboardResizeBounds.toolbarHeight, states.maximumHeight, accuracy: 0.1)
            states.setContainerWidth(390, orientation: .vertical)
        }
    }

    @MainActor func test_dockingRestoresTheStoredState() {
        let states = makeStates(width: 800, idiom: .pad)
        states.setContainerWidth(800, orientation: .vertical)
        states.setResizingMode(.onehanded)

        states.setContainerWidth(320, orientation: .vertical)
        states.setResizingMode(.fullwidth)
        states.setContainerWidth(800, orientation: .vertical)

        XCTAssertEqual(states.resizingState, .onehanded)
    }

    @MainActor func test_resizingReservesRoomAndRestoresTheHeight() {
        let states = makeStates(width: 390, idiom: .phone)
        let height = states.interfaceSize.height

        states.setResizingMode(.resizing)
        XCTAssertGreaterThan(states.maximumHeight, height + KeyboardResizeBounds.toolbarHeight)

        states.setResizingMode(.onehanded)
        XCTAssertEqual(states.maximumHeight, height)
    }
}
