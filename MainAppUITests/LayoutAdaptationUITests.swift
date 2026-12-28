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
        if app.buttons["あとで設定する"].waitForExistence(timeout: 5) {
            app.buttons["あとで設定する"].tap()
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

    /// 専用のタブに分けた分類を設定に重ねて並べず、ほかのタブで変えた値を、開いたままのタブにも反映すること
    func test_inputMethodAndDictionaryHaveTheirOwnTabs() {
        let app = launchApp()
        let tab = { (name: String) in app.descendants(matching: .any)[name].firstMatch }

        tab("設定").tap()
        XCTAssertTrue(app.descendants(matching: .any)["settings-category-conversion"].firstMatch.waitForExistence(timeout: 5))
        XCTAssertFalse(app.descendants(matching: .any)["settings-category-inputMethod"].exists)
        XCTAssertFalse(app.descendants(matching: .any)["settings-category-dictionary"].exists)

        tab("辞書").tap()
        XCTAssertTrue(app.navigationBars["辞書"].waitForExistence(timeout: 5))

        tab("入力方法").tap()
        XCTAssertTrue(app.navigationBars["入力方法"].waitForExistence(timeout: 5))
        let picker = app.segmentedControls.firstMatch
        XCTAssertTrue(picker.waitForExistence(timeout: 5))
        let original = picker.buttons["フリック入力"].isSelected ? "フリック入力" : "ローマ字入力"
        let changed = original == "フリック入力" ? "ローマ字入力" : "フリック入力"

        for layout in [changed, original] {
            tab("使い方").tap()
            let article = app.descendants(matching: .any)["tips-article-inputStyle"].firstMatch
            if article.waitForExistence(timeout: 2) {
                article.tap()
            }
            let button = app.segmentedControls.firstMatch.buttons[layout]
            XCTAssertTrue(button.waitForExistence(timeout: 5))
            button.tap()

            tab("入力方法").tap()
            XCTAssertTrue(app.navigationBars["入力方法"].waitForExistence(timeout: 5))
            XCTAssertTrue(app.segmentedControls.firstMatch.buttons[layout].wait(for: \.isSelected, toEqual: true, timeout: 5), layout)
        }
    }

    /// 別の画面を開く記事も含めて、一覧の行と開いた画面の題が同じこと
    func test_tipsArticlesOpenWithTheTitleOfTheirRow() {
        let app = launchApp()
        app.descendants(matching: .any)["使い方"].firstMatch.tap()
        for (article, title) in [("inputStyle", "入力方法を選ぶ"), ("zenzai", "Zenzaiで変換する"), ("contact", "不具合の報告・要望")] {
            let row = app.descendants(matching: .any)["tips-article-\(article)"].firstMatch
            for _ in 0..<8 where !row.isHittable { app.swipeUp() }
            row.tap()
            XCTAssertTrue(app.navigationBars[title].waitForExistence(timeout: 5), title)
            app.navigationBars.buttons.firstMatch.tap()
            XCTAssertTrue(app.navigationBars["使い方"].waitForExistence(timeout: 5))
        }
    }
}
