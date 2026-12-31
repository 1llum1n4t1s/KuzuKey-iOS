import Accelerate
import Foundation
import ZenzBackendBridge

/// かな漢字変換のモデル1つと、その計算の途中の状態。同時に使えるのは1つのスレッドだけ。
final class SentenceModel {
    typealias Token = Int32

    /// 次に来る文字の候補を、確率の高い順に並べたもの
    struct Prediction {
        var tokens: [(token: Token, logProbability: Float)]
    }

    private let api: kz_backend_api_v1
    private let model: OpaquePointer
    private let context: OpaquePointer
    private let vocabularySize: Int
    let bos: Token
    let eos: Token
    /// 1つの計算で扱える長さの上限（ZenzBackend の n_ctx と n_batch）
    static let capacity = 512

    init?(path: String, threads: Int) {
        guard let api = kz_backend_api()?.pointee, let model = api.load_model(path, true) else {
            return nil
        }
        guard let context = api.create_context(model, Int32(threads), false, true) else {
            api.free_model(model)
            return nil
        }
        self.api = api
        self.model = model
        self.context = context
        self.vocabularySize = Int(api.vocab_size(model))
        self.bos = api.bos(model)
        self.eos = api.eos(model)
    }

    deinit {
        self.api.free_context(self.context)
        self.api.free_model(self.model)
    }

    /// 端末の高性能コアの数。性能の違うコアをまたぐと、待ち合わせで遅くなる
    static var recommendedThreadCount: Int {
        var count: Int32 = 0
        var size = MemoryLayout<Int32>.size
        guard sysctlbyname("hw.perflevel0.physicalcpu", &count, &size, nil, 0) == 0, count > 0 else {
            return max(1, ProcessInfo.processInfo.activeProcessorCount / 2)
        }
        return Int(count)
    }

    func tokenize(_ text: String) -> [Token] {
        let length = text.utf8.count
        guard length > 0 else {
            return []
        }
        var tokens = [Token](repeating: 0, count: length + 1)
        let count = Int(self.api.tokenize(self.model, text, Int32(length), &tokens, Int32(tokens.count), false))
        guard count > 0 else {
            return []
        }
        // モデルの設定によっては、頼まなくても文頭の記号が付く
        return Array(tokens[..<count].drop { $0 == self.bos })
    }

    /// 文字の途中で終わっているときは nil
    func text(of tokens: [Token]) -> String? {
        var bytes: [UInt8] = []
        var buffer = [CChar](repeating: 0, count: 64)
        for token in tokens {
            let count = Int(self.api.token_piece(self.model, token, &buffer, Int32(buffer.count)))
            guard count >= 0 else {
                return nil
            }
            bytes += buffer[..<count].map(UInt8.init(bitPattern:))
        }
        return String(bytes: bytes, encoding: .utf8)
    }

    /// `tokens` を読み込み、`firstOutput` 番目から後ろの、それぞれの次の文字の点数を返す
    private func decode(_ tokens: [Token], position: Int, sequence: Int32, firstOutput: Int) -> UnsafeMutablePointer<Float>? {
        guard !tokens.isEmpty, position + tokens.count <= Self.capacity,
              self.api.decode(self.context, tokens, Int32(tokens.count), Int32(position), sequence, Int32(firstOutput)) == 0 else {
            return nil
        }
        return self.api.logits(self.context)
    }

    /// 後ろから数えて `outputs` 個の位置の予測を返す
    func predictions(for tokens: [Token], position: Int, sequence: Int32, outputs: Int, count: Int) -> [Prediction]? {
        let first = tokens.count - outputs
        guard let logits = self.decode(tokens, position: position, sequence: sequence, firstOutput: first) else {
            return nil
        }
        return (0 ..< outputs).map { self.prediction(from: logits + $0 * self.vocabularySize, count: count) }
    }

    /// `prefix` の後に `tokens` が続く確率の対数を、1つずつ返す。`prefix` は1つ以上
    func logProbabilities(of tokens: [Token], after prefix: [Token], position: Int, sequence: Int32) -> [Float]? {
        let input = prefix + tokens.dropLast()
        guard !tokens.isEmpty,
              let logits = self.decode(input, position: position, sequence: sequence, firstOutput: prefix.count - 1) else {
            return nil
        }
        return tokens.enumerated().map { item in
            let row = logits + item.offset * self.vocabularySize
            return row[Int(item.element)] - self.logSumExp(row)
        }
    }

    func remove(sequence: Int32, from position: Int = 0) {
        _ = self.api.remove_sequence(self.context, sequence, Int32(position), -1)
    }

    func copy(sequence source: Int32, to target: Int32, length: Int) {
        self.api.copy_sequence(self.context, source, target, 0, Int32(length))
    }

    private func logSumExp(_ row: UnsafeMutablePointer<Float>) -> Float {
        let count = vDSP_Length(self.vocabularySize)
        var maximum: Float = 0
        vDSP_maxv(row, 1, &maximum, count)
        return withUnsafeTemporaryAllocation(of: Float.self, capacity: self.vocabularySize) { buffer in
            let work = buffer.baseAddress!
            var offset = -maximum
            var length = Int32(self.vocabularySize)
            var sum: Float = 0
            vDSP_vsadd(row, 1, &offset, work, 1, count)
            vvexpf(work, work, &length)
            vDSP_sve(work, 1, &sum, count)
            return maximum + logf(sum)
        }
    }

    private func prediction(from row: UnsafeMutablePointer<Float>, count: Int) -> Prediction {
        let normalizer = self.logSumExp(row)
        var best: [(token: Token, logProbability: Float)] = []
        best.reserveCapacity(count + 1)
        for index in 0 ..< self.vocabularySize where best.count < count || row[index] - normalizer > best[best.count - 1].logProbability {
            let value = row[index] - normalizer
            let position = best.firstIndex { $0.logProbability < value } ?? best.count
            best.insert((Token(index), value), at: position)
            if best.count > count {
                best.removeLast()
            }
        }
        return Prediction(tokens: best)
    }
}
