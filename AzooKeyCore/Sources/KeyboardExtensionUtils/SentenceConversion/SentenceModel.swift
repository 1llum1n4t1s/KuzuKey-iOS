import Accelerate
import Foundation
import ZenzBackendBridge

final class SentenceModel {
    typealias Token = Int32

    struct Run {
        var tokens: [Token]
        var position: Int
        var sequence: Int32
        var outputs: Int
    }

    struct Prediction {
        var tokens: [(token: Token, logProbability: Float)]
    }

    private let api: kz_backend_api_v1
    private let model: OpaquePointer
    private let engine: OpaquePointer
    private let vocabularySize: Int
    let bos: Token
    let eos: Token
    static let capacity = 512
    static let batchSize = 32
    private static let cellCapacity = capacity * 5 / 2

    init?(path: String, threads: Int, sequences: Int) {
        guard let api = kz_backend_api()?.pointee, let model = api.load_model(path, true) else {
            return nil
        }
        guard let engine = kz_engine_create(path, Int32(threads), Int32(sequences), Int32(Self.capacity), Int32(Self.cellCapacity)) else {
            api.free_model(model)
            return nil
        }
        guard kz_engine_vocabulary_size(engine) == api.vocab_size(model) else {
            kz_engine_free(engine)
            api.free_model(model)
            return nil
        }
        self.api = api
        self.model = model
        self.engine = engine
        self.vocabularySize = Int(kz_engine_vocabulary_size(engine))
        self.bos = api.bos(model)
        self.eos = api.eos(model)
    }

    deinit {
        kz_engine_free(self.engine)
        self.api.free_model(self.model)
    }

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
        return Array(tokens[..<count].drop { $0 == self.bos })
    }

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

    private func decode(_ runs: [Run]) -> UnsafePointer<Float>? {
        var inputs: [kz_input] = []
        for run in runs {
            let firstOutput = run.tokens.count - run.outputs
            for (offset, token) in run.tokens.enumerated() {
                inputs.append(kz_input(token: token, position: Int32(run.position + offset), sequence: run.sequence, is_output: offset >= firstOutput))
            }
        }
        return kz_engine_decode(self.engine, inputs, Int32(inputs.count))
    }

    func predictions(for runs: [Run], count: Int) -> [[Prediction]]? {
        guard var row = self.decode(runs) else {
            return nil
        }
        return runs.map { run in
            (0 ..< run.outputs).map { _ in
                defer {
                    row += self.vocabularySize
                }
                return self.prediction(from: row, count: count)
            }
        }
    }

    func logProbabilities(of runs: [Run], next: [[Token]]) -> [[Float]]? {
        guard var row = self.decode(runs) else {
            return nil
        }
        return next.map { tokens in
            tokens.map { token in
                defer {
                    row += self.vocabularySize
                }
                return row[Int(token)] - self.logSumExp(row)
            }
        }
    }

    func remove(sequence: Int32, from position: Int = 0) {
        kz_engine_remove(self.engine, sequence, Int32(position))
    }

    func copy(sequence source: Int32, to target: Int32, length: Int) {
        kz_engine_copy(self.engine, source, target, Int32(length))
    }

    private func logSumExp(_ row: UnsafePointer<Float>) -> Float {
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

    private func prediction(from row: UnsafePointer<Float>, count: Int) -> Prediction {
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
