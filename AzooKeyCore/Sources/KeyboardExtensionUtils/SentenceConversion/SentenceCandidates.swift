import KanaKanjiConverterModule
import SwiftUtils

/// モデルが作った文を、変換器の候補に加える。
public enum SentenceCandidates {
    /// 上に加える文の数
    private static let limit = 3

    /// モデルに渡す読みと、打ちかけのローマ字。変換しない入力では nil
    public static func split(reading: String) -> (kana: String, rest: String)? {
        let rest = String(reading.reversed().prefix { $0.isASCII && $0.isLetter }.reversed())
        let kana = reading.dropLast(rest.count).toKatakana()
        // 1文字では、助詞か語の途中かを決められないので、変換器に任せる
        guard kana.count > 1, kana.contains(where: { ("ァ" ... "ヴ").contains($0) }) else {
            return nil
        }
        return (kana, rest)
    }

    /// - Parameters:
    ///   - sentences: 良い順に並んだ文
    ///   - candidates: 変換器の候補
    ///   - reading: 打った読みの全体
    public static func merging(_ sentences: [String], into candidates: [Candidate], reading: String, composingCount: ComposingCount) -> [Candidate] {
        let preferred = candidates.first { $0.reads(as: reading) }
        var result: [Candidate] = []
        if let preferred, self.isChosenByUser(preferred, sentence: sentences.first ?? "") {
            result.append(preferred)
        }
        for sentence in sentences where !result.contains(where: { $0.text == sentence }) {
            // 変換器の候補には語の情報があるので、同じ表記ならそちらを使う
            if let existing = candidates.first(where: { $0.text == sentence && $0.reads(as: reading) }) {
                result.append(existing)
            } else if let candidate = self.candidate(sentence, reading: reading, composingCount: composingCount) {
                result.append(candidate)
            }
            if result.count >= self.limit {
                break
            }
        }
        let texts = Set(result.map(\.text))
        return result + candidates.filter { !texts.contains($0.text) }
    }

    /// 利用者が登録した語が入っているか、同じ読みで前に確定した候補
    private static func isChosenByUser(_ candidate: Candidate, sentence: String) -> Bool {
        if candidate.data.count == 1, candidate.data[0].metadata.contains(.isLearned) {
            return true
        }
        return candidate.data.contains { $0.metadata.contains(.isFromUserDictionary) && !sentence.contains($0.word) }
    }

    private static func candidate(_ sentence: String, reading: String, composingCount: ComposingCount) -> Candidate? {
        guard let clauses = SentenceAlignment.clauses(of: sentence, reading: reading) else {
            return nil
        }
        return Candidate(
            text: sentence,
            value: -10,
            composingCount: composingCount,
            lastMid: MIDData.一般.mid,
            // 左を名詞、右を助詞とすると、変換器が文節の切れ目とみなす
            data: clauses.map {
                DicdataElement(word: $0.word, ruby: $0.ruby, lcid: CIDData.一般名詞.cid, rcid: CIDData.係助詞ハ.cid, mid: MIDData.一般.mid, value: -10)
            },
            // 語に正しく分けられていないので、覚えさせない
            isLearningTarget: false
        )
    }
}
