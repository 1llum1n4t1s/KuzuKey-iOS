@testable import AzooKeyUtils
import KeyboardThemes
@testable import KeyboardViews
import SwiftUI
import Testing
import UIKit

extension KeyboardExtensionTests {
    @MainActor
    struct KeyboardFontFileTests {
        nonisolated private static let bundledFonts = KeyboardFont.allCases.filter { $0 != .system }

        private func height(_ text: String, font: KeyboardTextFont) -> CGFloat {
            UIHostingController(rootView: Text(text).keyboardFont(font).fixedSize())
                .sizeThatFits(in: CGSize(width: 1_000, height: 1_000)).height
        }

        @Test(arguments: bundledFonts)
        func everyWeightLoadsWithJapaneseLetters(font: KeyboardFont) throws {
            for weight in [ThemeFontWeight.ultraLight, .regular, .medium, .bold, .black] {
                let loaded = try #require(font.customFont(size: 20, weight: weight), "\(weight)")
                #expect(loaded.pointSize == 20)
                let characters = Array("あア永漢Aa1".utf16)
                var glyphs = [CGGlyph](repeating: 0, count: characters.count)
                #expect(CTFontGetGlyphsForCharacters(loaded as CTFont, characters, &glyphs, characters.count), "\(weight)")
            }
        }

        @Test(arguments: bundledFonts)
        func boldIsDifferentFromRegular(font: KeyboardFont) throws {
            func pixels(_ textFont: KeyboardTextFont) throws -> Data {
                let context = try #require(CGContext(
                    data: nil, width: 64, height: 64, bitsPerComponent: 8, bytesPerRow: 64 * 4,
                    space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
                ))
                ImageRenderer(content: Text("永").keyboardFont(textFont)).render { _, draw in draw(context) }
                let drawn = Data(bytes: try #require(context.data), count: 64 * 64 * 4)
                #expect(drawn.contains { $0 != 0 })
                return drawn
            }
            let regular = try pixels(font.textFont(size: 40, weight: .regular))
            #expect(try regular != pixels(font.textFont(size: 40, weight: .bold)))
            #expect(try regular != pixels(KeyboardFont.system.textFont(size: 40)))
        }

        @Test(arguments: bundledFonts, ["あ", "a", "、。?!"])
        func lineHeightMatchesStandardFont(font: KeyboardFont, text: String) {
            for size in [CGFloat(12), 23, 40] {
                let standard = height(text, font: KeyboardFont.system.textFont(size: size))
                let custom = height(text, font: font.textFont(size: size))
                #expect(abs(custom - standard) <= 1, "\(size)pt: \(custom) / \(standard)")
            }
        }

        @Test func licenseIsBundled() throws {
            let license = try #require(KeyboardFont.licenseText)
            for font in Self.bundledFonts {
                #expect(license.contains(try #require(font.name)))
            }
            #expect(license.contains("SIL OPEN FONT LICENSE Version 1.1"))
        }

        @Test func settingKeepsChoiceAndIgnoresUnknownValue() {
            let original = SharedStore.userDefaults.object(forKey: KeyboardFontSetting.key)
            defer { SharedStore.userDefaults.set(original, forKey: KeyboardFontSetting.key) }
            SharedStore.userDefaults.removeObject(forKey: KeyboardFontSetting.key)
            #expect(KeyboardFontSetting.value == .ibmPlexSansJP)
            KeyboardFontSetting.value = .plemolJP
            #expect(KeyboardFontSetting.value == .plemolJP)
            SharedStore.userDefaults.set("removed-font", forKey: KeyboardFontSetting.key)
            #expect(KeyboardFontSetting.value == .ibmPlexSansJP)
        }
    }
}
