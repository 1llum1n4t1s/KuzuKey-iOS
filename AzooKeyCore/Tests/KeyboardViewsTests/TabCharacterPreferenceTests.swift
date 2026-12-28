import Foundation
@testable import KeyboardViews
import Testing

struct TabCharacterPreferenceTests {
    private typealias Item = TabCharacterPreference.RecentlyUsedItem

    @Test func oldHistoryIsReadAndKeepsItsScore() throws {
        // 旧形式は利用のたびの日時を持ち、件数の項目が無い
        let now = Date().timeIntervalSinceReferenceDate
        let json = #"{"base":"😀","history":[\#(now - 200),\#(now - 100)]}"#
        let old = try JSONDecoder().decode(Item.self, from: Data(json.utf8))
        let compacted = Item(base: "😀", history: [old.history[1]], count: old.totalCount)

        #expect(old.totalCount == 2)
        #expect(abs(compacted.score() - old.score()) <= 0.1)
    }

    @Test func repeatedUseKeepsOrderByCount() {
        var preference = TabCharacterPreference()
        for base in ["😀", "😀", "😀", "🐱"] {
            preference.setUsed(base: base, for: .system(.emoji))
        }
        #expect(preference.getRecentlyUsed(for: .system(.emoji)) == ["😀", "🐱"])
    }
}
