import Foundation

/// 読みの全体を、モデルだけで文に変換する。
///
/// 1. いちばん確率の高い文字を順に選んで、文を1つ作る。
/// 2. 迷った文字ごとに、別の文字を選んだときの続きを、元の文に合流するところまで作る。
/// 3. 差し替えたほうが、読みに合い、日本語の文章としても自然なら差し替える。自然さは、同じモデルに読みを見せずに測る。
///
/// 差し替えは前後の数文字だけで比べるので、文が長くても、打つたびに計算するのは打った所の近くだけで済む。
/// 辞書を使わないので、辞書の語の組み合わせでは作れない文も出せる。
public final class SentenceConverter {
    public struct Configuration: Sendable {
        /// 返す文の数の上限
        public var count = 5
        /// 確率の対数が元の文よりこれだけ低くなる差し替えは、試さない
        public var margin: Float = 4
        /// 文章としての自然さの重み
        public var fluencyWeight: Float = 0.8
        /// 差し替えた後、これだけ同じ文字が続いたら、元の文に合流したとみなす
        public var mergeLength = 2
        /// 自然さを比べるときに含める、差し替えた部分の後の文字の数
        public var fluencyLookahead = 10
        /// 点の差がこれより大きければ、差がはっきりしているとみなす
        public var clearDifference: Float = 2
        /// 変換する読みの長さの上限
        public var maxReadingLength = 90
        /// 使う左側の文章の長さの上限
        public var maxContextLength = 20

        public init() {}
    }

    public struct Conversion: Sendable {
        /// 良い順に並べた文。変換できないときは空
        public var sentences: [String]
        /// 差し替えを全部調べたかどうか
        public var isComplete: Bool
    }

    private typealias Token = SentenceModel.Token

    /// 1つの文と、文字ごとの予測。`tokens` の最後は文の終わりの記号
    private struct Sentence {
        var tokens: [Token] = []
        var predictions: [SentenceModel.Prediction] = []

        func logProbability(at index: Int) -> Float {
            self.predictions[index].tokens[0].logProbability
        }
    }

    /// 文の `range` を `tokens` に差し替える
    private struct Edit {
        var range: Range<Int>
        var tokens: [Token]
        /// 読みから作る確率の対数の差
        var score: Float
        var total: Float = 0
    }

    private struct EditKey: Hashable {
        var prefix: [Token]
        var token: Token
    }

    /// 差し替えを試した結果。打つたびに同じ計算をしないように残す
    private struct CachedEdit {
        /// 合流しなかったときは nil
        var edit: Edit?
        /// 差し替えられる側の、合流した所までの文字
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
    /// モデルに読み込み済みの、変換の指示
    private var loadedPrompt: [SentenceModel.Token] = []
    /// 前の変換の結果。1字増えたときの下書きに使う
    private var draft: [SentenceModel.Token] = []
    /// 自然さを測るために読み込み済みの文（左側の文章を含む）と、2つ目からの1字ごとの点
    private var scoredSentence: [SentenceModel.Token] = []
    private var sentenceScores: [Float] = []
    /// 残した計算が使える、読みと左側の文章
    private var cachedReading = ""
    private var cachedContext = ""
    private var edits: [EditKey: CachedEdit] = [:]
    private var fluencies: [FluencyKey: CachedFluency] = [:]
    /// 調べ残した差し替えがあるかどうか
    private var hasSkippedEdits = false

    public init?(modelURL: URL, threads: Int? = nil, configuration: Configuration = .init()) {
        guard let model = SentenceModel(path: modelURL.path(percentEncoded: false), threads: threads ?? SentenceModel.recommendedThreadCount) else {
            return nil
        }
        self.model = model
        self.configuration = configuration
    }

    /// - Parameters:
    ///   - reading: カタカナの読み
    ///   - budget: これより長くかかったら、残りの差し替えは試さない
    ///   - isCancelled: 途中で true になったら、残りの差し替えは試さない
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
        // 良くなる差し替えを、重ならないように全部使う
        var applied: [Edit] = []
        for edit in edits where edit.total > 0 && !applied.contains(where: { $0.range.overlaps(edit.range) }) {
            applied.append(edit)
        }
        let best = Self.apply(applied, to: sentence.tokens)
        self.draft = Array(sentence.tokens.dropLast())
        // 2つ目からは、差し替えを1つだけ変えた文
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

    /// 空白と改行は、モデルが覚えている形に直す
    private static func normalize(_ text: String) -> String {
        text.replacingOccurrences(of: " ", with: "\u{3000}").replacingOccurrences(of: "\n", with: "")
    }

    /// 読みの続きを打ったか、後ろを消したときだけ、残した計算を使う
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

    /// 指示と、その続きの下書きをまとめて読み込み、指示の後と、下書きの1字ごとの後の予測を返す。
    /// 指示は次の変換でも使うので、下書きの分だけ別の場所に移す
    private func load(prompt: [Token], draft: [Token]) -> [SentenceModel.Prediction]? {
        // 最後の1つは、次の文字の予測を得るために必ず読み込む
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

    /// いちばん確率の高い文字を順に選んで、文を作る。前の結果をまとめて読み込み、同じ文字を選ぶ間はその予測を使う
    private func greedySentence(prompt: [Token], limit: Int) -> Sentence? {
        guard prompt.count + limit < SentenceModel.capacity else {
            return nil
        }
        if prompt.count + limit + self.scoredSentence.count > SentenceModel.capacity * 3 / 4 {
            // 全部の計算の途中の状態で、1つの置き場を分け合う
            self.resetFluency()
        }
        // 読み込んだが、まだ使っていない文字と予測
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

    /// `tokens` の `index` の近くにある `token` の、後に続く文字
    private func continuation(after token: Token, near index: Int, in tokens: [Token], limit: Int) -> [Token] {
        for distance in [0, 1, -1, 2, -2, 3, -3] where tokens.indices.contains(index + distance) && tokens[index + distance] == token {
            return Array(tokens[(index + distance + 1)...].prefix(limit))
        }
        return []
    }

    /// 差し替えの候補を、良い順に返す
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
                // 文の終わりの近くは、続きを打つと変わる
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

    /// `index` の文字を `token` に変え、元の文に合流するまで続きを作る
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

    /// `tokens` の最後の数文字が、`original` の `index` より後のどこと同じか
    private func mergePoint(of tokens: [Token], from index: Int, in original: [Token]) -> Int? {
        if tokens.last == self.model.eos {
            return original.count - 1
        }
        let length = self.configuration.mergeLength
        guard tokens.count > length else {
            return nil
        }
        let tail = tokens.suffix(length)
        // 差し替える部分の長さは、元と大きくは変わらない
        let expected = index + tokens.count - length
        return ((index + 1) ..< max(index + 1, min(original.count - length, expected + 6)))
            .filter { original[$0 ..< $0 + length].elementsEqual(tail) }
            .min { abs($0 - expected) < abs($1 - expected) }
    }

    /// 差し替えると、文章としての確率の対数がどれだけ増えるか
    private func fluencyDifference(of edit: Edit, in tokens: [Token], context: String, shouldStop: () -> Bool) -> Float? {
        let end = tokens.count - 1
        let lookahead = Array(tokens[edit.range.upperBound ..< max(edit.range.upperBound, min(edit.range.upperBound + self.configuration.fluencyLookahead, end))])
        let key = FluencyKey(prefix: Array(tokens[..<edit.range.lowerBound]), tokens: edit.tokens, original: Array(tokens[edit.range]))
        if let cached = self.fluencies[key], lookahead.starts(with: cached.lookahead) {
            // 差がはっきりしているときは、続きが少し増えただけでは測り直さない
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

    /// 読みを見せずに文を読み込み、1字ごとの確率を測る。前に測った文と頭が同じ部分は、計算し直さない
    private func loadFluency(_ sentence: [Token]) -> Bool {
        let common = zip(self.scoredSentence, sentence).prefix { $0 == $1 }.count
        guard common < sentence.count else {
            return true
        }
        // 次の文字の予測を得るために、同じ部分の最後の1つから読み込む。文の最後の文字は読み込まなくてよい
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
