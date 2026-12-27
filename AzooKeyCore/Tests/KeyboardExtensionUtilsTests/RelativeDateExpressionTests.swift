import KanaKanjiConverterModule
import KeyboardExtensionUtils
import XCTest

final class RelativeDateExpressionTests: XCTestCase {
    private let tokyo = TimeZone(identifier: "Asia/Tokyo")!

    private func date(_ text: String) throws -> Date {
        try XCTUnwrap(ISO8601DateFormatter().date(from: text))
    }

    private func texts(_ reading: String, at now: String) throws -> [String] {
        RelativeDateExpression.texts(for: reading, now: try date(now), timeZone: tokyo)
    }

    func testDaysCrossMonthAndYear() throws {
        let now = "2026-12-31T12:00:00+09:00"
        XCTAssertEqual(try texts("きのう", at: now), ["2026/12/30", "2026年12月30日", "令和8年12月30日"])
        XCTAssertEqual(try texts("きょう", at: now), ["2026/12/31", "2026年12月31日", "令和8年12月31日"])
        XCTAssertEqual(try texts("あした", at: now), ["2027/1/1", "2027年1月1日", "令和9年1月1日"])
    }

    func testDayFollowsTheTimeZone() throws {
        // 協定世界時ではまだ11月30日
        XCTAssertEqual(try texts("きょう", at: "2026-11-30T15:00:00Z").first, "2026/12/1")
    }

    func testYears() throws {
        let now = "2026-12-01T12:00:00+09:00"
        XCTAssertEqual(try texts("ことし", at: now), ["2026年", "令和8年"])
        XCTAssertEqual(try texts("きょねん", at: now), ["2025年", "令和7年"])
        XCTAssertEqual(try texts("らいねん", at: now), ["2027年", "令和9年"])
        XCTAssertEqual(try texts("らいねn", at: now), ["2027年", "令和9年"])
    }

    func testOtherReadingsHaveNoDate() throws {
        for reading in ["", "n", "きょうと", "きょ"] {
            XCTAssertEqual(try texts(reading, at: "2026-12-01T12:00:00+09:00"), [])
        }
    }

    func testReadingOfTheCandidateEndsWithN() {
        var inputData = ComposingText()
        inputData.insertAtCursorPosition("rainen", inputStyle: .roman2kana)
        let result = RelativeDateExpression.inserting(into: [], inputData: inputData)
        XCTAssertEqual(result.count, 2)
        XCTAssertEqual(result.first?.data.first?.ruby, "ライネン")
    }

    func testCandidatesAreInsertedOnceAndNotLearned() {
        func candidate(_ text: String) -> Candidate {
            Candidate(text: text, value: 0, composingCount: .inputCount(3), lastMid: MIDData.一般.mid, data: [])
        }
        var inputData = ComposingText()
        inputData.insertAtCursorPosition("きょう", inputStyle: .direct)
        let now = Date()
        let expected = RelativeDateExpression.texts(for: "きょう", now: now)
        let candidates = ["今日", "京", "強", "教", expected[1]].map(candidate)
        let result = RelativeDateExpression.inserting(into: candidates, inputData: inputData, now: now)
        XCTAssertEqual(result.map(\.text), ["今日", "京", "強", expected[0], expected[2], "教", expected[1]])
        XCTAssertFalse(result[3].isLearningTarget)
        XCTAssertEqual(result[3].composingCount, .inputCount(3))
        XCTAssertEqual(RelativeDateExpression.inserting(into: [], inputData: inputData, now: now).map(\.text), expected)
    }
}
