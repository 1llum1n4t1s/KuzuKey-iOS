import AzooKeyUtils
import Foundation
import KeyboardThemes
import Testing
import UIKit

extension KeyboardExtensionTests {
    @MainActor
    struct ThemePictureTests {
        /// 外した画像を、端末に残さないこと
        @Test func removedPictureIsDeletedFromTheDevice() throws {
            var manager = ThemeIndexManager.load()
            var theme = AzooKeySpecificTheme.default
            theme.id = nil
            theme.picture = .uiImage(UIGraphicsImageRenderer(size: .init(width: 2, height: 2)).image { $0.fill(.init(x: 0, y: 0, width: 2, height: 2)) })
            let id = try manager.saveTheme(theme: theme)
            defer {
                try? manager.remove(index: id)
            }
            let container = try #require(FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: SharedStore.appGroupKey))
            let picture = container.appending(path: "themes/theme_\(id)_bg.png").path(percentEncoded: false)
            #expect(FileManager.default.fileExists(atPath: picture))

            theme.id = id
            theme.picture = .path("themes/theme_\(id)_bg.png")
            #expect(try manager.saveTheme(theme: theme) == id)
            #expect(FileManager.default.fileExists(atPath: picture))

            theme.picture = .none
            #expect(try manager.saveTheme(theme: theme) == id)
            #expect(!FileManager.default.fileExists(atPath: picture))
        }
    }
}
