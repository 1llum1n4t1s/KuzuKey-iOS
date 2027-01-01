import Foundation

public final class SentenceConverter {
    public struct Configuration: Sendable {
        public var count = 5
        public var margin: Float = 4
        public var fluencyWeight: Float = 0.8
        public var mergeLength = 2
        public var fluencyLookahead = 10
        public var clearDifference: Float = 2
        public var maxReadingLength = 90
        public var maxContextLength = 40

        public init() {}
    }

    public struct Conversion: Sendable {
        public var sentences: [String]
        public var isComplete: Bool
    }

    private typealias Token = SentenceModel.Token

    private struct Sentence {
        var tokens: [Token] = []
        var predictions: [SentenceModel.Prediction] = []

        func logProbability(at index: Int) -> Float {
            self.predictions[index].tokens[0].logProbability
        }
    }

    private struct Edit {
        var range: Range<Int>
        var tokens: [Token]
        var score: Float
        var total: Float = 0
    }

    private struct EditKey: Hashable {
        var prefix: [Token]
        var token: Token
    }

    private struct CachedEdit {
        var edit: Edit?
        var original: [Token]
    }

    private struct FluencyKey: Hashable {
        var prefix: [Token]
        var tokens: [Token]
        var original: [Token]
    }

    private struct CachedFluency {
        var difference: Float
        var lookahead: [Token]
    }

    private enum Tag {
        static let input = "\u{EE00}"
        static let output = "\u{EE01}"
        static let context = "\u{EE02}"
    }

    private static let promptSequence: Int32 = 0
    private static let sentenceSequence: Int32 = 1
    private static let fluencySequence: Int32 = 2
    private static let editSequence: Int32 = 3

    private let model: SentenceModel
    private let configuration: Configuration
    private var loadedPrompt: [SentenceModel.Token] = []
    private var draft: [SentenceModel.Token] = []
    private var scoredSentence: [SentenceModel.Token] = []
    private var sentenceScores: [Float] = []
    private var cachedReading = ""
    private var cachedContext = ""
    private var edits: [EditKey: CachedEdit] = [:]
    private var fluencies: [FluencyKey: CachedFluency] = [:]
    private var hasSkippedEdits = false

    public init?(modelURL: URL, threads: Int? = nil, configuration: Configuration = .init()) {
        guard let model = SentenceModel(path: modelURL.path(percentEncoded: false), threads: threads ?? SentenceModel.recommendedThreadCount) else {
            return nil
        }
        self.model = model
        self.configuration = configuration
    }

    public func convert(reading: String, leftContext: String, budget: Duration, isCancelled: () -> Bool = { false }) -> Conversion {
        let deadline = ContinuousClock.now + budget
        self.hasSkippedEdits = false
        guard !reading.isEmpty, reading.count <= self.configuration.maxReadingLength else {
            return Conversion(sentences: [], isComplete: true)
        }
        let reading = Self.normalize(reading)
        let context = String(Self.normalize(leftContext).suffix(self.configuration.maxContextLength))
        self.discardCacheIfNeeded(reading: reading, context: context)
        let prompt = [self.model.bos] + self.model.tokenize((context.isEmpty ? "" : Tag.context + context) + Tag.input + reading + Tag.output)
        defer {
            self.model.remove(sequence: Self.sentenceSequence)
            self.model.remove(sequence: Self.editSequence)
        }
        guard let sentence = self.greedySentence(prompt: prompt, limit: reading.count * 2 + 8) else {
            return Conversion(sentences: [], isComplete: true)
        }
        let edits = self.scoredEdits(of: sentence, promptLength: prompt.count, context: context) {
            isCancelled() || ContinuousClock.now >= deadline
        }
        var applied: [Edit] = []
        for edit in edits where edit.total > 0 && !applied.contains(where: { $0.range.overlaps(edit.range) }) {
            applied.append(edit)
        }
        let best = Self.apply(applied, to: sentence.tokens)
        self.draft = Array(sentence.tokens.dropLast())
        let others = edits.map { edit in
            let isApplied = applied.contains { $0.range == edit.range && $0.tokens == edit.tokens }
            let kept = applied.filter { !$0.range.overlaps(edit.range) }
            let lost = applied.filter { $0.range.overlaps(edit.range) }.reduce(0) { $0 + $1.total }
            return (tokens: Self.apply(isApplied ? kept : kept + [edit], to: sentence.tokens), loss: isApplied ? edit.total : lost - edit.total)
        }.sorted { $0.loss < $1.loss }
        var results: [String] = []
        for tokens in [best] + others.map(\.tokens) where results.count < self.configuration.count {
            if let text = self.model.text(of: Array(tokens.dropLast()))?.replacingOccurrences(of: "\u{3000}", with: " "), !text.isEmpty, !results.contains(text) {
                results.append(text)
            }
        }
        return Conversion(sentences: results, isComplete: !self.hasSkippedEdits)
    }

    private static func normalize(_ text: String) -> String {
        text.replacingOccurrences(of: " ", with: "\u{3000}").replacingOccurrences(of: "\n", with: "")
    }

    private func discardCacheIfNeeded(reading: String, context: String) {
        if context != self.cachedContext || !(reading.hasPrefix(self.cachedReading) || self.cachedReading.hasPrefix(reading)) {
            self.edits = [:]
            self.fluencies = [:]
        }
        self.cachedReading = reading
        self.cachedContext = context
    }

    private static func apply(_ edits: [Edit], to tokens: [Token]) -> [Token] {
        var tokens = tokens
        for edit in edits.sorted(by: { $0.range.lowerBound > $1.range.lowerBound }) {
            tokens.replaceSubrange(edit.range, with: edit.tokens)
        }
        return tokens
    }

    private func predictions(for tokens: [Token], position: Int, sequence: Int32, outputs: Int) -> [SentenceModel.Prediction]? {
        self.model.predictions(for: tokens, position: position, sequence: sequence, outputs: outputs, count: 4)
    }

    private func load(prompt: [Token], draft: [Token]) -> [SentenceModel.Prediction]? {
        let common = min(zip(self.loadedPrompt, prompt).prefix { $0 == $1 }.count, prompt.count - 1)
        self.model.remove(sequence: Self.promptSequence, from: common)
        self.loadedPrompt = []
        guard let predictions = self.predictions(for: prompt[common...] + draft, position: common, sequence: Self.promptSequence, outputs: draft.count + 1) else {
            self.model.remove(sequence: Self.promptSequence)
            return nil
        }
        self.loadedPrompt = prompt
        self.model.remove(sequence: Self.sentenceSequence)
        self.model.copy(sequence: Self.promptSequence, to: Self.sentenceSequence, length: prompt.count + draft.count)
        self.model.remove(sequence: Self.promptSequence, from: prompt.count)
        return predictions
    }

    private func greedySentence(prompt: [Token], limit: Int) -> Sentence? {
        guard prompt.count + limit < SentenceModel.capacity else {
            return nil
        }
        if prompt.count + limit + self.scoredSentence.count > SentenceModel.capacity * 3 / 4 {
            self.resetFluency()
        }
        var guess = Array(self.draft.prefix(limit))
        guard let loaded = self.load(prompt: prompt, draft: guess) else {
            return nil
        }
        var guessed = loaded.dropFirst()
        var prediction = loaded[0]
        var sentence = Sentence()
        while sentence.tokens.count < limit {
            let token = prediction.tokens[0].token
            sentence.tokens.append(token)
            sentence.predictions.append(prediction)
            if token == self.model.eos {
                return sentence
            }
            if let next = guessed.first, guess.first == token {
                prediction = next
                guessed.removeFirst()
                guess.removeFirst()
                continue
            }
            let count = sentence.tokens.count
            guess = self.continuation(after: token, near: count - 1, in: self.draft, limit: self.draft.count)
            let position = prompt.count + count - 1
            self.model.remove(sequence: Self.sentenceSequence, from: position)
            guard let next = self.predictions(for: [token] + guess, position: position, sequence: Self.sentenceSequence, outputs: guess.count + 1) else {
                return nil
            }
            prediction = next[0]
            guessed = next.dropFirst()
        }
        return nil
    }

    private func continuation(after token: Token, near index: Int, in tokens: [Token], limit: Int) -> [Token] {
        for distance in [0, 1, -1, 2, -2, 3, -3] where tokens.indices.contains(index + distance) && tokens[index + distance] == token {
            return Array(tokens[(index + distance + 1)...].prefix(limit))
        }
        return []
    }

    private func scoredEdits(of sentence: Sentence, promptLength: Int, context: String, shouldStop: () -> Bool) -> [Edit] {
        var candidates: [(index: Int, token: Token, gap: Float)] = []
        for (index, prediction) in sentence.predictions.enumerated() {
            for item in prediction.tokens.dropFirst() where item.token != self.model.eos {
                let gap = prediction.tokens[0].logProbability - item.logProbability
                if gap < self.configuration.margin {
                    candidates.append((index, item.token, gap))
                }
            }
        }
        candidates.sort { $0.gap < $1.gap }
        var results: [Edit] = []
        for candidate in candidates {
            let key = EditKey(prefix: Array(sentence.tokens[..<candidate.index]), token: candidate.token)
            var edit: Edit?
            if let cached = self.edits[key], sentence.tokens[candidate.index...].starts(with: cached.original) {
                edit = cached.edit
            } else {
                guard !shouldStop() else {
                    self.hasSkippedEdits = true
                    continue
                }
                edit = self.edit(at: candidate.index, to: candidate.token, gap: candidate.gap, in: sentence, promptLength: promptLength)
                let end = min((edit?.range.upperBound ?? candidate.index) + self.configuration.mergeLength, sentence.tokens.count)
                if end + 3 < sentence.tokens.count {
                    self.edits[key] = CachedEdit(edit: edit, original: Array(sentence.tokens[candidate.index ..< end]))
                }
            }
            guard var edit, edit.score > -self.configuration.margin, !results.contains(where: { $0.range == edit.range && $0.tokens == edit.tokens }) else {
                continue
            }
            guard let fluency = self.fluencyDifference(of: edit, in: sentence.tokens, context: context, shouldStop: shouldStop) else {
                continue
            }
            edit.total = edit.score + self.configuration.fluencyWeight * fluency
            results.append(edit)
        }
        return results.sorted { $0.total > $1.total }
    }

    private func edit(at index: Int, to token: Token, gap: Float, in sentence: Sentence, promptLength: Int) -> Edit? {
        let original = sentence.tokens
        var tokens = [token]
        var score = -gap + sentence.logProbability(at: index)
        self.model.remove(sequence: Self.editSequence)
        self.model.copy(sequence: Self.sentenceSequence, to: Self.editSequence, length: promptLength + index)
        while tokens.count < 16 {
            let start = tokens.count - 1
            let position = promptLength + index + start
            let near = index + start
            let guess = tokens.count == 1
                ? Array(original[(index + 1)...].prefix(self.configuration.mergeLength - 1))
                : self.continuation(after: tokens[start], near: near, in: original, limit: self.configuration.mergeLength - 1)
            let input = [tokens[start]] + guess.filter { $0 != self.model.eos }
            self.model.remove(sequence: Self.editSequence, from: position)
            guard let predictions = self.predictions(for: input, position: position, sequence: Self.editSequence, outputs: input.count) else {
                return nil
            }
            for (offset, prediction) in predictions.enumerated() {
                let next = prediction.tokens[0]
                tokens.append(next.token)
                score += next.logProbability
                if let end = self.mergePoint(of: tokens, from: index, in: original) {
                    let count = next.token == self.model.eos ? 1 : self.configuration.mergeLength
                    let before = (index ..< end + count).reduce(0) { $0 + sentence.logProbability(at: $1) }
                    return Edit(range: index ..< end, tokens: Array(tokens.dropLast(count)), score: score - before)
                }
                if next.token == self.model.eos {
                    return nil
                }
                if offset + 1 < input.count, input[offset + 1] != next.token {
                    break
                }
            }
        }
        return nil
    }

    private func mergePoint(of tokens: [Token], from index: Int, in original: [Token]) -> Int? {
        if tokens.last == self.model.eos {
            return original.count - 1
        }
        let length = self.configuration.mergeLength
        guard tokens.count > length else {
            return nil
        }
        let tail = tokens.suffix(length)
        let expected = index + tokens.count - length
        return ((index + 1) ..< max(index + 1, min(original.count - length, expected + 6)))
            .filter { original[$0 ..< $0 + length].elementsEqual(tail) }
            .min { abs($0 - expected) < abs($1 - expected) }
    }

    private func fluencyDifference(of edit: Edit, in tokens: [Token], context: String, shouldStop: () -> Bool) -> Float? {
        let end = tokens.count - 1
        let lookahead = Array(tokens[edit.range.upperBound ..< max(edit.range.upperBound, min(edit.range.upperBound + self.configuration.fluencyLookahead, end))])
        let key = FluencyKey(prefix: Array(tokens[..<edit.range.lowerBound]), tokens: edit.tokens, original: Array(tokens[edit.range]))
        if let cached = self.fluencies[key], lookahead.starts(with: cached.lookahead) {
            let isClear = abs(edit.score + self.configuration.fluencyWeight * cached.difference) > self.configuration.clearDifference
            if lookahead.count == cached.lookahead.count || (isClear && cached.lookahead.count >= 2 && lookahead.count < cached.lookahead.count + 4) {
                return cached.difference
            }
        }
        let prefix = [self.model.bos] + self.model.tokenize(Tag.context + context)
        let start = prefix.count + edit.range.lowerBound
        let replaced = edit.tokens + lookahead
        guard !shouldStop() else {
            self.hasSkippedEdits = true
            return nil
        }
        guard self.loadFluency(prefix + tokens.dropLast()), start > 0 else {
            return nil
        }
        var after: Float = 0
        if !replaced.isEmpty {
            self.model.remove(sequence: Self.editSequence)
            self.model.copy(sequence: Self.fluencySequence, to: Self.editSequence, length: start - 1)
            guard let scores = self.model.logProbabilities(of: replaced, after: [self.scoredSentence[start - 1]], position: start - 1, sequence: Self.editSequence) else {
                return nil
            }
            after = scores.reduce(0, +)
        }
        let before = self.sentenceScores[(start - 1) ..< (start - 1 + edit.range.count + lookahead.count)].reduce(0, +)
        self.fluencies[key] = CachedFluency(difference: after - before, lookahead: lookahead)
        return after - before
    }

    private func loadFluency(_ sentence: [Token]) -> Bool {
        let common = zip(self.scoredSentence, sentence).prefix { $0 == $1 }.count
        guard common < sentence.count else {
            return true
        }
        let start = max(common - 1, 0)
        self.model.remove(sequence: Self.fluencySequence, from: start)
        guard let scores = self.model.logProbabilities(of: Array(sentence[(start + 1)...]), after: [sentence[start]], position: start, sequence: Self.fluencySequence) else {
            self.resetFluency()
            return false
        }
        self.sentenceScores = Array(self.sentenceScores.prefix(start)) + scores
        self.scoredSentence = sentence
        return true
    }

    private func resetFluency() {
        self.model.remove(sequence: Self.fluencySequence)
        self.scoredSentence = []
        self.sentenceScores = []
    }
}
