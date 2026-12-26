import Foundation
@testable import KeyboardViews
import XCTest

final class OneHandedModeBottomOffsetTests: XCTestCase {
    func test_bottomHandleTransfersHeightToBottomOffset() throws {
        let result = try XCTUnwrap(
            OneHandedVerticalResizeResult.movingBottomHandle(
                initialHeight: 240,
                initialBottomOffset: 0,
                translation: -40,
                minimumHeight: 120,
                maximumHeight: 240
            )
        )

        XCTAssertEqual(result.height, 200)
        XCTAssertEqual(result.bottomOffset, 40)
        XCTAssertEqual(result.height + result.bottomOffset, 240)
    }

    func test_bottomHandleCanReturnOffsetToKeyHeight() throws {
        let result = try XCTUnwrap(
            OneHandedVerticalResizeResult.movingBottomHandle(
                initialHeight: 200,
                initialBottomOffset: 40,
                translation: 25,
                minimumHeight: 120,
                maximumHeight: 240
            )
        )

        XCTAssertEqual(result.height, 225)
        XCTAssertEqual(result.bottomOffset, 15)
        XCTAssertEqual(result.height + result.bottomOffset, 240)
    }

    func test_bottomHandleRejectsNegativeOffset() {
        XCTAssertNil(
            OneHandedVerticalResizeResult.movingBottomHandle(
                initialHeight: 200,
                initialBottomOffset: 40,
                translation: 50,
                minimumHeight: 120,
                maximumHeight: 240
            )
        )
    }

    func test_topHandleChangesHeightWithoutChangingBottomOffset() throws {
        let result = try XCTUnwrap(
            OneHandedVerticalResizeResult.movingTopHandle(
                initialHeight: 200,
                bottomOffset: 40,
                translation: 30,
                minimumHeight: 120,
                maximumHeight: 240
            )
        )

        XCTAssertEqual(result.height, 170)
        XCTAssertEqual(result.bottomOffset, 40)
    }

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

    @MainActor func test_dockingRestoresTheStoredState() {
        let states = makeStates(width: 800, idiom: .pad)
        states.setContainerWidth(800, orientation: .vertical)
        states.setResizingMode(.onehanded)

        states.setContainerWidth(320, orientation: .vertical)
        states.setResizingMode(.fullwidth)
        states.setContainerWidth(800, orientation: .vertical)

        XCTAssertEqual(states.resizingState, .onehanded)
    }

    @MainActor func test_resetStoresTheDefaultHeight() {
        let states = makeStates(width: 390, idiom: .phone)

        states.resetOneHandedModeSetting()

        XCTAssertEqual(
            states.keyboardInternalSettingManager.oneHandedModeSetting.heightItem(orientation: .vertical).height,
            Design.keyboardHeight(context: states.layoutContext)
        )
    }
}
