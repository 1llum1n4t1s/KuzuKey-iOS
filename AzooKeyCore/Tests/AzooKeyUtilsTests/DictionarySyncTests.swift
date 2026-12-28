@testable import AzooKeyUtils
import KanaKanjiConverterModule
import XCTest

final class DictionarySyncTests: XCTestCase {
    private typealias Entry = UserDictionaryEntryCore

    /// 1台の端末。同期フォルダーは、名前と中身の辞書で表す
    private struct Device {
        var record: DictionarySyncRecord?
        var isRecordDamaged = false
        var entries: [Entry] = []
        var nextID = 0

        var words: [String] {
            entries.map { "\($0.ruby)/\($0.word)" + ($0.isPersonName ? "/人" : "") + ($0.isPlaceName ? "/地" : "") + ($0.isVerb ? "/動" : "") }.sorted()
        }

        mutating func edit(now: UInt64, _ change: (inout [Entry]) -> Void) {
            let old = entries
            change(&entries)
            record?.recordEdit(from: old, to: entries, now: now)
        }

        @discardableResult
        mutating func sync(_ folder: inout [String: Data], now: UInt64, publishes: Bool = true) throws -> DictionarySyncResult {
            let files = folder.sorted { $0.key < $1.key }.map { DictionarySyncFile(name: $0.key, data: $0.value) }
            var id = nextID
            let result = try DictionarySyncRecord.merge(
                record: record, isRecordDamaged: isRecordDamaged, files: files, entries: entries, computer: "iPhone", appVersion: "1.0.0", now: now
            ) {
                id += 1
                return 1000 + id
            }
            nextID = id
            // 保存と読み直しを通す
            record = try DictionarySyncRecord.load(from: result.record.encoded())
            XCTAssertEqual(record, result.record)
            isRecordDamaged = false
            entries = result.entries
            if publishes, let publication = result.publication {
                folder[publication.name] = publication.data
            }
            return result
        }
    }

    private func entry(_ ruby: String, _ word: String, person: Bool = false, place: Bool = false, verb: Bool = false, literal: String? = nil) -> Entry {
        .init(ruby: ruby, word: word, isVerb: verb, isPersonName: person, isPlaceName: place, id: Int.random(in: 0..<1000), isTemplateMode: literal != nil, formatLiteral: literal)
    }

    private let windowsID = "0123456789abcdef0123456789abcdef"

    private func windowsFile(_ lines: [String], version: Int = 1) -> Data {
        Data("""
        {"format":"kuzukey-user-dictionary-sync","version":\(version),"device":"\(windowsID)","computer":"PC","app_version":"1.0.50","written_at":1000,"future":{"a":1},"records":[
        \(lines.joined(separator: ",\n"))
        ]}
        """.utf8)
    }

    func testAddsChangesAndDeletionsReachTheOtherDevice() throws {
        var folder: [String: Data] = [:]
        var phone = Device(entries: [entry("くずきー", "KuzuKey"), entry("たろう", "太郎", person: true)])
        var tablet = Device(entries: [entry("くずきー", "KuzuKey"), entry("おおさか", "大阪", place: true)])
        try phone.sync(&folder, now: 1)
        try tablet.sync(&folder, now: 2)
        try phone.sync(&folder, now: 3)
        XCTAssertEqual(phone.words, ["おおさか/大阪/地", "くずきー/KuzuKey", "たろう/太郎/人"])
        XCTAssertEqual(tablet.words, phone.words)

        phone.edit(now: 4) { $0.removeAll { $0.word == "大阪" } }
        tablet.edit(now: 5) { entries in
            let index = entries.firstIndex { $0.word == "太郎" }!
            entries[index].isPersonName = false
        }
        try phone.sync(&folder, now: 6)
        try tablet.sync(&folder, now: 7)
        try phone.sync(&folder, now: 8)
        XCTAssertEqual(phone.words, ["くずきー/KuzuKey", "たろう/太郎"])
        XCTAssertEqual(tablet.words, phone.words)

        // そろった後は書かない
        try tablet.sync(&folder, now: 9)
        XCTAssertNil(try phone.sync(&folder, now: 10).publication)
        XCTAssertNil(try tablet.sync(&folder, now: 11).publication)
    }

    func testReadsAndKeepsTheWindowsFormat() throws {
        var folder = ["\(windowsID).json": windowsFile([
            #"{"reading":"かいぎ","word":"会議室A","pos":"short-reading","comment":"3階","at":10,"seq":0,"by":"0123456789abcdef0123456789abcdef"}"#,
            #"{"reading":"やまだ","word":"山田","pos":"surname","comment":"","at":10,"seq":1,"by":"0123456789abcdef0123456789abcdef"}"#,
            #"{"reading":"けした","word":"消した","pos":"noun","deleted":true,"at":10,"seq":2,"by":"0123456789abcdef0123456789abcdef"}"#,
            #"{"reading":"abc","word":"英字","pos":"noun","comment":"","at":10,"seq":3,"by":"0123456789abcdef0123456789abcdef"}"#,
            #"{"reading":"みらい","word":"未来","pos":"noun","comment":"","at":9007199254740993,"seq":0,"by":"0123456789abcdef0123456789abcdef"}"#,
            #"{"broken":true}"#
        ])]
        var phone = Device()
        try phone.sync(&folder, now: 20)
        XCTAssertEqual(phone.words, ["かいぎ/会議室A", "やまだ/山田/人"])
        let own = try XCTUnwrap(folder.first { $0.key != "\(windowsID).json" })
        let text = try XCTUnwrap(String(data: own.value, encoding: .utf8))
        XCTAssertTrue(text.contains(#""comment":"3階""#))
        XCTAssertTrue(text.contains(#""pos":"surname""#))
        XCTAssertTrue(text.contains(#""deleted":true"#))

        phone.edit(now: 21) { $0.removeAll { $0.word == "会議室A" } }
        try phone.sync(&folder, now: 22)
        XCTAssertEqual(phone.words, ["やまだ/山田/人"])
    }

    func testKeepsWordsThatCannotBeShared() throws {
        var folder: [String: Data] = [:]
        let local = [entry("いま", "", literal: "<date format=\"HH:mm\">"), entry("ios", "iOS"), entry("ながい", String(repeating: "長", count: 101))]
        var phone = Device(entries: local + [entry("ぐぐる", "ググる", verb: true)])
        try phone.sync(&folder, now: 1)
        XCTAssertEqual(DictionarySyncRecord.unsharedCount(in: phone.entries), 3)
        XCTAssertEqual(Array(phone.entries.prefix(3)), local)
        XCTAssertTrue(phone.words.contains("ぐぐる/ググる/動"))
        var tablet = Device()
        try tablet.sync(&folder, now: 2)
        XCTAssertEqual(tablet.words, ["ぐぐる/ググる"])
    }

    func testMissingWordsAreNotTreatedAsDeleted() throws {
        var folder: [String: Data] = [:]
        var phone = Device(entries: [entry("くずきー", "KuzuKey")])
        try phone.sync(&folder, now: 1)
        phone.entries = []
        try phone.sync(&folder, now: 2)
        XCTAssertEqual(phone.words, ["くずきー/KuzuKey"])
    }

    func testDeletionSurvivesALostRecord() throws {
        var folder: [String: Data] = [:]
        var phone = Device(entries: [entry("あ", "亜"), entry("い", "井")])
        var tablet = Device()
        try phone.sync(&folder, now: 1)
        try tablet.sync(&folder, now: 2)
        phone.edit(now: 3) { $0.removeAll { $0.word == "亜" } }
        try phone.sync(&folder, now: 4)
        XCTAssertNil(try DictionarySyncRecord.load(from: Data("壊れた記録".utf8)))
        phone.record = nil
        try phone.sync(&folder, now: 5)
        try tablet.sync(&folder, now: 6)
        XCTAssertEqual(phone.words, ["い/井"])
        XCTAssertEqual(tablet.words, ["い/井"])

        // 記録が壊れた後に、ほかの端末で消した単語も戻さない
        tablet.edit(now: 7) { $0.removeAll() }
        try tablet.sync(&folder, now: 8)
        phone.record = nil
        phone.isRecordDamaged = true
        phone.entries.append(entry("う", "宇"))
        try phone.sync(&folder, now: 9)
        try tablet.sync(&folder, now: 10)
        XCTAssertEqual(phone.words, ["う/宇"])
        XCTAssertEqual(tablet.words, ["う/宇"])
    }

    func testRenamingKeepsThePartOfSpeechAndComment() throws {
        var folder = ["\(windowsID).json": windowsFile([
            #"{"reading":"かいぎ","word":"会議室A","pos":"short-reading","comment":"3階","at":10,"seq":0,"by":"0123456789abcdef0123456789abcdef"}"#,
            #"{"reading":"やまだ","word":"山田","pos":"surname","comment":"同僚","at":10,"seq":1,"by":"0123456789abcdef0123456789abcdef"}"#
        ])]
        var phone = Device()
        try phone.sync(&folder, now: 20)
        phone.edit(now: 21) { entries in
            let index = entries.firstIndex { $0.word == "会議室A" }!
            entries[index].word = "会議室B"
        }
        phone.edit(now: 22) { entries in
            let index = entries.firstIndex { $0.word == "山田" }!
            entries[index].ruby = "やまた"
        }
        let state = try XCTUnwrap(phone.record).state
        XCTAssertEqual(state.entries[SyncKey(reading: "かいぎ", word: "会議室B", pos: "short-reading")]?.comment, "3階")
        XCTAssertEqual(state.entries[SyncKey(reading: "やまた", word: "山田", pos: "surname")]?.comment, "同僚")
        XCTAssertEqual(state.entries.count { !$0.value.deleted }, 2)

        // 種類を変えて直したときは、合わない品詞だけを付け替え、コメントは残す
        phone.edit(now: 23) { entries in
            let index = entries.firstIndex { $0.ruby == "やまた" }!
            entries[index].word = "山多"
            entries[index].isPersonName = false
        }
        let changed = try XCTUnwrap(phone.record).state
        XCTAssertEqual(changed.livePartsOfSpeech[SyncKey(reading: "やまた", word: "山多")], ["noun"])
        XCTAssertEqual(changed.entries[SyncKey(reading: "やまた", word: "山多", pos: "noun")]?.comment, "同僚")
    }

    func testWordsLikeTemplatesStayOnTheOtherDevice() throws {
        var folder = ["\(windowsID).json": windowsFile([
            #"{"reading":"さい","word":"<random type=\"int\" value=\"5\">","pos":"noun","comment":"","at":10,"seq":0,"by":"0123456789abcdef0123456789abcdef"}"#
        ])]
        var phone = Device(entries: [entry("あ", "亜")])
        try phone.sync(&folder, now: 20)
        phone.edit(now: 21) { $0.append(entry("い", "井")) }
        try phone.sync(&folder, now: 22)
        XCTAssertEqual(phone.words, ["あ/亜", "い/井"])
        // 消したことにはせず、ほかの端末へ渡す
        XCTAssertEqual(phone.record?.state.entries.values.filter(\.deleted).count, 0)
        XCTAssertEqual(phone.record?.state.entries.count, 3)
    }

    func testLimitsWordsWithTheSameReading() throws {
        let lines = (0..<1_100).map { #"{"reading":"あ","word":"語\#($0)","pos":"noun","at":10,"seq":\#($0),"by":"0123456789abcdef0123456789abcdef"}"# }
        var folder = ["\(windowsID).json": windowsFile(lines)]
        var phone = Device()
        try phone.sync(&folder, now: 20)
        XCTAssertEqual(phone.entries.count, 1_000)
        try phone.sync(&folder, now: 21)
        XCTAssertEqual(phone.entries.count, 1_000)
        XCTAssertEqual(phone.record?.state.entries.values.filter(\.deleted).count, 0)
    }

    func testBrokenTimestampsDoNotStopThisDevice() throws {
        var folder = ["\(windowsID).json": windowsFile([
            #"{"reading":"あ","word":"亜","pos":"noun","at":9007199254740992,"seq":2147483647,"by":"0123456789abcdef0123456789abcdef"}"#
        ])]
        var phone = Device()
        try phone.sync(&folder, now: 20)
        phone.edit(now: 21) { $0.append(entry("い", "井")) }
        try phone.sync(&folder, now: 22)
        XCTAssertEqual(phone.words, ["あ/亜", "い/井"])
        XCTAssertNil(try phone.sync(&folder, now: 23).publication)
        XCTAssertEqual(folder.count, 2)

        phone.edit(now: 24) { $0.removeAll() }
        try phone.sync(&folder, now: 25)
        XCTAssertEqual(phone.words, ["あ/亜"]) // 刻印が上限なので、上書きできない
        folder["\(windowsID).json"] = windowsFile([
            #"{"reading":"う","word":"宇","pos":"noun","at":9007199254740000,"seq":3,"by":"0123456789abcdef0123456789abcdef"}"#
        ])
        try phone.sync(&folder, now: 26)
        phone.edit(now: 27) { $0.removeAll { $0.word == "宇" } }
        try phone.sync(&folder, now: 28)
        XCTAssertEqual(phone.words, ["あ/亜"])

        var clock = SyncClock(at: 5, seq: SyncClock.maxSeq)
        XCTAssertEqual(clock.next(now: 1, by: "").at, 6)
    }

    func testDetectsTemplatesTheConverterCannotExpand() {
        for word in ["亜", "<", "<random type=\"int\" value=\"1,6\">", "<random type=\"string\" value=\"大吉,凶\">", "今日は<date format=\"HH:mm\" type=\"western\" language=\"ja_JP\" delta=\"0\" deltaunit=\"1\">"] {
            XCTAssertTrue(TemplateLiteralStorage.canExpand(word), word)
            _ = Candidate.parseTemplate(word)
        }
        for word in [
            "<random type=\"int\" value=\"5\">", "<random type=\"int\" value=\"6,1\">", "<random type=\"x\" value=\"1\">", "<random type=\"double\" value=\"a,b\">",
            "<date format=\"y\" type=\"x\" language=\"ja_JP\" delta=\"0\" deltaunit=\"1\">", "<date format=\"y\" type=\"western\" language=\"fr\" delta=\"0\" deltaunit=\"1\">",
            "<date format=\"y\" type=\"western\" language=\"ja_JP\" delta=\"9223372036854775807\" deltaunit=\"2\">"
        ] {
            XCTAssertFalse(TemplateLiteralStorage.canExpand(word), word)
        }
    }

    func testRestoredDeviceTakesANewName() throws {
        var folder: [String: Data] = [:]
        var phone = Device(entries: [entry("あ", "亜")])
        try phone.sync(&folder, now: 1)
        var restored = phone
        phone.edit(now: 2) { $0.append(entry("い", "井")) }
        try phone.sync(&folder, now: 3)
        restored.edit(now: 4) { $0.append(entry("う", "宇")) }
        try restored.sync(&folder, now: 5)
        XCTAssertEqual(folder.count, 2)
        try phone.sync(&folder, now: 6)
        XCTAssertEqual(phone.words, ["あ/亜", "い/井", "う/宇"])
        XCTAssertEqual(restored.words, phone.words)
        XCTAssertEqual(folder.count, 2)
    }

    func testInterruptedPublicationIsNotAnotherDevice() throws {
        var folder: [String: Data] = [:]
        var phone = Device(entries: [entry("あ", "亜")])
        try phone.sync(&folder, now: 1)
        phone.edit(now: 2) { $0.append(entry("い", "井")) }
        try phone.sync(&folder, now: 3, publishes: false)
        try phone.sync(&folder, now: 4)
        XCTAssertEqual(folder.count, 1)
        XCTAssertNil(try phone.sync(&folder, now: 5).publication)
    }

    func testUnreadableAndNewerFiles() throws {
        let unread = DictionarySyncFile(name: "\(windowsID).json", content: .unread)
        let newer = DictionarySyncFile(name: "\(windowsID).json", data: windowsFile([], version: 2))
        func merge(_ record: DictionarySyncRecord?, _ file: DictionarySyncFile) throws -> DictionarySyncResult {
            try DictionarySyncRecord.merge(record: record, files: [file], entries: [entry("あ", "亜")], computer: "", appVersion: "", now: 1) { 0 }
        }
        XCTAssertThrowsError(try merge(nil, unread))
        let result = try merge(nil, newer)
        XCTAssertTrue(result.hasNewerVersion)
        XCTAssertEqual(result.entries.count, 1)
        XCTAssertTrue(try merge(result.record, unread).hasUnreadFile)
        XCTAssertThrowsError(try DictionarySyncRecord.load(from: Data(#"{"format":"kuzukey-user-dictionary-sync-state","version":2}"#.utf8)))
    }

    func testCanonicallyEquivalentWordsStayDifferent() {
        let composed = SyncKey(reading: "が", word: "が")
        let decomposed = SyncKey(reading: "が", word: "か\u{3099}")
        XCTAssertNotEqual(composed, decomposed)
        XCTAssertTrue((composed < decomposed) != (decomposed < composed))
    }

    func testFolderRoundTrip() async throws {
        let base = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: base, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: base) }
        let folder = DictionarySyncFolder(bookmark: try DictionarySyncFolder.bookmark(for: base))
        let empty = try await folder.load()
        XCTAssertTrue(empty.files.isEmpty)
        try await folder.publish(name: "\(windowsID).json", data: windowsFile([]))
        try FileManager.default.createDirectory(at: base.appendingPathComponent("KuzuKey/UserDictionary/folder.json"), withIntermediateDirectories: true)
        let expected = base.appendingPathComponent("KuzuKey/UserDictionary/\(windowsID).json")
        XCTAssertTrue(FileManager.default.fileExists(atPath: expected.path))
        try Data().write(to: expected.deletingLastPathComponent().appendingPathComponent("~temporary.json"))
        let loaded = try await folder.load()
        XCTAssertEqual(loaded.files.map(\.name), ["\(windowsID).json"])
        XCTAssertEqual(DictionarySyncFolder.directory(for: base.appendingPathComponent("KuzuKey")) { _ in true }.lastPathComponent, "UserDictionary")
        XCTAssertEqual(DictionarySyncFolder.directory(for: base.appendingPathComponent("KuzuKey")) { _ in true }.path, expected.deletingLastPathComponent().path)
        XCTAssertEqual(DictionarySyncFolder.directory(for: expected.deletingLastPathComponent()) { _ in false }.path, expected.deletingLastPathComponent().path)
        try FileManager.default.removeItem(at: base)
        do {
            _ = try await folder.load()
            XCTFail("消えたフォルダーは開けない")
        } catch DictionarySyncFolder.Failure.missing {}
    }

    func testCloudPlaceholderNames() {
        XCTAssertEqual(DictionarySyncFolder.deviceFileName(for: ".\(windowsID).json.icloud"), "\(windowsID).json")
        XCTAssertEqual(DictionarySyncFolder.deviceFileName(for: "\(windowsID) (1).json"), "\(windowsID) (1).json")
        XCTAssertNil(DictionarySyncFolder.deviceFileName(for: "~\(windowsID).json.tmp"))
        XCTAssertNil(DictionarySyncFolder.deviceFileName(for: ".DS_Store"))
    }
}
