import Foundation
import KanaKanjiConverterModule
import KeyboardExtensionUtils
import Testing

struct RelativeDateExpressionTests {
    private let tokyo = TimeZone(identifier: "Asia/Tokyo")!

    private func date(_ text: String) throws -> Date {
        try #require(ISO8601DateFormatter().date(from: text))
    }

    private func texts(_ reading: String, at now: String) throws -> [String] {
        RelativeDateExpression.texts(for: reading, now: try date(now), timeZone: tokyo)
    }

    @Test func daysCrossMonthAndYear() throws {
        let now = "2026-12-31T12:00:00+09:00"
        try #expect(texts("きのう", at: now) == ["2026/12/30", "2026年12月30日", "令和8年12月30日"])
        try #expect(texts("きょう", at: now) == ["2026/12/31", "2026年12月31日", "令和8年12月31日"])
        try #expect(texts("あした", at: now) == ["2027/1/1", "2027年1月1日", "令和9年1月1日"])
    }

    @Test func dayFollowsTheTimeZone() throws {
        // 協定世界時ではまだ11月30日
        try #expect(texts("きょう", at: "2026-11-30T15:00:00Z").first == "2026/12/1")
    }

    @Test func years() throws {
        let now = "2026-12-01T12:00:00+09:00"
        try #expect(texts("ことし", at: now) == ["2026年", "令和8年"])
        try #expect(texts("きょねん", at: now) == ["2025年", "令和7年"])
        try #expect(texts("らいねん", at: now) == ["2027年", "令和9年"])
        try #expect(texts("らいねn", at: now) == ["2027年", "令和9年"])
    }

    @Test func otherReadingsHaveNoDate() throws {
        for reading in ["", "n", "きょうと", "きょ"] {
            try #expect(texts(reading, at: "2026-12-01T12:00:00+09:00") == [])
        }
    }

    @Test func readingOfTheCandidateEndsWithN() {
        var inputData = ComposingText()
        inputData.insertAtCursorPosition("rainen", inputStyle: .roman2kana)
        let result = RelativeDateExpression.inserting(into: [], inputData: inputData)
        #expect(result.count == 2)
        #expect(result.first?.data.first?.ruby == "ライネン")
    }

    @Test func candidatesAreInsertedOnceAndNotLearned() {
        func candidate(_ text: String) -> Candidate {
            Candidate(text: text, value: 0, composingCount: .inputCount(3), lastMid: MIDData.一般.mid, data: [])
        }
        var inputData = ComposingText()
        inputData.insertAtCursorPosition("きょう", inputStyle: .direct)
        let now = Date()
        let expected = RelativeDateExpression.texts(for: "きょう", now: now)
        let candidates = ["今日", "京", "強", "教", expected[1]].map(candidate)
        let result = RelativeDateExpression.inserting(into: candidates, inputData: inputData, now: now)
        #expect(result.map(\.text) == ["今日", "京", "強", expected[0], expected[2], "教", expected[1]])
        #expect(!result[3].isLearningTarget)
        #expect(result[3].composingCount == .inputCount(3))
        #expect(RelativeDateExpression.inserting(into: [], inputData: inputData, now: now).map(\.text) == expected)
    }
}
