@testable import AzooKeyUtils
import KeyboardThemes
import SwiftUI
import XCTest

final class ThemeIndicesTests: XCTestCase {
    private func decode(_ json: String) throws -> ThemeIndices {
        try JSONDecoder().decode(ThemeIndices.self, from: Data(json.utf8))
    }

    func test_replacedThemesAreCarriedOver() throws {
        let indices = try decode(#"{"currentIndices":[0,1],"selectedIndex":-1,"selectedIndex_dark":-2}"#)
        XCTAssertEqual(indices, ThemeIndices(currentIndices: [0, 1], selectedIndex: 0, selectedIndex_dark: KuzuKeyTheme.light.rawValue))
    }

    /// 保存した成分はdisplayP3として読むので、他の色空間の色は変換して保存する
    func test_colorsAreSavedAsDisplayP3() throws {
        func components(_ color: Color) throws -> [String: Double] {
            try JSONDecoder().decode([String: Double].self, from: JSONEncoder().encode(color))
        }
        let red = try components(Color(cgColor: CGColor(srgbRed: 1, green: 0, blue: 0, alpha: 1)))
        XCTAssertEqual(try XCTUnwrap(red["red"]), 0.9175, accuracy: 0.01)
        XCTAssertEqual(try XCTUnwrap(red["green"]), 0.2003, accuracy: 0.01)
        let gray = try components(Color(cgColor: CGColor(gray: 0.5, alpha: 0.25)))
        XCTAssertEqual(try XCTUnwrap(gray["red"]), try XCTUnwrap(gray["blue"]), accuracy: 0.01)
        XCTAssertEqual(try XCTUnwrap(gray["opacity"]), 0.25, accuracy: 0.001)
    }

    /// 「ライト」の選択が、自動へ戻らないこと
    func test_lightThemeIsKeptSeparateFromAuto() throws {
        let light = KuzuKeyTheme.light.rawValue
        let indices = try decode("{\"currentIndices\":[0],\"selectedIndex\":\(light),\"selectedIndex_dark\":\(light)}")
        XCTAssertEqual(indices, ThemeIndices(currentIndices: [0], selectedIndex: light, selectedIndex_dark: light))
    }

    func test_otherThemesAreKept() throws {
        let indices = try decode(#"{"currentIndices":[0,1],"selectedIndex":1,"selectedIndex_dark":-3}"#)
        XCTAssertEqual(indices, ThemeIndices(currentIndices: [0, 1], selectedIndex: 1, selectedIndex_dark: -3))
    }
}
