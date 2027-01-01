import KanaKanjiConverterModule
import SwiftUtils

public enum SentenceCandidates {
    private static let limit = 3

    public static func split(reading: String) -> (kana: String, rest: String)? {
        let rest = String(reading.reversed().prefix { $0.isASCII && $0.isLetter }.reversed())
        let kana = reading.dropLast(rest.count).toKatakana()
        guard kana.count > 1, kana.contains(where: { ("ァ" ... "ヴ").contains($0) }) else {
            return nil
        }
        return (kana, rest)
    }

    public static func merging(_ sentences: [String], into candidates: [Candidate], reading: String, composingCount: ComposingCount) -> [Candidate] {
        let preferred = candidates.first { $0.reads(as: reading) }
        var result: [Candidate] = []
        if let preferred, self.isChosenByUser(preferred, sentence: sentences.first ?? "") {
            result.append(preferred)
        }
        for sentence in sentences where !result.contains(where: { $0.text == sentence }) {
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
            data: clauses.map {
                DicdataElement(word: $0.word, ruby: $0.ruby, lcid: CIDData.一般名詞.cid, rcid: CIDData.係助詞ハ.cid, mid: MIDData.一般.mid, value: -10)
            },
            isLearningTarget: false
        )
    }
}
