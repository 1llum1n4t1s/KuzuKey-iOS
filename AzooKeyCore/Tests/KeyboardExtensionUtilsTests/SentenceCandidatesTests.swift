import KanaKanjiConverterModule
import KeyboardExtensionUtils
import Testing

struct SentenceCandidatesTests {
    private func candidate(_ words: [(String, String)], metadata: DicdataElementMetadata = .empty) -> Candidate {
        Candidate(
            text: words.map(\.0).joined(),
            value: -10,
            composingCount: .surfaceCount(words.map(\.1.count).reduce(0, +)),
            lastMid: MIDData.一般.mid,
            data: words.map { DicdataElement(word: $0.0, ruby: $0.1, cid: CIDData.一般名詞.cid, mid: MIDData.一般.mid, value: -10, metadata: metadata) }
        )
    }

    private func merge(_ sentences: [String], into candidates: [Candidate] = [], reading: String) -> [Candidate] {
        SentenceCandidates.merging(sentences, into: candidates, reading: reading, composingCount: .surfaceCount(reading.count))
    }

    /// 文節ごとの表記と読み
    private func clauses(_ sentence: String, reading: String) -> [String] {
        self.merge([sentence], reading: reading).first?.data.map { "\($0.word)/\($0.ruby)" } ?? []
    }

    @Test func putsSentencesBeforeTheCandidatesWithoutDuplicates() {
        let candidates = [candidate([("厚い", "アツイ"), ("日", "ヒ")]), candidate([("暑い", "アツイ"), ("日", "ヒ")])]
        let result = merge(["暑い日", "熱い日"], into: candidates, reading: "あついひ")
        #expect(result.map(\.text) == ["暑い日", "熱い日", "厚い日"])
        // 変換器の候補は語の情報ごと使って学習し、モデルだけが作った文は学習しない
        #expect(result[0].data.count == 2)
        #expect(result.map(\.isLearningTarget) == [true, false, true])
        #expect(result[1].reads(as: "あついひ"))
    }

    @Test func splitsASentenceIntoClauses() {
        #expect(clauses("私は学校に行った", reading: "わたしはがっこうにいった") == ["私は/ワタシハ", "学校に/ガッコウニ", "行った/イッタ"])
        #expect(clauses("お母は母", reading: "おははははは") == ["お母は/オハハハ", "母/ハハ"])
        #expect(clauses("ジョン・スミス", reading: "じょんすみす") == ["ジョン・スミス/ジョンスミス"])
    }

    @Test func dividesTheClausesAsTheConverterDoes() throws {
        let sentence = try #require(merge(["私は学校に行った"], reading: "わたしはがっこうにいった").first)
        #expect(Candidate.makePrefixClauseCandidate(data: sentence.data).text == "私は")
    }

    @Test(arguments: ["学校へ行った", "学校に行ったよ", "", "がっこう"])
    func dropsASentenceThatDoesNotMatchTheReading(_ sentence: String) {
        #expect(merge([sentence], reading: "がっこうにいった").isEmpty)
    }

    @Test func keepsTheWordsOfTheUserFirst() {
        let registered = candidate([("田仲", "タナカ"), ("に", "ニ")], metadata: .isFromUserDictionary)
        #expect(merge(["田中に"], into: [registered], reading: "たなかに").map(\.text) == ["田仲に", "田中に"])
        #expect(merge(["田仲に", "田中に"], into: [registered], reading: "たなかに").map(\.text) == ["田仲に", "田中に"])
        let learned = candidate([("田仲", "タナカ")], metadata: .isLearned)
        #expect(merge(["田中"], into: [learned], reading: "たなか").map(\.text) == ["田仲", "田中"])
        // 語をつないだだけの学習では、モデルの文を優先する
        let joined = candidate([("田仲", "タナカ"), ("に", "ニ")], metadata: .isLearned)
        #expect(merge(["田中に"], into: [joined], reading: "たなかに").map(\.text) == ["田中に", "田仲に"])
    }

    @Test func separatesTheUnfinishedRomaji() throws {
        let split = try #require(SentenceCandidates.split(reading: "わたしh"))
        #expect(split == ("ワタシ", "h"))
        #expect(merge(["私h"], reading: "わたしh").map(\.text) == ["私h"])
        #expect(SentenceCandidates.split(reading: "あ") == nil)
        #expect(SentenceCandidates.split(reading: "123") == nil)
        #expect(SentenceCandidates.split(reading: "hello") == nil)
    }
}
