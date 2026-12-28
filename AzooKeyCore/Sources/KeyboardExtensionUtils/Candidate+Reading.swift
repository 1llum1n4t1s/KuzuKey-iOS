import Foundation
public import KanaKanjiConverterModule
import SwiftUtils

public extension Candidate {
    /// 予測や誤字の訂正ではなく、読みの全体をそのまま変換した候補かどうか
    func reads(as reading: String) -> Bool {
        self.data.reduce(into: "") { $0 += $1.ruby } == reading.toKatakana()
    }

    /// 濁点と小書きの違いを誤字とみなして訂正した候補も含めて、読みの全体を変換したものかどうか。
    /// 変換器は同じ表記の候補を1つにまとめるので、「はし」の「橋」が、訂正した「バシ」の読みで並ぶことがある。
    func readsLoosely(as reading: String) -> Bool {
        self.data.map(\.ruby).joined().looseReading == reading.toKatakana().looseReading
    }

    var isSingleClause: Bool {
        !self.data.isEmpty && Candidate.makePrefixClauseCandidate(data: self.data).data.count == self.data.count
    }

    /// 先頭に出したこの候補を`committed`に直して確定したとき、誤って覚えた疑いのある句。
    /// 変換器は確定した語をつないだ句（「で内容にしてください」）も覚えるので、忘れないと直しても先頭に戻る。
    /// 「伊藤さん」と「伊東さん」のように漢字だけが違うものは、使い分けるので含めない。
    func rejectedPhrases(committed: String) -> [DicdataElement] {
        let committed = committed.kanaShape
        return self.data.filter { element in
            element.metadata.contains(.isLearned)
                && element.word.unicodeScalars.contains { $0.isKanji }
                && element.word.unicodeScalars.contains { ("ぁ"..."ゖ").contains($0) }
                && !committed.contains(element.word.kanaShape)
        }
    }
}

private extension Unicode.Scalar {
    var isKanji: Bool {
        self == "々" || self.properties.isUnifiedIdeograph || ("\u{F900}"..."\u{FAFF}").contains(self)
    }
}

private extension String {
    /// 濁点・半濁点を除き、小書きを大きくしたもの
    var looseReading: String {
        let small: [Unicode.Scalar: Unicode.Scalar] = ["ァ": "ア", "ィ": "イ", "ゥ": "ウ", "ェ": "エ", "ォ": "オ", "ッ": "ツ", "ャ": "ヤ", "ュ": "ユ", "ョ": "ヨ", "ヮ": "ワ"]
        var result = String.UnicodeScalarView()
        for scalar in self.decomposedStringWithCanonicalMapping.unicodeScalars where scalar != "\u{3099}" && scalar != "\u{309A}" {
            result.append(small[scalar] ?? scalar)
        }
        return String(result)
    }

    /// 続く漢字を1つの印に替え、数字の幅をそろえたもの。かなの並びだけを比べるために使う。
    var kanaShape: String {
        var shape = String.UnicodeScalarView()
        for scalar in self.unicodeScalars {
            if scalar.isKanji {
                if shape.last != "\0" {
                    shape.append("\0")
                }
            } else if ("０"..."９").contains(scalar), let digit = Unicode.Scalar(scalar.value - 0xFEE0) {
                shape.append(digit)
            } else {
                shape.append(scalar)
            }
        }
        return String(shape)
    }
}
