import Foundation

struct SyncKey: Hashable, Comparable, Sendable {
    var reading: String
    var word: String
    var pos = ""

    private var fields: [String] { [reading, word, pos] }

    var wordOnly: Self { .init(reading: reading, word: word) }

    static func == (lhs: Self, rhs: Self) -> Bool {
        zip(lhs.fields, rhs.fields).allSatisfy { $0.utf8.elementsEqual($1.utf8) }
    }

    func hash(into hasher: inout Hasher) {
        for field in fields {
            hasher.combine(Array(field.utf8))
        }
    }

    static func < (lhs: Self, rhs: Self) -> Bool {
        for (left, right) in zip(lhs.fields, rhs.fields) where !left.utf8.elementsEqual(right.utf8) {
            return left.utf8.lexicographicallyPrecedes(right.utf8)
        }
        return false
    }
}

struct SyncStamp: Comparable, Sendable {
    var at: UInt64
    var seq: UInt32
    var by: String

    static func < (lhs: Self, rhs: Self) -> Bool {
        (lhs.at, lhs.seq, lhs.by) < (rhs.at, rhs.seq, rhs.by)
    }
}

struct SyncEntry: Equatable, Sendable {
    var comment: String
    var deleted: Bool
    var stamp: SyncStamp

    func beats(_ other: Self) -> Bool {
        if stamp != other.stamp {
            return stamp > other.stamp
        }
        if deleted != other.deleted {
            return deleted
        }
        return other.comment.utf8.lexicographicallyPrecedes(comment.utf8)
    }
}

struct SyncClock: Codable, Equatable, Sendable {
    var at: UInt64 = 0
    var seq: UInt32 = 0

    private static let maxObserved: UInt64 = 7_258_118_400_000
    static let maxSeq = UInt32.max / 2

    mutating func observe(_ stamp: SyncStamp) {
        if stamp.at <= Self.maxObserved, (stamp.at, stamp.seq) > (at, seq) {
            (at, seq) = (stamp.at, stamp.seq)
        }
    }

    mutating func next(now: UInt64, by device: String) -> SyncStamp {
        if now > at {
            (at, seq) = (now, 0)
        } else if seq < Self.maxSeq {
            seq += 1
        } else {
            (at, seq) = (at + 1, 0)
        }
        return .init(at: at, seq: seq, by: device)
    }
}

struct SyncState: Equatable, Sendable {
    static let maxTombstones = 100_000

    private(set) var entries: [SyncKey: SyncEntry] = [:]

    var sorted: [(key: SyncKey, value: SyncEntry)] {
        entries.sorted { $0.key < $1.key }
    }

    var livePartsOfSpeech: [SyncKey: Set<String>] {
        entries.reduce(into: [:]) { result, item in
            if !item.value.deleted {
                result[item.key.wordOnly, default: []].insert(item.key.pos)
            }
        }
    }

    mutating func merge(_ key: SyncKey, _ entry: SyncEntry) {
        if entries[key].map({ entry.beats($0) }) ?? true {
            entries[key] = entry
        }
    }

    mutating func merge(_ other: Self) {
        for (key, entry) in other.entries {
            merge(key, entry)
        }
    }

    func published(knownKeys: Set<SyncKey>) -> Self {
        .init(entries: entries.filter { !$0.value.deleted || knownKeys.contains($0.key) })
    }

    mutating func pruneTombstones() {
        let tombstones = entries.filter(\.value.deleted)
        guard tombstones.count > Self.maxTombstones else {
            return
        }
        for (key, _) in tombstones.sorted(by: { $0.value.stamp < $1.value.stamp }).prefix(tombstones.count - Self.maxTombstones) {
            entries[key] = nil
        }
    }
}
