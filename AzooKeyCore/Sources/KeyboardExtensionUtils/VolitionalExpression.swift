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
              let top = candidates.first, !top.text.hasSuffix("しよう" + ending),
              // 「今年用」のように、名詞ではない語が打ったとおりに読めるなら任せる
              nounPosition(in: top, after: String(before)) != nil || !top.reads(as: reading) else {
            return candidates
        }
        // 「としよう」が「と使用し」や「途上」、「としようか」が「と仕様が」になるように、予測や誤字の訂正だけが並ぶこともある。
        // 「しよう」の直前で区切れる、いちばん上の候補で、助詞の後かどうかを決める
        guard let index = candidates.firstIndex(where: { verbPosition(in: $0, after: String(before)) != nil }),
              // 「に使用」のように続けて覚えた候補は、利用者が選んだものなので動かさない
              !candidates[...index].contains(where: hasLearnedNoun),
              let candidate = replacingVerb(in: candidates[index], before: String(before), ending: ending) else {
            return candidates
        }
        var result = candidates
        if let existing = candidates.firstIndex(where: { $0.text == candidate.text && $0.reads(as: reading) }) {
            result.insert(result.remove(at: existing), at: 0)
        } else {
            result.insert(candidate, at: 0)
        }
        return result
    }

    private static func hasLearnedNoun(_ candidate: Candidate) -> Bool {
        candidate.data.contains { element in
            element.metadata.contains(.isLearned) && nouns.contains { noun in
                particles.contains { element.word.contains("\($0)\(noun)") }
            }
        }
    }

    /// 候補の中で、`before`の直後にある名詞の位置
    private static func nounPosition(in candidate: Candidate, after before: String) -> (index: Int, word: Range<String.Index>, ruby: Range<String.Index>)? {
        for noun in nouns {
            guard let index = candidate.data.lastIndex(where: { $0.word.contains(noun) }) else {
                continue
            }
            let element = candidate.data[index]
            guard let word = element.word.range(of: noun, options: .backwards),
                  let ruby = element.ruby.range(of: "シヨウ", options: .backwards) else {
                continue
            }
            let stemRuby: String = candidate.data[..<index].map(\.ruby).joined() + element.ruby[..<ruby.lowerBound]
            if stemRuby == before.toKatakana() {
                return (index, word, ruby)
            }
        }
        return nil
    }

    /// 候補の中で、`before`の直後にある語の位置
    private static func verbPosition(in candidate: Candidate, after before: String) -> (index: Int, word: String, ruby: String)? {
        if let position = nounPosition(in: candidate, after: before) {
            let element = candidate.data[position.index]
            return (position.index, String(element.word[..<position.word.lowerBound]), String(element.ruby[..<position.ruby.lowerBound]))
        }
        let expected = before.toKatakana()
        var ruby = ""
        for (index, element) in candidate.data.enumerated() {
            if ruby == expected {
                return (index, "", "")
            }
            ruby += element.ruby
        }
        return nil
    }

    /// 「と」や「仕事と」はtrue、「こと」はfalse
    private static func endsWithParticle(_ word: String?) -> Bool {
        guard let word else {
            return false
        }
        return word.count == 1 || word != word.toHiragana() || word.unicodeScalars.contains { $0.properties.isUnifiedIdeograph }
    }

    /// 候補の「しよう」に当たる語から後ろを、打ったとおりの「しよう」と語尾に替える
    private static func replacingVerb(in candidate: Candidate, before: String, ending: String) -> Candidate? {
        guard let position = verbPosition(in: candidate, after: before) else {
            return nil
        }
        var data = Array(candidate.data[..<position.index])
        let stem: String = data.map(\.word).joined() + position.word
        // 「ポイント使用」や「こと使用」のように、語の終わりが助詞と同じ読みのことがある
        guard before.isEmpty || (stem.last == before.last && (nounPosition(in: candidate, after: before) != nil || endsWithParticle(data.last?.word))) else {
            return nil
        }
        var element = candidate.data[position.index]
        element.word = position.word + "しよう" + ending
        element.ruby = position.ruby + "シヨウ" + ending.toKatakana()
        data.append(element)
        return Candidate(
            text: stem + "しよう" + ending,
            value: candidate.value,
            composingCount: .surfaceCount((before + "しよう" + ending).count),
            lastMid: candidate.lastMid,
            data: data,
            // 品詞が元の語のままなので覚えない
            isLearningTarget: false
        )
    }
}
