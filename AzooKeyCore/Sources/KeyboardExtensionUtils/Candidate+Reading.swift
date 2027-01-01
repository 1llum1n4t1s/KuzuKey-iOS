import Foundation
public import KanaKanjiConverterModule
import SwiftUtils

public extension Candidate {
    func reads(as reading: String) -> Bool {
        self.data.reduce(into: "") { $0 += $1.ruby } == reading.toKatakana()
    }

    func readsLoosely(as reading: String) -> Bool {
        self.data.map(\.ruby).joined().looseReading == reading.toKatakana().looseReading
    }

    var isSingleClause: Bool {
        !self.data.isEmpty && Candidate.makePrefixClauseCandidate(data: self.data).data.count == self.data.count
    }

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
    var looseReading: String {
        let small: [Unicode.Scalar: Unicode.Scalar] = ["ァ": "ア", "ィ": "イ", "ゥ": "ウ", "ェ": "エ", "ォ": "オ", "ッ": "ツ", "ャ": "ヤ", "ュ": "ユ", "ョ": "ヨ", "ヮ": "ワ"]
        var result = String.UnicodeScalarView()
        for scalar in self.decomposedStringWithCanonicalMapping.unicodeScalars where scalar != "\u{3099}" && scalar != "\u{309A}" {
            result.append(small[scalar] ?? scalar)
        }
        return String(result)
    }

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
