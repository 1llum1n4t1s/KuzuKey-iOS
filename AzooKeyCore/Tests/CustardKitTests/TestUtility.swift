import Foundation
import Testing
extension Encodable where Self: Decodable {
    public func quickEncode() -> Data? {
        let encoder = JSONEncoder()
        let encoded = try? encoder.encode(self)
        return encoded
    }

    public static func quickDecode(target: Data?) -> Self? {
        let decoder = JSONDecoder()
        let decoded = try? decoder.decode(Self.self, from: target ?? Data())
        return decoded
    }

    public static func quickDecode(target: String) -> Self? {
        let decoder = JSONDecoder()
        let decoded = try? decoder.decode(Self.self, from: target.data(using: .utf8) ?? Data())
        return decoded
    }

    public func quickEncodeDecode() -> Self? {
        Self.quickDecode(target: self.quickEncode())
    }

    @_disfavoredOverload
    public static func quickDecode(target: Data?) throws -> Self {
        let decoder = JSONDecoder()
        let decoded = try decoder.decode(Self.self, from: target ?? Data())
        return decoded
    }

    @_disfavoredOverload
    public static func quickDecode(target: String) throws -> Self {
        let decoder = JSONDecoder()
        let decoded = try decoder.decode(Self.self, from: target.data(using: .utf8) ?? Data())
        return decoded
    }

    @_disfavoredOverload
    public func quickEncodeDecode() throws -> Self {
        try Self.quickDecode(target: self.quickEncode())
    }
}

func expectQuickEncodeDecode(_ value: some Encodable & Decodable & Equatable, sourceLocation: SourceLocation = #_sourceLocation) {
    #expect(value.quickEncodeDecode() == value, sourceLocation: sourceLocation)
}
