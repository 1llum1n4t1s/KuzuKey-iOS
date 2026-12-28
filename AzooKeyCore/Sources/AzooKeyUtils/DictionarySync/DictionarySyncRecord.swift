import Foundation

/// 同期フォルダーから読んだ1つのファイル
public struct DictionarySyncFile: Sendable {
    enum Content: Sendable {
        case state(device: String, SyncState)
        /// 壊れているか、別の形式のファイル
        case unusable
        case newerVersion
        /// 通信できないなどで、今は読めなかった
        case unread
    }

    var name: String
    var content: Content

    init(name: String, content: Content) {
        self.name = name
        self.content = content
    }

    init(name: String, data: Data) {
        self.name = name
        do throws(DictionarySyncFormat.ParseError) {
            let file = try DictionarySyncFormat.parseDeviceFile(data)
            self.content = .state(device: file.device, file.state)
        } catch {
            self.content = switch error {
            case .unusable: .unusable
            case .newerVersion: .newerVersion
            }
        }
    }
}

public struct DictionarySyncResult: Sendable {
    public var record: DictionarySyncRecord
    /// 合わせた後の、この端末の単語
    public var entries: [UserDictionaryEntryCore]
    /// 自分のファイルを書き直す必要があるときの、名前と中身
    public var publication: (name: String, data: Data)?
    public var deviceCount: Int
    /// 新しい版の KuzuKey が書いた、読めないファイルがあった
    public var hasNewerVersion: Bool
    /// 今は読めなかったファイルがあった
    public var hasUnreadFile: Bool
}

/// この端末が知っている全部の語と削除の印、同期の進み具合。
///
/// 削除は、一覧で消したとき（`recordEdit`）にだけ記録する。単語が見当たらないだけでは、消したとは考えない。
public struct DictionarySyncRecord: Equatable, Sendable {
    public enum Failure: Error {
        /// 新しい版の KuzuKey が保存した記録
        case newerVersion
        /// 読めないファイルがあり、最初の同期を始められない
        case unreadFile
    }

    private static let maxPublished = 256
    /// ほかの端末から受け取る単語の上限。同じ読みの単語が65535語を超えると、変換用の辞書を作れない
    private static let maxEntries = 100_000
    private static let maxEntriesPerReading = 1_000

    private(set) var device = DictionarySyncFormat.makeDeviceID()
    private(set) var clock = SyncClock()
    /// 自分が書いた（書こうとした）内容の指紋。新しいものほど後ろ
    private(set) var published: [String] = []
    private(set) var state = SyncState()
    /// 連絡先や iOS のユーザ辞書から流した単語。この端末の一覧には出さない
    private(set) var imported: [SyncKey: DictionarySyncSource] = [:]
    /// 前の同期で流していた出どころ
    private(set) var sources: Set<DictionarySyncSource> = []

    init() {}

    // MARK: 保存

    private struct Stored: Encodable {
        var format = DictionarySyncFormat.recordFormat
        var version = DictionarySyncFormat.version
        var device: String
        var clock: SyncClock
        var published: [String]
        var records: [DictionarySyncFormat.Line]
        var imported: [ImportedKey]
        var sources: [String]
    }

    private struct Loaded: Decodable {
        var device: String
        var clock: SyncClock
        var published: [String]
        var records: [DictionarySyncFormat.MaybeLine]
        var imported: [ImportedKey]?
        var sources: [String]?
    }

    private struct ImportedKey: Codable {
        var reading: String
        var word: String
        var pos: String
        var source: String
    }

    /// - Returns: 壊れていれば`nil`
    public static func load(from data: Data) throws(Failure) -> Self? {
        do throws(DictionarySyncFormat.ParseError) {
            try DictionarySyncFormat.checkHeader(data, format: DictionarySyncFormat.recordFormat)
        } catch {
            if error == .newerVersion {
                throw .newerVersion
            }
            return nil
        }
        guard let loaded = try? JSONDecoder().decode(Loaded.self, from: data), DictionarySyncFormat.isDeviceID(loaded.device) else {
            return nil
        }
        var record = Self()
        record.device = loaded.device
        record.clock = loaded.clock
        record.published = loaded.published
        record.state = DictionarySyncFormat.state(from: loaded.records)
        for item in loaded.imported ?? [] {
            record.imported[.init(reading: item.reading, word: item.word, pos: item.pos)] = .init(rawValue: item.source)
        }
        record.sources = Set((loaded.sources ?? []).compactMap(DictionarySyncSource.init))
        return record
    }

    public func encoded() throws -> Data {
        try JSONEncoder().encode(Stored(
            device: device,
            clock: clock,
            published: published,
            records: state.sorted.map { DictionarySyncFormat.line($0.key, $0.value) },
            imported: imported.sorted { $0.key < $1.key }.map { key, source in
                .init(reading: key.reading, word: key.word, pos: key.pos, source: source.rawValue)
            },
            sources: sources.map(\.rawValue).sorted()
        ))
    }

    // MARK: 端末の単語との対応

    /// iPhone の単語で選べる品詞
    private struct Flags: Equatable {
        var person = false
        var place = false

        static let personParts: Set<String> = ["person", "surname", "given-name", "organization"]
        static let plainParts: Set<String> = ["noun", "proper-noun"]

        init(person: Bool, place: Bool) {
            self.person = person
            self.place = place
        }

        init(_ parts: Set<String>) {
            self.init(person: !parts.isDisjoint(with: Self.personParts), place: parts.contains("place"))
        }

        /// この印の単語には付かない品詞
        var unwantedParts: Set<String> {
            var parts: Set<String> = []
            if !person {
                parts.formUnion(Self.personParts)
            }
            if !place {
                parts.insert("place")
            }
            if person || place {
                parts.formUnion(Self.plainParts)
            }
            return parts
        }

        /// この編集で外す品詞。編集の前から付いていなかった印の品詞は、ほかの端末から届いて辞書にまだ入っていないものなので残す
        func removedParts(from old: Flags?) -> Set<String> {
            var parts = unwantedParts
            guard let old else {
                return parts
            }
            if !old.person, !person {
                parts.subtract(Self.personParts)
            }
            if !old.place, !place {
                parts.remove("place")
            }
            return parts
        }
    }

    /// ほかの端末と共有できる単語なら、その読みと語句。時刻・ランダム変換と、読みに英数字などを含む単語は共有できない
    private static func sharedKey(of entry: UserDictionaryEntryCore) -> SyncKey? {
        guard !entry.isTemplateMode, let key = DictionarySyncFormat.key(reading: entry.ruby, word: entry.word), !looksLikeTemplate(key) else {
            return nil
        }
        return key
    }

    /// 語句に時刻・ランダム変換の書式と同じ形があるか。Windows 版ではただの文字だが、iPhone の変換器は展開する
    private static func looksLikeTemplate(_ key: SyncKey) -> Bool {
        key.word.contains("<date ") || key.word.contains("<random ")
    }

    /// この端末だけに残る単語の数
    public static func unsharedCount(in entries: [UserDictionaryEntryCore]) -> Int {
        entries.count { sharedKey(of: $0) == nil }
    }

    private static func flags(of entries: [UserDictionaryEntryCore]) -> [SyncKey: Flags] {
        entries.reduce(into: [:]) { result, entry in
            guard let key = sharedKey(of: entry) else {
                return
            }
            let known = result[key]
            result[key] = .init(person: entry.isPersonName || known?.person == true, place: entry.isPlaceName || known?.place == true)
        }
    }

    private static func counts(of entries: [UserDictionaryEntryCore]) -> [SyncKey: Int] {
        entries.reduce(into: [:]) { result, entry in
            if let key = sharedKey(of: entry) {
                result[key, default: 0] += 1
            }
        }
    }

    // MARK: 編集

    /// 一覧での追加・変更・削除を記録する
    public mutating func recordEdit(from old: [UserDictionaryEntryCore], to new: [UserDictionaryEntryCore], now: UInt64) {
        let oldCounts = Self.counts(of: old)
        let newCounts = Self.counts(of: new)
        let old = Self.flags(of: old)
        let new = Self.flags(of: new)
        // ほかの端末から届いた単語と同じものを登録したときも、利用者の単語にする
        let changed = Set(old.keys).union(new.keys).filter { old[$0] != new[$0] || newCounts[$0, default: 0] > oldCounts[$0, default: 0] }
        guard !changed.isEmpty else {
            return
        }
        var live = state.livePartsOfSpeech
        let removed = old.keys.filter { new[$0] == nil }
        let added = new.keys.filter { old[$0] == nil }
        var renamed: (to: SyncKey, comment: String)?
        if removed.count == 1, added.count == 1, let flags = new[added[0]] {
            // 読みか語句を直したとみなし、iPhone では選べない品詞とコメントを引き継ぐ
            renamed = (added[0], comment(of: removed[0], parts: live[removed[0]] ?? []))
            for part in (live[removed[0]] ?? []).subtracting(flags.removedParts(from: old[removed[0]])).sorted() {
                insert(added[0], part, comment: comment(of: removed[0], parts: [part]), now: now)
                live[added[0], default: []].insert(part)
            }
        }
        for word in changed.sorted() {
            let parts = live[word] ?? []
            let comment = parts.isEmpty && word == renamed?.to ? renamed?.comment ?? "" : comment(of: word, parts: parts)
            guard let flags = new[word] else {
                for part in parts.sorted() {
                    delete(word, part, now: now)
                }
                continue
            }
            let unwanted = flags.removedParts(from: old[word] ?? (word == renamed?.to ? old[removed[0]] : nil))
            for part in parts.intersection(unwanted).sorted() {
                delete(word, part, now: now)
            }
            takeOver(word, parts.subtracting(unwanted), now: now)
            add(word, flags, to: parts.subtracting(unwanted), comment: DictionarySyncSource.comments.contains(comment) ? "" : comment, now: now)
        }
    }

    /// 流した単語と同じ単語を利用者が登録したら、利用者のものにする。流すのをやめても消えないように、印のコメントを外す
    private mutating func takeOver(_ word: SyncKey, _ parts: Set<String>, now: UInt64) {
        for part in parts.sorted() {
            var key = word
            key.pos = part
            if let comment = state.entries[key]?.comment, DictionarySyncSource.comments.contains(comment) {
                insert(word, part, comment: "", now: now)
                imported[key] = nil
            }
        }
    }

    private func comment(of word: SyncKey, parts: Set<String>) -> String {
        parts.sorted().lazy.compactMap { part in
            var key = word
            key.pos = part
            return state.entries[key]?.comment
        }.first { !$0.isEmpty } ?? ""
    }

    private mutating func delete(_ word: SyncKey, _ part: String, now: UInt64) {
        var key = word
        key.pos = part
        state.merge(key, .init(comment: "", deleted: true, stamp: stamp(for: key, now: now)))
    }

    /// 今ある記録より新しい刻印。時計を合わせなかった、先すぎる時刻の記録も上書きできるようにする
    private mutating func stamp(for key: SyncKey, now: UInt64) -> SyncStamp {
        let stamp = clock.next(now: now, by: device)
        guard let old = state.entries[key]?.stamp, old > stamp else {
            return stamp
        }
        var clock = SyncClock(at: old.at, seq: old.seq)
        let raised = clock.next(now: 0, by: device)
        // 使える値の上限に達した記録は、上書きできない
        return raised.at <= DictionarySyncFormat.maxStampAt ? raised : stamp
    }

    /// 足りない品詞だけを足す
    private mutating func add(_ word: SyncKey, _ flags: Flags, to parts: Set<String>, comment: String = "", now: UInt64) {
        for part in Self.missingParts(of: flags, in: parts) {
            insert(word, part, comment: comment, now: now)
        }
    }

    private static func missingParts(of flags: Flags, in parts: Set<String>) -> [String] {
        var missing: [String] = []
        if flags.person, parts.isDisjoint(with: Flags.personParts) {
            missing.append("person")
        }
        if flags.place, !parts.contains("place") {
            missing.append("place")
        }
        if parts.isEmpty, missing.isEmpty {
            missing.append("noun")
        }
        return missing
    }

    private mutating func insert(_ word: SyncKey, _ part: String, comment: String, now: UInt64) {
        var key = word
        key.pos = part
        state.merge(key, .init(comment: comment, deleted: false, stamp: stamp(for: key, now: now)))
    }

    /// 記録に足りない品詞がある、この端末の単語
    private func unrecorded(in entries: [UserDictionaryEntryCore]) -> [SyncKey: Flags] {
        let live = state.livePartsOfSpeech
        return Self.flags(of: entries).filter { !Self.missingParts(of: $0.value, in: live[$0.key] ?? []).isEmpty }
    }

    /// 足りない品詞を、この端末での追加とする
    /// - Parameters:
    ///   - keepsDeletions: 削除の印がある単語と品詞は足さない
    ///   - takesOver: ほかの端末が流した単語と同じなら、利用者のものにする
    private mutating func reconcile(_ words: [SyncKey: Flags], keepsDeletions: Bool, takesOver: Bool, now: UInt64) {
        let live = state.livePartsOfSpeech
        var deleted: [SyncKey: Set<String>] = [:]
        if keepsDeletions {
            for key in state.entries.filter(\.value.deleted).keys {
                deleted[key.wordOnly, default: []].insert(key.pos)
            }
        }
        for (word, flags) in words.sorted(by: { $0.key < $1.key }) {
            let parts = live[word] ?? []
            var flags = flags
            if let deletedParts = deleted[word] {
                guard !parts.isEmpty else {
                    continue
                }
                flags.person = flags.person && deletedParts.isDisjoint(with: Flags.personParts)
                flags.place = flags.place && !deletedParts.contains("place")
            }
            // 品詞だけが変わった単語と、記録が壊れて出どころが分からない単語は、流した端末のものとして残す
            if takesOver, deleted[word] == nil {
                takeOver(word, parts, now: now)
            }
            add(word, flags, to: parts, now: now)
        }
    }

    // MARK: ユーザ辞書の外の単語

    /// 連絡先と iOS のユーザ辞書の単語を記録に足し、無くなったものを消す
    private mutating func applyImports(_ contents: [DictionarySyncSource: DictionarySyncSource.Content]) {
        // 流した後に、ほかの端末で消したかコメントを変えた単語は、利用者に任せる
        imported = imported.filter { key, source in
            state.entries[key].map { !$0.deleted && $0.comment == source.comment } ?? false
        }
        var wanted: [SyncKey: (key: SyncKey, source: DictionarySyncSource)] = [:]
        for source in DictionarySyncSource.allCases {
            guard case let .words(words) = contents[source] else {
                continue
            }
            for item in words.sorted(by: { $0.kind.rawValue < $1.kind.rawValue }) {
                guard let word = DictionarySyncFormat.key(reading: item.reading, word: item.word), !Self.looksLikeTemplate(word), wanted[word] == nil else {
                    continue
                }
                var key = word
                key.pos = item.partOfSpeech
                wanted[word] = (key, source)
            }
        }
        for (key, source) in imported.sorted(by: { $0.key < $1.key }) {
            if case .unavailable = contents[source] {
                continue
            }
            if wanted[key.wordOnly]?.key != key {
                imported[key] = nil
                state.merge(key, .init(comment: "", deleted: true, stamp: importStamp(for: key)))
            }
        }
        let live = state.livePartsOfSpeech
        // 別の品詞で消した単語も、同じ名前なら戻さない
        let deletedElsewhere = Set(state.entries.filter { $0.value.deleted && $0.value.stamp.by != device }.map(\.key.wordOnly))
        for (word, item) in wanted.sorted(by: { $0.key < $1.key }) {
            if live[word] != nil {
                // 同じ連絡先を使う別の端末か、入れ直す前のこの端末が流した単語
                if let old = state.entries[item.key], !old.deleted, old.comment == item.source.comment {
                    imported[item.key] = item.source
                }
                continue
            }
            // ほかの端末で消した単語は、流す設定を入れ直すまで戻さない
            if deletedElsewhere.contains(word), sources.contains(item.source) {
                continue
            }
            state.merge(item.key, .init(comment: item.source.comment, deleted: false, stamp: importStamp(for: item.key)))
            imported[item.key] = item.source
        }
        for source in DictionarySyncSource.allCases {
            switch contents[source] ?? .off {
            case .off: sources.remove(source)
            case .unavailable: break
            case .words: sources.insert(source)
            }
        }
    }

    /// 流した単語の刻印。今ある記録をやっと上書きできるだけの古いものにして、まだ届いていない利用者の登録や編集が、いつ届いても勝つようにする
    private func importStamp(for key: SyncKey) -> SyncStamp {
        guard let old = state.entries[key]?.stamp else {
            return .init(at: 0, seq: 0, by: device)
        }
        var clock = SyncClock(at: old.at, seq: old.seq)
        return clock.next(now: 0, by: device)
    }

    /// 流した単語としてだけ記録にあるか
    private func isOnlyImported(_ word: SyncKey, _ parts: Set<String>) -> Bool {
        !parts.isEmpty && parts.allSatisfy { imported[.init(reading: word.reading, word: word.word, pos: $0)] != nil }
    }

    // MARK: 同期

    /// フォルダーのファイルと、この端末の単語を合わせる
    /// - Parameters:
    ///   - record: 前の記録。初めて同期するときと、壊れているときは`nil`
    ///   - isRecordDamaged: 前の記録が壊れているか。前の同期の後にほかの端末で消した単語を、足し直さないようにする
    ///   - imports: 連絡先と iOS のユーザ辞書の単語。無いものは流さない
    ///   - makeID: 新しい単語に付ける、重ならない番号
    public static func merge(
        record: Self?,
        isRecordDamaged: Bool = false,
        files: [DictionarySyncFile],
        entries: [UserDictionaryEntryCore],
        imports: [DictionarySyncSource: DictionarySyncSource.Content] = [:],
        computer: String,
        appVersion: String,
        now: UInt64,
        makeID: () -> Int
    ) throws -> DictionarySyncResult {
        let hasUnreadFile = files.contains {
            if case .unread = $0.content { true } else { false }
        }
        if record == nil, hasUnreadFile {
            // 削除の印を読まないまま始めると、ほかの端末で消した単語が戻る
            throw Failure.unreadFile
        }
        var merged = record ?? Self()
        // 前の同期が辞書と記録の一方だけを保存して止まっていても、ほかの端末のコメント・品詞・削除を
        // 上書きしないように、記録に足りない単語だけを覚えておき、合わせた後もまだ足りなければ足す
        let unrecorded = merged.unrecorded(in: entries)
        var devices: Set<String> = []
        var knownKeys: Set<SyncKey> = []
        var hasNewerVersion = false
        for file in files {
            switch file.content {
            case let .state(device, state):
                devices.insert(device)
                if let newest = state.entries.values.map(\.stamp).max() {
                    merged.clock.observe(newest)
                }
                merged.state.merge(state)
                knownKeys.formUnion(state.entries.keys)
            case .newerVersion:
                hasNewerVersion = true
            case .unusable, .unread:
                break
            }
        }
        merged.reconcile(unrecorded, keepsDeletions: record != nil || isRecordDamaged, takesOver: !isRecordDamaged, now: now)
        merged.applyImports(imports)
        merged.state.pruneTombstones()

        var ownDigest: String?
        var canPublish = true
        if let own = files.first(where: { $0.name == "\(merged.device).json" }) {
            switch own.content {
            case let .state(device, state):
                let digest = try DictionarySyncFormat.digest(device: device, state: state)
                if merged.published.contains(digest) {
                    ownDigest = digest
                } else {
                    // バックアップから復元した別の端末が、同じ名前で書いている
                    merged.device = DictionarySyncFormat.makeDeviceID()
                    merged.published = []
                }
            case .unusable:
                break
            case .newerVersion, .unread:
                canPublish = false
            }
        }
        devices.insert(merged.device)
        let published = merged.state.published(knownKeys: knownKeys)
        let digest = try DictionarySyncFormat.digest(device: merged.device, state: published)
        var publication: (name: String, data: Data)?
        if canPublish, ownDigest != digest {
            // 途中で止まっても自分のファイルと分かるように、書く前に指紋を残す
            // 今フォルダーにある内容の指紋は、書けないまま何度編集しても残す
            let latest = [ownDigest, digest].compactMap(\.self)
            merged.published = (merged.published.filter { !latest.contains($0) } + latest).suffix(maxPublished)
            publication = (
                "\(merged.device).json",
                try DictionarySyncFormat.deviceFile(device: merged.device, computer: computer, appVersion: appVersion, now: now, state: published)
            )
        }
        return .init(
            record: merged,
            entries: merged.applied(to: entries, makeID: makeID),
            publication: publication,
            deviceCount: devices.count,
            hasNewerVersion: hasNewerVersion,
            hasUnreadFile: hasUnreadFile
        )
    }

    /// 記録に合わせた単語の一覧。共有できない単語と、動詞の印は、この端末のものを残す
    private func applied(to entries: [UserDictionaryEntryCore], makeID: () -> Int) -> [UserDictionaryEntryCore] {
        let live = state.livePartsOfSpeech.filter { !isOnlyImported($0.key, $0.value) }.mapValues(Flags.init)
        let current = Self.flags(of: entries)
        var rewritten: Set<SyncKey> = []
        var result: [UserDictionaryEntryCore] = []
        for var entry in entries {
            guard let key = Self.sharedKey(of: entry) else {
                result.append(entry)
                continue
            }
            guard let flags = live[key] else {
                continue
            }
            if current[key] != flags {
                guard rewritten.insert(key).inserted else {
                    continue
                }
                entry.isPersonName = flags.person
                entry.isPlaceName = flags.place
                entry.isVerb = entries.contains { $0.isVerb && Self.sharedKey(of: $0) == key }
            }
            result.append(entry)
        }
        var readings = Dictionary(grouping: live.keys.filter { current[$0] != nil }, by: \.reading).mapValues(\.count)
        for (key, flags) in live.filter({ current[$0.key] == nil && !Self.looksLikeTemplate($0.key) }).sorted(by: { $0.key < $1.key }) {
            guard result.count < Self.maxEntries else {
                break
            }
            guard readings[key.reading, default: 0] < Self.maxEntriesPerReading else {
                continue
            }
            readings[key.reading, default: 0] += 1
            result.append(.init(
                ruby: key.reading,
                word: key.word,
                isVerb: false,
                isPersonName: flags.person,
                isPlaceName: flags.place,
                id: makeID(),
                isTemplateMode: false,
                formatLiteral: nil
            ))
        }
        return result
    }
}
