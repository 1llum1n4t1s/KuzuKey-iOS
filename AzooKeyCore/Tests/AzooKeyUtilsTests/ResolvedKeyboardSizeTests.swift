import AzooKeyUtils
import Foundation
import Testing

@MainActor
struct ResolvedKeyboardSizeTests {
    @Test func cachedSizeIsIsolatedByOrientation() throws {
        let suite = "ResolvedKeyboardSizeTests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let portrait = CGSize(width: 452, height: 335)
        SharedStore.setResolvedKeyboardSize(portrait, orientation: .vertical, in: defaults)
        #expect(SharedStore.resolvedKeyboardSize(orientation: .vertical, in: defaults) == portrait)
        #expect(SharedStore.resolvedKeyboardSize(orientation: .horizontal, in: defaults) == nil)
    }

    @Test func invalidSizeDoesNotReplaceTheValidCachedSize() throws {
        let suite = "ResolvedKeyboardSizeTests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let valid = CGSize(width: 452, height: 272)
        SharedStore.setResolvedKeyboardSize(valid, orientation: .vertical, in: defaults)
        for width: CGFloat in [0, -1, .nan, .infinity] {
            SharedStore.setResolvedKeyboardSize(CGSize(width: width, height: 272), orientation: .vertical, in: defaults)
            #expect(SharedStore.resolvedKeyboardSize(orientation: .vertical, in: defaults) == valid)
        }
    }
}
