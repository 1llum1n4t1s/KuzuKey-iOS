import CryptoKit
import Foundation

/// 同期フォルダーに置くファイルの形式。Windows 版（KuzuKey の `user-dictionary-sync`）と同じ版1。
///
/// ほかの端末のファイルは信頼せず、大きさ・件数・文字数の上限を付けて読み、使えない行だけを捨てる。
enum DictionarySyncFormat {
    static let deviceFormat = "kuzukey-user-dictionary-sync"
    static let recordFormat = "kuzukey-user-dictionary-sync-state"
    static let version: UInt64 = 1
    static let maxFileBytes = 64 * 1024 * 1024

    private static let maxRecords = 400_000
    static let maxStampAt: UInt64 = 1 << 53
    static let partsOfSpeech: Set<String> = ["noun", "proper-noun", "person", "surname", "given-name", "place", "organization", "short-reading"]

    enum ParseError: Error {
        case unusable, newerVersion
    }

    struct Line: Codable {
        var reading: String
        var word: String
        var pos: String
        var comment: String?
        var deleted: Bool?
        var at: UInt64
        var seq: UInt32?
        var by: String
    }

    /// 1行が読めなくても、ほかの行を使えるようにする
    struct MaybeLine: Decodable {
        var line: Line?

        init(from decoder: any Decoder) throws {
            line = try? Line(from: decoder)
        }
    }

    private struct Header: Decodable {
        var format: String
        var version: UInt64
    }

    private struct DeviceFile: Decodable {
        var device: String
        var records: [MaybeLine]?
    }

    private struct DeviceHeader: Encodable {
        var format = deviceFormat
        var version = DictionarySyncFormat.version
        var device: String
        var computer: String
        var app_version: String
        var written_at: UInt64
    }

    static func isDeviceID(_ text: String) -> Bool {
        text.utf8.count == 32 && text.utf8.allSatisfy { (0x30...0x39).contains($0) || (0x61...0x66).contains($0) }
    }

    static func makeDeviceID() -> String {
        (0..<16).map { _ in
            let digits = String(UInt8.random(in: .min ... .max), radix: 16)
            return digits.count == 1 ? "0" + digits : digits
        }.joined()
    }

    static func checkHeader(_ data: Data, format: String) throws(ParseError) {
        guard let header = try? JSONDecoder().decode(Header.self, from: data), header.format == format, header.version >= version else {
            throw .unusable
        }
        guard header.version == version else {
            throw .newerVersion
        }
    }

    static func parseDeviceFile(_ data: Data) throws(ParseError) -> (device: String, state: SyncState) {
        guard data.count <= maxFileBytes else {
            throw .unusable
        }
        let data = data.starts(with: [0xEF, 0xBB, 0xBF]) ? Data(data.dropFirst(3)) : data
        try checkHeader(data, format: deviceFormat)
        guard let file = try? JSONDecoder().decode(DeviceFile.self, from: data), isDeviceID(file.device),
              (file.records?.count ?? 0) <= maxRecords else {
            throw .unusable
        }
        return (file.device, state(from: file.records ?? []))
    }

    static func deviceFile(device: String, computer: String, appVersion: String, now: UInt64, state: SyncState) throws -> Data {
        let header = try encoder.encode(DeviceHeader(device: device, computer: computer, app_version: appVersion, written_at: now))
        var data = Data(header.dropLast())
        data.append(Data(",\"records\":[".utf8))
        for (index, line) in try lines(of: state).enumerated() {
            data.append(Data((index == 0 ? "\n" : ",\n").utf8))
            data.append(line)
        }
        data.append(Data("\n]}\n".utf8))
        return data
    }

    /// 状態の指紋。端末と全部の記録で決まり、書いた時刻などには依らない。
    static func digest(device: String, state: SyncState) throws -> String {
        var hasher = SHA256()
        hasher.update(data: Data((device + "\n").utf8))
        for line in try lines(of: state) {
            hasher.update(data: line)
            hasher.update(data: Data("\n".utf8))
        }
        return hasher.finalize().map { ($0 < 16 ? "0" : "") + String($0, radix: 16) }.joined()
    }

    static func state(from lines: [MaybeLine]) -> SyncState {
        lines.compactMap(\.line).reduce(into: SyncState()) { state, line in
            guard let (key, entry) = accept(line) else {
                return
            }
            state.merge(key, entry)
        }
    }

    static func line(_ key: SyncKey, _ entry: SyncEntry) -> Line {
        .init(
            reading: key.reading,
            word: key.word,
            pos: key.pos,
            comment: entry.deleted ? nil : entry.comment,
            deleted: entry.deleted ? true : nil,
            at: entry.stamp.at,
            seq: entry.stamp.seq,
            by: entry.stamp.by
        )
    }

    private static func lines(of state: SyncState) throws -> [Data] {
        try state.sorted.map { try encoder.encode(line($0.key, $0.value)) }
    }

    private static let encoder: JSONEncoder = {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        return encoder
    }()

    private static func accept(_ line: Line) -> (SyncKey, SyncEntry)? {
        let seq = line.seq ?? 0
        let deleted = line.deleted ?? false
        let comment = deleted ? "" : trimmed(line.comment ?? "")
        guard var key = key(reading: line.reading, word: line.word),
              isShort(comment, 100), isDeviceID(line.by), line.at <= maxStampAt, seq <= SyncClock.maxSeq else {
            return nil
        }
        key.pos = partsOfSpeech.contains(line.pos) ? line.pos : "noun"
        return (key, .init(comment: comment, deleted: deleted, stamp: .init(at: line.at, seq: seq, by: line.by)))
    }

    /// 読みと語句を整える。Windows 版で使えない語（読みがひらがな・長音・中黒以外、空、長すぎる、制御文字）は`nil`
    static func key(reading: String, word: String) -> SyncKey? {
        var scalars = String.UnicodeScalarView()
        for scalar in trimmed(reading).unicodeScalars {
            // カタカナをひらがなにする
            scalars.append((0x30A1...0x30F6).contains(scalar.value) ? Unicode.Scalar(scalar.value - 0x60) ?? scalar : scalar)
        }
        let reading = String(scalars)
        let word = trimmed(word)
        guard !reading.isEmpty, !word.isEmpty, isShort(reading, 60), isShort(word, 100),
              reading.unicodeScalars.allSatisfy({ (0x3041...0x3096).contains($0.value) || $0.value == 0x30FB || $0.value == 0x30FC }) else {
            return nil
        }
        return .init(reading: reading, word: word)
    }

    private static func isShort(_ text: String, _ limit: Int) -> Bool {
        text.unicodeScalars.count <= limit && !text.unicodeScalars.contains { $0.properties.generalCategory == .control }
    }

    private static func trimmed(_ text: String) -> String {
        let scalars = text.unicodeScalars
        guard let first = scalars.firstIndex(where: { !$0.properties.isWhitespace }),
              let last = scalars.lastIndex(where: { !$0.properties.isWhitespace }) else {
            return ""
        }
        return String(scalars[first...last])
    }
}
