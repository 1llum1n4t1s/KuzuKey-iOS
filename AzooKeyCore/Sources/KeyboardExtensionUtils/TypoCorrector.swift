public import KanaKanjiConverterModule
import SwiftUtils

@MainActor public struct TypoCorrector {
    public struct Correction {
        public var reading: String
        public var candidate: Candidate
    }

    struct Tuning {
        var searchBelow: Float = -3
        var adopt: Float = 10
        var lengthBonus: Float = 3
        var margin = 2
    }

    private struct Variant {
        var reading: [Character]
        var region: Range<Int>
    }

    private let convert: (String) -> Candidate?
    private let tuning: Tuning

    public init(convert: @escaping (String) -> Candidate?) {
        self.init(tuning: .init(), convert: convert)
    }

    init(tuning: Tuning, convert: @escaping (String) -> Candidate?) {
        self.tuning = tuning
        self.convert = convert
    }

    public func correction(of input: [ComposingText.InputElement], shown: Candidate?) async -> Correction? {
        let lengths = Self.readingLengths(of: input)
        let typed = Array(Self.reading(of: input))
        guard typed.count > 1, typed.allSatisfy({ !$0.isLetter || !$0.isASCII }), let plain = self.convert(String(typed)), let word = self.unnaturalWord(in: plain, shown: shown, length: typed.count) else {
            return nil
        }
        let region = word.region
        guard let base = self.score(typed[region]) else {
            return nil
        }
        var best: (score: Float, reading: [Character])?
        for variant in self.variants(of: input, lengths: lengths, typed: typed, word: word.word, region: region) {
            await Task.yield()
            guard !Task.isCancelled else {
                return nil
            }
            if let score = self.score(variant.reading[variant.region]), score > best?.score ?? -.infinity {
                best = (score, variant.reading)
            }
        }
        guard let best, best.score - base >= self.tuning.adopt else {
            return nil
        }
        let reading = String(best.reading)
        return self.convert(reading).map { .init(reading: reading, candidate: $0) }
    }

    private func unnaturalWord(in plain: Candidate, shown: Candidate?, length: Int) -> (word: Range<Int>, region: Range<Int>)? {
        let words = Self.words(of: plain)
        guard words.last?.range.upperBound == length, Float(plain.value) < self.tuning.searchBelow * Float(length) else {
            return nil
        }
        let preferred = (shown.map(Self.words) ?? []).filter { !$0.element.metadata.isDisjoint(with: [.isLearned, .isFromUserDictionary]) }
        let weakest = words.indices
            .filter { index in !words[index].range.isEmpty && !preferred.contains { $0.range.overlaps(words[index].range) } }
            .min { Float(words[$0].element.value()) / Float(words[$0].range.count) < Float(words[$1].element.value()) / Float(words[$1].range.count) }
        guard let weakest else {
            return nil
        }
        let region = words[max(weakest - 1, 0)].range.lowerBound ..< words[min(weakest + 1, words.count - 1)].range.upperBound
        return (words[weakest].range, region)
    }

    private static func words(of candidate: Candidate) -> [(element: DicdataElement, range: Range<Int>)] {
        var words: [(element: DicdataElement, range: Range<Int>)] = []
        for element in candidate.data {
            let start = words.last?.range.upperBound ?? 0
            words.append((element, start ..< start + element.ruby.count))
        }
        return words
    }

    private func variants(of input: [ComposingText.InputElement], lengths: [Int], typed: [Character], word: Range<Int>, region: Range<Int>) -> [Variant] {
        guard let first = lengths.firstIndex(where: { $0 > word.lowerBound }), let last = lengths.firstIndex(where: { $0 >= word.upperBound }) else {
            return []
        }
        var seen: Set<[Character]> = [typed]
        var variants: [Variant] = []
        for index in max(first - self.tuning.margin, 0) ... min(last + self.tuning.margin, input.count - 1) {
            for substitute in TypoVariants.substitutes(for: input[index]) {
                var fixed = input
                fixed[index] = substitute
                let reading = Array(Self.reading(of: fixed))
                let end = region.upperBound + reading.count - typed.count
                guard end > region.lowerBound, reading[..<region.lowerBound] == typed[..<region.lowerBound], reading[end...] == typed[region.upperBound...],
                      !reading.contains(where: { $0.isASCII && $0.isLetter }), seen.insert(reading).inserted else {
                    continue
                }
                variants.append(.init(reading: reading, region: region.lowerBound ..< end))
            }
        }
        return variants
    }

    private func score(_ reading: ArraySlice<Character>) -> Float? {
        self.convert(String(reading)).map { Float($0.value) + self.tuning.lengthBonus * Float(reading.count) }
    }

    private static func reading(of input: [ComposingText.InputElement]) -> String {
        var text = ComposingText()
        text.insertAtCursorPosition(input)
        return text.convertTarget
    }

    private static func readingLengths(of input: [ComposingText.InputElement]) -> [Int] {
        input.indices.map { self.reading(of: Array(input[...$0])).count }
    }
}
