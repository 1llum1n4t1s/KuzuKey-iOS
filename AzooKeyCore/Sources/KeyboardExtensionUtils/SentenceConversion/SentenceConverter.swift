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

    private struct Candidate {
        var index: Int
        var token: Token
        var gap: Float
    }

    private struct EditSearch {
        var candidate: Candidate
        var sequence: Int32
        var tokens: [Token]
        var score: Float
        var edit: Edit?
        var isFinished = false
    }

    private struct FluencyRequest {
        var key: FluencyKey
        var lookahead: [Token]
        var start: Int
        var originalCount: Int

        var replaced: [Token] {
            self.key.tokens + self.lookahead
        }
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

    private static let predictionCount = 4
    private static let maxEditLength = 16
    private static let promptSequence: Int32 = 0
    private static let sentenceSequence: Int32 = 1
    private static let fluencySequence: Int32 = 2
    private static let editSequences: Range<Int32> = 3 ..< 19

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
        guard let model = SentenceModel(path: modelURL.path(percentEncoded: false), threads: threads ?? SentenceModel.recommendedThreadCount, sequences: Int(Self.editSequences.upperBound)) else {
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
            self.removeEditSequences()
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
        self.model.predictions(for: [.init(tokens: tokens, position: position, sequence: sequence, outputs: outputs)], count: Self.predictionCount)?[0]
    }

    private func removeEditSequences() {
        for sequence in Self.editSequences {
            self.model.remove(sequence: sequence)
        }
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
        var candidates: [Candidate] = []
        for (index, prediction) in sentence.predictions.enumerated() {
            for item in prediction.tokens.dropFirst() where item.token != self.model.eos {
                let gap = prediction.tokens[0].logProbability - item.logProbability
                if gap < self.configuration.margin {
                    candidates.append(Candidate(index: index, token: item.token, gap: gap))
                }
            }
        }
        candidates.sort { $0.gap < $1.gap }
        var results: [Edit] = []
        while !candidates.isEmpty {
            let group = self.nextGroup(of: &candidates, in: sentence.tokens)
            var edits: [Edit] = []
            for edit in self.edits(for: group, in: sentence, promptLength: promptLength, shouldStop: shouldStop)
            where edit.score > -self.configuration.margin && !(results + edits).contains(where: { $0.range == edit.range && $0.tokens == edit.tokens }) {
                edits.append(edit)
            }
            let differences = self.fluencyDifferences(of: edits, in: sentence.tokens, context: context, shouldStop: shouldStop)
            for (edit, difference) in zip(edits, differences) {
                if let difference {
                    var edit = edit
                    edit.total = edit.score + self.configuration.fluencyWeight * difference
                    results.append(edit)
                }
            }
        }
        return results.sorted { $0.total > $1.total }
    }

    private func nextGroup(of candidates: inout [Candidate], in tokens: [Token]) -> [Candidate] {
        var unknown = 0
        let end = candidates.firstIndex { candidate in
            if self.cachedEdit(for: candidate, in: tokens) == nil {
                unknown += 1
            }
            return unknown > Self.editSequences.count
        } ?? candidates.count
        defer {
            candidates.removeFirst(end)
        }
        return Array(candidates[..<end])
    }

    private func cachedEdit(for candidate: Candidate, in tokens: [Token]) -> CachedEdit? {
        guard let cached = self.edits[EditKey(prefix: Array(tokens[..<candidate.index]), token: candidate.token)],
              tokens[candidate.index...].starts(with: cached.original) else {
            return nil
        }
        return cached
    }

    private func edits(for candidates: [Candidate], in sentence: Sentence, promptLength: Int, shouldStop: () -> Bool) -> [Edit] {
        let cached = candidates.map { self.cachedEdit(for: $0, in: sentence.tokens) }
        let unknown = zip(candidates, cached).filter { $0.1 == nil }.map(\.0)
        var found = self.search(unknown, in: sentence, promptLength: promptLength, shouldStop: shouldStop)[...]
        return cached.compactMap { cached in
            if let cached {
                return cached.edit
            }
            return found.removeFirst()
        }
    }

    private func search(_ candidates: [Candidate], in sentence: Sentence, promptLength: Int, shouldStop: () -> Bool) -> [Edit?] {
        var searches = zip(candidates, Self.editSequences).map { candidate, sequence in
            self.model.copy(sequence: Self.sentenceSequence, to: sequence, length: promptLength + candidate.index)
            return EditSearch(
                candidate: candidate,
                sequence: sequence,
                tokens: [candidate.token],
                score: -candidate.gap + sentence.logProbability(at: candidate.index)
            )
        }
        while searches.contains(where: { !$0.isFinished }) {
            guard !shouldStop() else {
                self.hasSkippedEdits = true
                break
            }
            let active = searches.indices.filter { !searches[$0].isFinished }
            let runs = active.map { self.nextRun(of: searches[$0], in: sentence.tokens, promptLength: promptLength) }
            guard let predictions = self.model.predictions(for: runs, count: Self.predictionCount) else {
                self.hasSkippedEdits = true
                break
            }
            for (offset, index) in active.enumerated() {
                self.advance(&searches[index], with: predictions[offset], input: runs[offset].tokens, in: sentence)
                if searches[index].isFinished {
                    self.remember(searches[index], in: sentence.tokens)
                }
            }
        }
        self.removeEditSequences()
        return searches.map(\.edit)
    }

    private func nextRun(of search: EditSearch, in original: [Token], promptLength: Int) -> SentenceModel.Run {
        let start = search.tokens.count - 1
        let near = search.candidate.index + start
        let position = promptLength + near
        let limit = self.configuration.mergeLength - 1
        let guess = start == 0
            ? Array(original[(near + 1)...].prefix(limit))
            : self.continuation(after: search.tokens[start], near: near, in: original, limit: limit)
        let input = [search.tokens[start]] + guess.filter { $0 != self.model.eos }
        self.model.remove(sequence: search.sequence, from: position)
        return .init(tokens: input, position: position, sequence: search.sequence, outputs: input.count)
    }

    private func advance(_ search: inout EditSearch, with predictions: [SentenceModel.Prediction], input: [Token], in sentence: Sentence) {
        let index = search.candidate.index
        for (offset, prediction) in predictions.enumerated() {
            let next = prediction.tokens[0]
            search.tokens.append(next.token)
            search.score += next.logProbability
            if let end = self.mergePoint(of: search.tokens, from: index, in: sentence.tokens) {
                let count = next.token == self.model.eos ? 1 : self.configuration.mergeLength
                let before = (index ..< end + count).reduce(0) { $0 + sentence.logProbability(at: $1) }
                search.edit = Edit(range: index ..< end, tokens: Array(search.tokens.dropLast(count)), score: search.score - before)
                search.isFinished = true
                return
            }
            if next.token == self.model.eos {
                search.isFinished = true
                return
            }
            if offset + 1 < input.count, input[offset + 1] != next.token {
                break
            }
        }
        search.isFinished = search.tokens.count >= Self.maxEditLength
    }

    private func remember(_ search: EditSearch, in original: [Token]) {
        let index = search.candidate.index
        let end = min((search.edit?.range.upperBound ?? index) + self.configuration.mergeLength, original.count)
        if end + 3 < original.count {
            self.edits[EditKey(prefix: Array(original[..<index]), token: search.candidate.token)] = CachedEdit(edit: search.edit, original: Array(original[index ..< end]))
        }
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

    private func fluencyDifferences(of edits: [Edit], in tokens: [Token], context: String, shouldStop: () -> Bool) -> [Float?] {
        guard !edits.isEmpty else {
            return []
        }
        let prefix = [self.model.bos] + self.model.tokenize(Tag.context + context)
        let requests = edits.map { self.fluencyRequest(for: $0, in: tokens, prefixLength: prefix.count) }
        var differences = zip(edits, requests).map { self.cachedDifference(for: $0, request: $1) }
        var missing = requests.indices.filter { differences[$0] == nil }[...]
        while !missing.isEmpty {
            guard !shouldStop(), self.loadFluency(prefix + tokens.dropLast()) else {
                self.hasSkippedEdits = true
                break
            }
            var size = 0
            let group = missing.prefix(Self.editSequences.count).prefix { index in
                size += requests[index].replaced.count
                return size <= SentenceModel.batchSize || index == missing.first
            }
            missing = missing.dropFirst(group.count)
            guard let scores = self.fluencyScores(of: group.map { requests[$0] }) else {
                self.hasSkippedEdits = true
                break
            }
            for (index, after) in zip(group, scores) {
                let request = requests[index]
                let before = self.sentenceScores[(request.start - 1)...].prefix(request.originalCount + request.lookahead.count).reduce(0, +)
                self.fluencies[request.key] = CachedFluency(difference: after - before, lookahead: request.lookahead)
                differences[index] = after - before
            }
        }
        return differences
    }

    private func fluencyRequest(for edit: Edit, in tokens: [Token], prefixLength: Int) -> FluencyRequest {
        let lookahead = Array(tokens.dropLast().dropFirst(edit.range.upperBound).prefix(self.configuration.fluencyLookahead))
        let key = FluencyKey(prefix: Array(tokens[..<edit.range.lowerBound]), tokens: edit.tokens, original: Array(tokens[edit.range]))
        return FluencyRequest(key: key, lookahead: lookahead, start: prefixLength + edit.range.lowerBound, originalCount: edit.range.count)
    }

    private func cachedDifference(for edit: Edit, request: FluencyRequest) -> Float? {
        guard let cached = self.fluencies[request.key], request.lookahead.starts(with: cached.lookahead) else {
            return nil
        }
        let isClear = abs(edit.score + self.configuration.fluencyWeight * cached.difference) > self.configuration.clearDifference
        let isReusable = request.lookahead.count == cached.lookahead.count
            || (isClear && cached.lookahead.count >= 2 && request.lookahead.count < cached.lookahead.count + 4)
        return isReusable ? cached.difference : nil
    }

    private func fluencyScores(of requests: [FluencyRequest]) -> [Float]? {
        let scored = requests.indices.filter { !requests[$0].replaced.isEmpty }
        var scores = [Float](repeating: 0, count: requests.count)
        guard !scored.isEmpty else {
            return scores
        }
        let runs = zip(scored, Self.editSequences).map { index, sequence in
            let request = requests[index]
            let input = [self.scoredSentence[request.start - 1]] + request.replaced.dropLast()
            self.model.copy(sequence: Self.fluencySequence, to: sequence, length: request.start - 1)
            return SentenceModel.Run(tokens: input, position: request.start - 1, sequence: sequence, outputs: input.count)
        }
        defer {
            self.removeEditSequences()
        }
        guard let probabilities = self.model.logProbabilities(of: runs, next: scored.map { requests[$0].replaced }) else {
            return nil
        }
        for (index, values) in zip(scored, probabilities) {
            scores[index] = values.reduce(0, +)
        }
        return scores
    }

    private func loadFluency(_ sentence: [Token]) -> Bool {
        let common = zip(self.scoredSentence, sentence).prefix { $0 == $1 }.count
        guard common < sentence.count else {
            return true
        }
        let start = max(common - 1, 0)
        self.model.remove(sequence: Self.fluencySequence, from: start)
        guard let scores = self.model.logProbabilities(
            of: [.init(tokens: Array(sentence[start...].dropLast()), position: start, sequence: Self.fluencySequence, outputs: sentence.count - start - 1)],
            next: [Array(sentence[(start + 1)...])]
        )?[0] else {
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
