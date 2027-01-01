import KanaKanjiConverterModule
import SwiftUtils

enum SentenceAlignment {
    private struct Segment {
        var text: String
        var isKana: Bool
    }

    static func clauses(of sentence: String, reading: String) -> [(word: String, ruby: String)]? {
        let segments = self.segments(of: sentence)
        guard let lengths = self.lengths(of: segments, in: Array(reading.toKatakana())) else {
            return nil
        }
        var rest = Substring(reading.toKatakana())
        var clauses: [(word: String, ruby: String)] = []
        for (index, segment) in segments.enumerated() {
            let ruby = String(rest.prefix(lengths[index]))
            rest = rest.dropFirst(lengths[index])
            if !clauses.isEmpty, segment.isKana || index == 1 {
                clauses[clauses.count - 1].word += segment.text
                clauses[clauses.count - 1].ruby += ruby
            } else {
                clauses.append((segment.text, ruby))
            }
        }
        return clauses
    }

    private static func segments(of sentence: String) -> [Segment] {
        sentence.reduce(into: []) { result, character in
            let isKana = character.unicodeScalars.allSatisfy { ("ぁ" ... "ゔ").contains($0) || ("ァ" ... "ヴ").contains($0) || $0 == "ー" }
            if result.last?.isKana == isKana {
                result[result.count - 1].text.append(character)
            } else {
                result.append(Segment(text: String(character), isKana: isKana))
            }
        }
    }

    private static func lengths(of segments: [Segment], in reading: [Character]) -> [Int]? {
        var costs = [[Int?]](repeating: .init(repeating: nil, count: reading.count + 1), count: segments.count + 1)
        var choices = [[Int]](repeating: .init(repeating: 0, count: reading.count + 1), count: segments.count)
        costs[segments.count][reading.count] = 0
        for (index, segment) in segments.enumerated().reversed() {
            let kana = Array(segment.text.toKatakana())
            let shortest = segment.text.allSatisfy { !$0.isLetter && !$0.isNumber } ? 0 : 1
            for position in 0 ... reading.count {
                if segment.isKana {
                    if reading[position...].starts(with: kana), let cost = costs[index + 1][position + kana.count] {
                        costs[index][position] = cost
                        choices[index][position] = kana.count
                    }
                    continue
                }
                for length in shortest ..< max(shortest, reading.count - position + 1) {
                    guard let rest = costs[index + 1][position + length] else {
                        continue
                    }
                    let cost = rest + abs(length - 2 * segment.text.count)
                    if costs[index][position].map({ cost < $0 }) ?? true {
                        costs[index][position] = cost
                        choices[index][position] = length
                    }
                }
            }
        }
        guard costs[0][0] != nil else {
            return nil
        }
        var position = 0
        return segments.indices.map { index in
            defer {
                position += choices[index][position]
            }
            return choices[index][position]
        }
    }
}
