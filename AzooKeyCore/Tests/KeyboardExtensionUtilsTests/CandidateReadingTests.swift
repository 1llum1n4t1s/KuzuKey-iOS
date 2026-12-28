import KanaKanjiConverterModule
import KeyboardExtensionUtils
import Testing

struct CandidateReadingTests {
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

    @Test func readsAsTheWholeReading() {
        let value = candidate([("橋", "ハシ", noun), ("は", "ハ", particle)])
        #expect(value.reads(as: "はしは"))
        #expect(!value.reads(as: "はし"))
    }

    @Test func readsLooselyIgnoresCorrectionsButNotPredictions() {
        #expect(candidate([("橋", "バシ", noun)]).readsLoosely(as: "はし"))
        #expect(candidate([("賞", "ショウ", noun)]).readsLoosely(as: "しよう"))
        #expect(!candidate([("柱", "ハシラ", noun)]).readsLoosely(as: "はし"))
    }

    @Test func singleClause() {
        #expect(candidate([("橋", "ハシ", noun), ("は", "ハ", particle)]).isSingleClause)
        #expect(!candidate([("橋", "ハシ", noun), ("は", "ハ", particle), ("端", "ハシ", noun)]).isSingleClause)
        #expect(!candidate([]).isSingleClause)
    }

    @Test func rejectsAPhraseWhoseKanaDiffers() {
        let value = candidate([("これ", "コレ", noun), ("で内容にしてください", "デナイヨウニシテクダサイ", noun)])
        #expect(value.rejectedPhrases(committed: "これで無いようにしてください").map(\.word) == ["で内容にしてください"])
        #expect(value.rejectedPhrases(committed: "それで内容にしてください") == [])
    }

    @Test func keepsWordsThatDifferOnlyInKanjiOrDigitWidth() {
        #expect(candidate([("伊藤さん", "イトウサン", noun)]).rejectedPhrases(committed: "伊東さん") == [])
        #expect(candidate([("佐々木さん", "ササキサン", noun)]).rejectedPhrases(committed: "笹木さん") == [])
        #expect(candidate([("3番目に", "3バンメニ", noun)]).rejectedPhrases(committed: "３番目に") == [])
    }

    @Test func keepsWordsThatWereNotLearned() {
        #expect(candidate([("で内容に", "デナイヨウニ", noun)], metadata: .empty).rejectedPhrases(committed: "でないように") == [])
    }
}
