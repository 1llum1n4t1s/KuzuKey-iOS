import Foundation

/// 語の同一性。Windows 版と同じく、読み・語句・品詞が同じなら同じ語とする。
///
/// `String`の比較は、合成済みの文字と結合文字の並びを同じとみなす。Windows 版はバイト列で比べるので、合わせる。
struct SyncKey: Hashable, Comparable, Sendable {
    var reading: String
    var word: String
    var pos = ""

    private var fields: [String] { [reading, word, pos] }

    /// 品詞を除いたもの。iPhone の1つの単語は、複数の品詞を持つことがある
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

/// 記録の新しさ。時刻（ミリ秒）、同じ時刻の中の連番、書いた端末の順に比べる。
struct SyncStamp: Comparable, Sendable {
    var at: UInt64
    var seq: UInt32
    var by: String

    static func < (lhs: Self, rhs: Self) -> Bool {
        (lhs.at, lhs.seq, lhs.by) < (rhs.at, rhs.seq, rhs.by)
    }
}

/// 1語の値。削除した語は、ほかの端末に伝えるために印を残す。
struct SyncEntry: Equatable, Sendable {
    var comment: String
    var deleted: Bool
    var stamp: SyncStamp

    /// 刻印が同じときも内容で決めて、取り込む順序で結果が変わらないようにする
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

/// 見た最大の刻印を持つ時計。端末の時計が戻っても、新しい刻印は前のものより大きくなる。
struct SyncClock: Codable, Equatable, Sendable {
    var at: UInt64 = 0
    var seq: UInt32 = 0

    /// これより先の時刻（西暦2200年）は、端末の時計の狂いではなく壊れた値とみなす。合わせると、この端末の刻印も使えない値になる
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

/// 全部の語と、削除の印。合成は、どの順に取り込んでも同じ結果になる。
struct SyncState: Equatable, Sendable {
    static let maxTombstones = 100_000

    private(set) var entries: [SyncKey: SyncEntry] = [:]

    var sorted: [(key: SyncKey, value: SyncEntry)] {
        entries.sorted { $0.key < $1.key }
    }

    /// 生きている語の品詞を、語ごとにまとめたもの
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

    /// 置き場に書く内容。流すのをやめた名前の削除の印は、置き場のどのファイルにも無ければ書かない。
    ///
    /// 前の置き場の名前を、新しい置き場に書かないようにする。印は端末の記録に残すので、後からその名前が現れたら書く
    func published(knownKeys: Set<SyncKey>) -> Self {
        // 時刻が0の刻印は、流した単語だけが持つ
        .init(entries: entries.filter { !$0.value.deleted || $0.value.stamp.at > 0 || knownKeys.contains($0.key) })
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
