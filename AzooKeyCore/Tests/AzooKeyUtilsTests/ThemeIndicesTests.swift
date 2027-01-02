@testable import AzooKeyUtils
import KeyboardThemes
import SwiftUI
import Testing

struct ThemeIndicesTests {
    private func decode(_ json: String) throws -> ThemeIndices {
        try JSONDecoder().decode(ThemeIndices.self, from: Data(json.utf8))
    }

    @Test func replacedThemesAreCarriedOver() throws {
        let indices = try decode(#"{"currentIndices":[0,1],"selectedIndex":-1,"selectedIndex_dark":-2}"#)
        #expect(indices == ThemeIndices(currentIndices: [0, 1], selectedIndex: 0, selectedIndex_dark: KuzuKeyTheme.light.rawValue))
    }

    @Test func colorsAreSavedAsDisplayP3() throws {
        func components(_ color: Color) throws -> [String: Double] {
            try JSONDecoder().decode([String: Double].self, from: JSONEncoder().encode(color))
        }
        let red = try components(Color(cgColor: CGColor(srgbRed: 1, green: 0, blue: 0, alpha: 1)))
        try #expect(abs(#require(red["red"]) - 0.9175) <= 0.01)
        try #expect(abs(#require(red["green"]) - 0.2003) <= 0.01)
        let gray = try components(Color(cgColor: CGColor(gray: 0.5, alpha: 0.25)))
        try #expect(abs(#require(gray["red"]) - #require(gray["blue"])) <= 0.01)
        try #expect(abs(#require(gray["opacity"]) - 0.25) <= 0.001)
    }

    @Test func lightThemeIsKeptSeparateFromAuto() throws {
        let light = KuzuKeyTheme.light.rawValue
        let indices = try decode("{\"currentIndices\":[0],\"selectedIndex\":\(light),\"selectedIndex_dark\":\(light)}")
        #expect(indices == ThemeIndices(currentIndices: [0], selectedIndex: light, selectedIndex_dark: light))
    }

    @Test(arguments: KuzuKeyTheme.allCases)
    func bundledThemesKeepTextReadable(_ bundled: KuzuKeyTheme) throws {
        func luminance(_ color: Color) -> Double {
            let resolved = color.resolve(in: EnvironmentValues())
            return 0.2126 * Double(resolved.linearRed) + 0.7152 * Double(resolved.linearGreen) + 0.0722 * Double(resolved.linearBlue)
        }
        func contrast(_ first: Color, _ second: Color) -> Double {
            let values = [luminance(first), luminance(second)].sorted()
            return (values[1] + 0.05) / (values[0] + 0.05)
        }
        func blend(_ front: Color, over back: Color) -> Color {
            let (front, back) = (front.resolve(in: EnvironmentValues()), back.resolve(in: EnvironmentValues()))
            func mix(_ front: Float, _ back: Float, _ opacity: Float) -> Double {
                Double(front * opacity + back * (1 - opacity))
            }
            return Color(
                .sRGB,
                red: mix(front.red, back.red, front.opacity),
                green: mix(front.green, back.green, front.opacity),
                blue: mix(front.blue, back.blue, front.opacity)
            )
        }
        let theme = bundled.theme
        for fill in [theme.normalKeyFillColor, theme.specialKeyFillColor, theme.backgroundColor] {
            #expect(contrast(theme.textColor.color, fill.color) >= 4.5)
        }
        if theme.picture.image == nil {
            let field = blend(theme.prominentBackgroundColor, over: theme.backgroundColor.color)
            #expect(contrast(theme.resultTextColor.color, field) >= 4.5)
            #expect(contrast(blend(theme.placeholderTextColor, over: field), field) >= 4.5)
        }
        #expect(try contrast(#require(theme.accentTextColor).color, #require(theme.accentColor).color) >= 4.5)
    }

    @Test func otherThemesAreKept() throws {
        let indices = try decode(#"{"currentIndices":[0,1],"selectedIndex":1,"selectedIndex_dark":-3}"#)
        #expect(indices == ThemeIndices(currentIndices: [0, 1], selectedIndex: 1, selectedIndex_dark: -3))
    }
}
