import KanaKanjiConverterModule
import SwiftUtils

/// 「〜にしよう」「〜としよう」で終わる入力では、「〜に使用」ではなく「〜にしよう」を先頭にする。
/// 辞書もZenzaiも名詞の「使用」を強く選ぶので、点数ではなく並びを直す。
public enum VolitionalExpression {
    /// 「で使用」「を使用」はよく打つので含めない
    private static let particles: Set<Character> = ["に", "と"]
    private static let endings: Set<String> = ["", "か", "かな", "ね", "よ", "。", "！", "？", "か？"]
    private static let nouns = ["使用", "仕様", "試用", "私用"]

    /// - Parameter leftText: カーソルの左にある、確定済みの文章。読みが「しよう」から始まるときだけ使う
    public static func prioritizing(_ candidates: [Candidate], reading: String, leftText: @autoclosure () -> String) -> [Candidate] {
        guard let range = reading.range(of: "しよう", options: .backwards) else {
            return candidates
        }
        let before = reading[..<range.lowerBound]
        let ending = String(reading[range.upperBound...])
        guard endings.contains(ending),
              let particle = before.isEmpty ? leftText().last : before.last, particles.contains(particle),
              let top = candidates.first, !top.text.hasSuffix("しよう" + ending) else {
            return candidates
        }
        // 「としよう」が「と使用し」、「としようか」が「と仕様が」になるように、予測や誤字の訂正で名詞にした候補が前にあることもある
        let last = candidates.firstIndex { $0.reads(as: reading) } ?? 0
        for index in 0...last {
            guard let candidate = replacingNoun(in: candidates[index], before: String(before), ending: ending) else {
                continue
            }
            var result = candidates
            if let existing = candidates.firstIndex(where: { $0.text == candidate.text && $0.reads(as: reading) }) {
                result.insert(result.remove(at: existing), at: min(index, existing))
            } else {
                result.insert(candidate, at: index)
            }
            return result
        }
        return candidates
    }

    /// 候補の名詞から後ろを、打ったとおりの「しよう」と語尾に替える
    private static func replacingNoun(in candidate: Candidate, before: String, ending: String) -> Candidate? {
        for noun in nouns {
            guard let index = candidate.data.lastIndex(where: { $0.word.contains(noun) }) else {
                continue
            }
            var element = candidate.data[index]
            guard let wordRange = element.word.range(of: noun, options: .backwards),
                  let rubyRange = element.ruby.range(of: "シヨウ", options: .backwards) else {
                continue
            }
            var data = Array(candidate.data[..<index])
            let stem = data.map(\.word).joined() + element.word[..<wordRange.lowerBound]
            let stemRuby = data.map(\.ruby).joined() + element.ruby[..<rubyRange.lowerBound]
            guard stemRuby == before.toKatakana(),
                  // 「ポイント使用」のように、語の終わりが助詞と同じ読みのことがある
                  before.isEmpty || stem.last == before.last else {
                continue
            }
            // 「に使用」のように続けて覚えた候補は、利用者が選んだものなので動かさない
            if let particle = stem.last,
               candidate.data.contains(where: { $0.metadata.contains(.isLearned) && $0.word.contains("\(particle)\(noun)") }) {
                return nil
            }
            element.word = element.word[..<wordRange.lowerBound] + "しよう" + ending
            element.ruby = element.ruby[..<rubyRange.lowerBound] + "シヨウ" + ending.toKatakana()
            data.append(element)
            return Candidate(
                text: stem + "しよう" + ending,
                value: candidate.value,
                composingCount: .surfaceCount((before + "しよう" + ending).count),
                lastMid: candidate.lastMid,
                data: data,
                // 品詞が名詞のままなので覚えない
                isLearningTarget: false
            )
        }
        return nil
    }
}
