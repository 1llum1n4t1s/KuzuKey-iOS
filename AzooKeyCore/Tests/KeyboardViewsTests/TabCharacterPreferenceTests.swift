@testable import KeyboardViews
import XCTest

final class TabCharacterPreferenceTests: XCTestCase {
    private typealias Item = TabCharacterPreference.RecentlyUsedItem

    func test_oldHistoryIsReadAndKeepsItsScore() throws {
        // 旧形式は利用のたびの日時を持ち、件数の項目が無い
        let now = Date().timeIntervalSinceReferenceDate
        let json = #"{"base":"😀","history":[\#(now - 200),\#(now - 100)]}"#
        let old = try JSONDecoder().decode(Item.self, from: Data(json.utf8))
        let compacted = Item(base: "😀", history: [old.history[1]], count: old.totalCount)

        XCTAssertEqual(old.totalCount, 2)
        XCTAssertEqual(compacted.score(), old.score(), accuracy: 0.1)
    }

    func test_repeatedUseKeepsOrderByCount() {
        var preference = TabCharacterPreference()
        for base in ["😀", "😀", "😀", "🐱"] {
            preference.setUsed(base: base, for: .system(.emoji))
        }
        XCTAssertEqual(preference.getRecentlyUsed(for: .system(.emoji)), ["😀", "🐱"])
    }
}
