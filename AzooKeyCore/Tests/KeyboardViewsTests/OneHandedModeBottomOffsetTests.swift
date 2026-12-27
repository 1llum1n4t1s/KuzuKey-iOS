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

    private struct ClipboardConfig: ClipboardHistoryManagerConfiguration {
        var enabled: Bool { false }
        var saveDirectory: URL? { nil }
        var maxCount: Int { 0 }
    }

    @MainActor private func makeStates(width: CGFloat, idiom: KeyboardLayoutIdiom) -> VariableStates {
        VariableStates(
            interfaceWidth: width,
            orientation: .vertical,
            clipboardHistoryManagerConfig: ClipboardConfig(),
            tabManagerConfig: TabConfig(),
            userDefaults: UserDefaults(suiteName: "OneHandedModeTests.\(UUID().uuidString)")!,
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
        states.setResizingMode(.onehanded)

        XCTAssertFalse(states.keyboardInternalSettingManager.oneHandedModeSetting.item(orientation: .vertical).isLastOnehandedMode)
    }

    @MainActor func test_floatingPadKeepsTheUnsavedSizeUntilTheWidthChanges() {
        let states = makeStates(width: 800, idiom: .pad)
        states.setContainerWidth(320, orientation: .vertical)
        states.setResizingMode(.resizing)
        states.interfaceSize.width = 250
        states.interfacePosition.x = 35
        states.setResizingMode(.onehanded)

        states.setContainerWidth(320, orientation: .vertical)
        states.setTab(.system(.emoji_tab))
        XCTAssertEqual(states.interfaceSize.width, 250)
        XCTAssertEqual(states.interfacePosition.x, 35)

        states.setContainerWidth(330, orientation: .vertical)
        XCTAssertEqual(states.interfaceSize.width, 330)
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
