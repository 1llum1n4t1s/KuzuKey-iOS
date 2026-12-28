import KanaKanjiConverterModule
import KeyboardExtensionUtils
import XCTest

final class CandidateReadingTests: XCTestCase {
    private func candidate(_ words: [(String, String, Int)], metadata: DicdataElementMetadata = .isLearned) -> Candidate {
        Candidate(
            text: words.map(\.0).joined(),
            value: -10,
            composingCount: .surfaceCount(1),
            lastMid: MIDData.一般.mid,
            data: words.map { DicdataElement(word: $0.0, ruby: $0.1, cid: $0.2, mid: MIDData.一般.mid, value: -10, metadata: metadata) }
        )
    }

    private let noun = CIDData.一般名詞.cid
    /// 係助詞の「は」
    private let particle = 261

    func testReadsAsTheWholeReading() {
        let value = candidate([("橋", "ハシ", noun), ("は", "ハ", particle)])
        XCTAssertTrue(value.reads(as: "はしは"))
        XCTAssertFalse(value.reads(as: "はし"))
    }

    func testReadsLooselyIgnoresCorrectionsButNotPredictions() {
        XCTAssertTrue(candidate([("橋", "バシ", noun)]).readsLoosely(as: "はし"))
        XCTAssertTrue(candidate([("賞", "ショウ", noun)]).readsLoosely(as: "しよう"))
        XCTAssertFalse(candidate([("柱", "ハシラ", noun)]).readsLoosely(as: "はし"))
    }

    func testSingleClause() {
        XCTAssertTrue(candidate([("橋", "ハシ", noun), ("は", "ハ", particle)]).isSingleClause)
        XCTAssertFalse(candidate([("橋", "ハシ", noun), ("は", "ハ", particle), ("端", "ハシ", noun)]).isSingleClause)
        XCTAssertFalse(candidate([]).isSingleClause)
    }

    func testRejectsAPhraseWhoseKanaDiffers() {
        let value = candidate([("これ", "コレ", noun), ("で内容にしてください", "デナイヨウニシテクダサイ", noun)])
        XCTAssertEqual(value.rejectedPhrases(committed: "これで無いようにしてください").map(\.word), ["で内容にしてください"])
        XCTAssertEqual(value.rejectedPhrases(committed: "それで内容にしてください"), [])
    }

    func testKeepsWordsThatDifferOnlyInKanjiOrDigitWidth() {
        XCTAssertEqual(candidate([("伊藤さん", "イトウサン", noun)]).rejectedPhrases(committed: "伊東さん"), [])
        XCTAssertEqual(candidate([("佐々木さん", "ササキサン", noun)]).rejectedPhrases(committed: "笹木さん"), [])
        XCTAssertEqual(candidate([("3番目に", "3バンメニ", noun)]).rejectedPhrases(committed: "３番目に"), [])
    }

    func testKeepsWordsThatWereNotLearned() {
        XCTAssertEqual(candidate([("で内容に", "デナイヨウニ", noun)], metadata: .empty).rejectedPhrases(committed: "でないように"), [])
    }
}
