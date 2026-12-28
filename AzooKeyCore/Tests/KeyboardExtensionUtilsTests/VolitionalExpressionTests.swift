import KanaKanjiConverterModule
import KeyboardExtensionUtils
import XCTest

final class VolitionalExpressionTests: XCTestCase {
    private func candidate(_ words: [(String, String)], metadata: DicdataElementMetadata = .empty) -> Candidate {
        Candidate(
            text: words.map(\.0).joined(),
            value: -10,
            composingCount: .surfaceCount(words.map(\.1.count).reduce(0, +)),
            lastMid: MIDData.一般.mid,
            data: words.map { DicdataElement(word: $0.0, ruby: $0.1, cid: CIDData.一般名詞.cid, mid: MIDData.一般.mid, value: -10, metadata: metadata) }
        )
    }

    private func texts(_ candidates: [Candidate], reading: String, leftText: String = "") -> [String] {
        VolitionalExpression.prioritizing(candidates, reading: reading, leftText: leftText).map(\.text)
    }

    private let use = [("明日", "アシタ"), ("に", "ニ"), ("使用", "シヨウ")]

    func testMovesTheExistingCandidateToTheFront() {
        let candidates = [candidate(use), candidate([("明日", "アシタ"), ("に", "ニ"), ("しよう", "シヨウ")])]
        XCTAssertEqual(texts(candidates, reading: "あしたにしよう"), ["明日にしよう", "明日に使用"])
    }

    func testMakesTheMissingCandidateWithoutLearningIt() throws {
        let result = VolitionalExpression.prioritizing([candidate(use + [("か", "カ")])], reading: "あしたにしようか", leftText: "")
        XCTAssertEqual(result.map(\.text), ["明日にしようか", "明日に使用か"])
        XCTAssertFalse(try XCTUnwrap(result.first).isLearningTarget)
        XCTAssertEqual(result.first?.composingCount, result.last?.composingCount)
    }

    func testUsesTheTextBeforeTheCursor() {
        let candidates = [candidate([("使用", "シヨウ")]), candidate([("しよう", "シヨウ")])]
        XCTAssertEqual(texts(candidates, reading: "しよう", leftText: "明日に").first, "しよう")
        XCTAssertEqual(texts(candidates, reading: "しよう", leftText: "電源を").first, "使用")
        XCTAssertEqual(texts(candidates, reading: "しよう").first, "使用")
    }

    func testPrefersTheTypedReadingOverACorrectionToTheNoun() {
        let candidates = [
            candidate([("休み", "ヤスミ"), ("と", "ト"), ("仕様", "シヨウ"), ("が", "ガ")]),
            candidate([("休み", "ヤスミ"), ("と", "ト"), ("しよう", "シヨウ"), ("か", "カ")]),
        ]
        XCTAssertEqual(texts(candidates, reading: "やすみとしようか"), ["休みとしようか", "休みと仕様が"])
    }

    func testMakesTheCandidateFromAPredictionOfTheNoun() throws {
        let candidates = [
            candidate([("旅行", "リョコウ"), ("と", "ト"), ("使用し", "シヨウシ")]),
            candidate([("旅行", "リョコウ"), ("と", "ト"), ("止揚", "シヨウ")]),
        ]
        let result = VolitionalExpression.prioritizing(candidates, reading: "りょこうとしよう", leftText: "")
        XCTAssertEqual(result.map(\.text), ["旅行としよう", "旅行と使用し", "旅行と止揚"])
        XCTAssertEqual(try XCTUnwrap(result.first).composingCount, .surfaceCount(8))
        XCTAssertTrue(try XCTUnwrap(result.first).reads(as: "りょこうとしよう"))
    }

    func testLeadsWhenACorrectionToAnotherWordIsFirst() {
        let candidates = [
            candidate([("旅行", "リョコウ"), ("途上", "トジョウ")]),
            candidate([("旅行", "リョコウ"), ("と", "ト"), ("小", "ショウ")]),
        ]
        XCTAssertEqual(texts(candidates, reading: "りょこうとしよう"), ["旅行としよう", "旅行途上", "旅行と小"])
        XCTAssertEqual(texts([candidate([("今年", "コトシ"), ("用", "ヨウ")]), candidate([("こと", "コト"), ("使用", "シヨウ")])], reading: "ことしよう").first, "今年用")
    }

    func testLeavesAWordWhoseReadingEndsLikeAParticle() {
        XCTAssertEqual(texts([candidate([("ポイント", "ポイント"), ("使用", "シヨウ")])], reading: "ぽいんとしよう"), ["ポイント使用"])
        // 下の候補だけが助詞で終わっていても、上の候補に従う
        let candidates = [candidate([("ソフト", "ソフト"), ("使用", "シヨウ")]), candidate([("祖父", "ソフ"), ("と", "ト"), ("使用", "シヨウ")])]
        XCTAssertEqual(texts(candidates, reading: "そふとしよう").first, "ソフト使用")
        XCTAssertEqual(texts([candidate([("ソフト", "ソフト"), ("賞", "ショウ")])] + candidates, reading: "そふとしよう").first, "ソフト賞")
    }

    func testLeavesOtherSentences() {
        XCTAssertEqual(texts([candidate([("電源", "デンゲン"), ("を", "ヲ"), ("使用", "シヨウ")])], reading: "でんげんをしよう"), ["電源を使用"])
        XCTAssertEqual(texts([candidate(use + [("する", "スル")])], reading: "あしたにしようする"), ["明日に使用する"])
    }

    func testLeavesALearnedPhrase() {
        let learned = candidate([("明日", "アシタ"), ("に使用", "ニシヨウ")], metadata: .isLearned)
        XCTAssertEqual(texts([learned], reading: "あしたにしよう"), ["明日に使用"])
        // 名詞だけを覚えていても動かす
        XCTAssertEqual(texts([candidate(use, metadata: .isLearned)], reading: "あしたにしよう").first, "明日にしよう")
    }
}
