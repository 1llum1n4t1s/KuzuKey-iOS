import XCTest

@MainActor
final class LayoutAdaptationUITests: XCTestCase {
    override func setUp() async throws {
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .portrait
    }

    override func tearDown() async throws {
        XCUIDevice.shared.orientation = .portrait
    }

    private func launchApp(arguments: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(ja)", "-AppleLocale", "ja_JP"] + arguments
        app.launch()
        if app.buttons["手順を見る"].waitForExistence(timeout: 5) {
            app.buttons["手順を見る"].tap()
            for _ in 0..<6 where !app.buttons["閉じる"].isHittable { app.swipeUp() }
            app.buttons["閉じる"].tap()
        }
        return app
    }

    func test_themePreviewKeepsAdjustedAspectRatio() {
        let size = "<plist version=\"1.0\"><dict><key>width</key><real>402</real><key>height</key><real>202</real></dict></plist>"
        let app = launchApp(arguments: ["-ResolvedKeyboardSizeVertical", size])
        app.descendants(matching: .any)["着せ替え"].firstMatch.tap()
        let preview = app.otherElements["theme-keyboard-preview"].firstMatch
        XCTAssertTrue(preview.waitForExistence(timeout: 5))
        XCTAssertGreaterThan(preview.frame.width, 0)
        XCTAssertNotEqual(preview.frame.width, 402, accuracy: 1)
        XCTAssertEqual(preview.frame.height / preview.frame.width, 202.0 / 402.0, accuracy: 0.01)
    }
}
