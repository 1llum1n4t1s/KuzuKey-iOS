import Foundation
import Testing
import ZenzBackendBridge

private struct TinyModel {
    static let width = 64
    static let vocabulary = 70
    static let positions = 128
    static let layers = 2

    private var random = UInt64(7)
    private var tensors: [(name: String, dimensions: [Int], type: UInt32, data: Data)] = []

    private mutating func nextValue() -> Float {
        self.random = self.random &* 6364136223846793005 &+ 1442695040888963407
        return Float(self.random >> 40) / Float(1 << 24) * 2 - 1
    }

    private mutating func addMatrix(_ name: String, columns: Int, rows: Int) {
        var data = Data()
        for _ in 0 ..< rows * columns / 32 {
            data.append(littleEndian: UInt16(0x1400))
            for _ in 0 ..< 32 {
                data.append(littleEndian: Int8(self.nextValue() * 127))
            }
        }
        self.tensors.append((name, [columns, rows], 8, data))
    }

    private mutating func addFloats(_ name: String, dimensions: [Int], center: Float = 0) {
        var data = Data()
        for _ in 0 ..< dimensions.reduce(1, *) {
            data.append(littleEndian: (center + self.nextValue() * 0.1).bitPattern)
        }
        self.tensors.append((name, dimensions, 0, data))
    }

    private mutating func addTensors() {
        let width = Self.width
        self.addMatrix("token_embd.weight", columns: width, rows: Self.vocabulary)
        self.addMatrix("output.weight", columns: width, rows: Self.vocabulary)
        self.addFloats("position_embd.weight", dimensions: [width, Self.positions])
        self.addFloats("output_norm.weight", dimensions: [width], center: 1)
        self.addFloats("output_norm.bias", dimensions: [width])
        for layer in 0 ..< Self.layers {
            for norm in ["attn_norm", "ffn_norm"] {
                self.addFloats("blk.\(layer).\(norm).weight", dimensions: [width], center: 1)
                self.addFloats("blk.\(layer).\(norm).bias", dimensions: [width])
            }
            for (name, columns, rows) in [("attn_qkv", width, width * 3), ("attn_output", width, width), ("ffn_up", width, width * 4), ("ffn_down", width * 4, width)] {
                self.addMatrix("blk.\(layer).\(name).weight", columns: columns, rows: rows)
                self.addFloats("blk.\(layer).\(name).bias", dimensions: [rows])
            }
        }
    }

    static func file() -> Data {
        var model = TinyModel()
        model.addTensors()
        let values = [
            ("gpt2.embedding_length", Self.width),
            ("gpt2.attention.head_count", 4),
            ("gpt2.block_count", Self.layers),
            ("gpt2.context_length", Self.positions)
        ]
        var file = Data("GGUF".utf8)
        file.append(littleEndian: UInt32(3))
        file.append(littleEndian: UInt64(model.tensors.count))
        file.append(littleEndian: UInt64(values.count))
        for (key, value) in values {
            file.append(text: key)
            file.append(littleEndian: UInt32(4))
            file.append(littleEndian: UInt32(value))
        }
        var body = Data()
        for tensor in model.tensors {
            file.append(text: tensor.name)
            file.append(littleEndian: UInt32(tensor.dimensions.count))
            for dimension in tensor.dimensions {
                file.append(littleEndian: UInt64(dimension))
            }
            file.append(littleEndian: tensor.type)
            file.append(littleEndian: UInt64(body.count))
            body += tensor.data
            body.pad()
        }
        file.pad()
        return file + body
    }
}

private extension Data {
    mutating func append<T: FixedWidthInteger>(littleEndian value: T) {
        Swift.withUnsafeBytes(of: value.littleEndian) { self.append(contentsOf: $0) }
    }

    mutating func append(text: String) {
        self.append(littleEndian: UInt64(text.utf8.count))
        self.append(contentsOf: text.utf8)
    }

    mutating func pad() {
        self.append(contentsOf: [UInt8](repeating: 0, count: (32 - self.count % 32) % 32))
    }
}

private final class Engine {
    private let engine: OpaquePointer

    init?(file: Data, threads: Int32 = 2, cells: Int32 = 256) throws {
        let url = FileManager.default.temporaryDirectory.appending(path: "\(UUID().uuidString).gguf")
        try file.write(to: url)
        defer {
            try? FileManager.default.removeItem(at: url)
        }
        guard let engine = kz_engine_create(url.path(percentEncoded: false), threads, 4, 128, cells) else {
            return nil
        }
        self.engine = engine
    }

    deinit {
        kz_engine_free(self.engine)
    }

    func decode(_ runs: [(tokens: [Int32], position: Int, sequence: Int32)]) -> [[Float]]? {
        let inputs = runs.flatMap { run in
            run.tokens.enumerated().map { kz_input(token: $0.element, position: Int32(run.position + $0.offset), sequence: run.sequence, is_output: true) }
        }
        guard let logits = kz_engine_decode(self.engine, inputs, Int32(inputs.count)) else {
            return nil
        }
        return inputs.indices.map { Array(UnsafeBufferPointer(start: logits + $0 * TinyModel.vocabulary, count: TinyModel.vocabulary)) }
    }

    func copy(from source: Int32, to target: Int32, length: Int32) {
        kz_engine_copy(self.engine, source, target, length)
    }

    func remove(_ sequence: Int32, from start: Int32) {
        kz_engine_remove(self.engine, sequence, start)
    }
}

private func difference(_ first: [[Float]], _ second: [[Float]]) -> Float {
    guard first.count == second.count else {
        return .infinity
    }
    return zip(first, second).flatMap { zip($0, $1).map { abs($0 - $1) } }.max() ?? .infinity
}

@Suite struct ZenzEngineTests {
    private let tokens = (0 ..< 45).map { Int32($0 * 11 % TinyModel.vocabulary) }

    private func oneByOne(_ tokens: [Int32]) throws -> [[Float]] {
        let engine = try #require(try Engine(file: TinyModel.file(), threads: 1))
        return try tokens.enumerated().map { item in
            try #require(engine.decode([([item.element], item.offset, 0)]))[0]
        }
    }

    @Test(arguments: [2, 3, 4, 5, 8, 31, 33, 45]) func matchesOneByOneWhenTokensAreDecodedTogether(count: Int) throws {
        let tokens = Array(self.tokens.prefix(count))
        let engine = try #require(try Engine(file: TinyModel.file()))
        let together = try #require(engine.decode([(tokens, 0, 0)]))
        #expect(difference(together, try self.oneByOne(tokens)) < 0.01)
    }

    @Test func continuesSeveralCopiedSequencesTogether() throws {
        let engine = try #require(try Engine(file: TinyModel.file()))
        let shared = Array(self.tokens.prefix(10))
        _ = engine.decode([(shared, 0, 0)])
        engine.copy(from: 0, to: 1, length: 10)
        engine.copy(from: 0, to: 2, length: 6)
        let logits = try #require(engine.decode([([5, 6], 10, 1), ([7, 8, 9], 6, 2)]))
        #expect(difference(Array(logits[..<2]), Array(try self.oneByOne(shared + [5, 6]).suffix(2))) < 0.01)
        #expect(difference(Array(logits[2...]), Array(try self.oneByOne(shared.prefix(6) + [7, 8, 9]).suffix(3))) < 0.01)
    }

    @Test func keepsCopiedSequenceAfterOriginalIsRewritten() throws {
        let engine = try #require(try Engine(file: TinyModel.file()))
        let shared = Array(self.tokens.prefix(10))
        _ = engine.decode([(shared, 0, 0)])
        engine.copy(from: 0, to: 1, length: 10)
        engine.remove(0, from: 4)
        _ = engine.decode([([1, 2, 3, 4, 5, 6], 4, 0)])
        let logits = try #require(engine.decode([([9], 10, 1)]))
        #expect(difference(logits, [try self.oneByOne(shared + [9])[10]]) < 0.01)
    }

    @Test func refusesInputsThatDoNotContinueTheSequence() throws {
        let engine = try #require(try Engine(file: TinyModel.file()))
        #expect(engine.decode([([1], 3, 0)]) == nil)
        #expect(engine.decode([([Int32(TinyModel.vocabulary)], 0, 0)]) == nil)
        #expect(engine.decode([([1], 0, 4)]) == nil)
    }

    @Test func reusesCellsAfterRunningOut() throws {
        let engine = try #require(try Engine(file: TinyModel.file(), cells: 12))
        #expect(engine.decode([(Array(self.tokens.prefix(13)), 0, 0)]) == nil)
        engine.remove(0, from: 0)
        #expect(engine.decode([(Array(self.tokens.prefix(12)), 0, 0)]) != nil)
    }

    @Test(arguments: [0, 3, 40, 2000, 20000]) func refusesTruncatedFile(length: Int) throws {
        #expect(try Engine(file: TinyModel.file().prefix(length)) == nil)
    }
}
