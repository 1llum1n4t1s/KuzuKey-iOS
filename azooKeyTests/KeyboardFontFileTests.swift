@testable import AzooKeyUtils
import KeyboardThemes
@testable import KeyboardViews
import SwiftUI
import Testing
import UIKit

extension KeyboardExtensionTests {
    /// 拡張に入れた書体のファイルを、本体アプリから読んで確かめる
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
            func image(_ weight: ThemeFontWeight) throws -> Data {
                let renderer = ImageRenderer(content: Text("永").keyboardFont(font.textFont(size: 40, weight: weight)))
                return try #require(renderer.uiImage?.pngData())
            }
            #expect(try image(.regular) != image(.bold))
            #expect(try image(.regular) != #require(ImageRenderer(content: Text("永").keyboardFont(KeyboardFont.system.textFont(size: 40))).uiImage?.pngData()))
        }

        /// 書体を変えても、キーの文字の縦の位置と、添えた文字の入り方が変わらないこと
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
