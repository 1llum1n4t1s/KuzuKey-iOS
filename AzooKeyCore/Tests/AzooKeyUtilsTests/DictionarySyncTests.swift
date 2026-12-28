@testable import AzooKeyUtils
import Foundation
import KanaKanjiConverterModule
import Testing

struct DictionarySyncTests {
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
            #expect(record == result.record)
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

    @Test func addsChangesAndDeletionsReachTheOtherDevice() throws {
        var folder: [String: Data] = [:]
        var phone = Device(entries: [entry("くずきー", "KuzuKey"), entry("たろう", "太郎", person: true)])
        var tablet = Device(entries: [entry("くずきー", "KuzuKey"), entry("おおさか", "大阪", place: true)])
        try phone.sync(&folder, now: 1)
        try tablet.sync(&folder, now: 2)
        try phone.sync(&folder, now: 3)
        #expect(phone.words == ["おおさか/大阪/地", "くずきー/KuzuKey", "たろう/太郎/人"])
        #expect(tablet.words == phone.words)

        phone.edit(now: 4) { $0.removeAll { $0.word == "大阪" } }
        tablet.edit(now: 5) { entries in
            let index = entries.firstIndex { $0.word == "太郎" }!
            entries[index].isPersonName = false
        }
        try phone.sync(&folder, now: 6)
        try tablet.sync(&folder, now: 7)
        try phone.sync(&folder, now: 8)
        #expect(phone.words == ["くずきー/KuzuKey", "たろう/太郎"])
        #expect(tablet.words == phone.words)

        // そろった後は書かない
        try tablet.sync(&folder, now: 9)
        try #expect(phone.sync(&folder, now: 10).publication == nil)
        try #expect(tablet.sync(&folder, now: 11).publication == nil)
    }

    @Test func readsAndKeepsTheWindowsFormat() throws {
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
        #expect(phone.words == ["かいぎ/会議室A", "やまだ/山田/人"])
        let own = try #require(folder.first { $0.key != "\(windowsID).json" })
        let text = try #require(String(data: own.value, encoding: .utf8))
        #expect(text.contains(#""comment":"3階""#))
        #expect(text.contains(#""pos":"surname""#))
        #expect(text.contains(#""deleted":true"#))

        phone.edit(now: 21) { $0.removeAll { $0.word == "会議室A" } }
        try phone.sync(&folder, now: 22)
        #expect(phone.words == ["やまだ/山田/人"])
    }

    @Test func interruptedSyncKeepsTheOtherDevicesRecords() throws {
        let by = #""by":"0123456789abcdef0123456789abcdef""#
        var folder: [String: Data] = [:]
        var phone = Device(entries: [entry("とうきょう", "東京")])
        try phone.sync(&folder, now: 1)
        let old = phone.record
        let received = [
            #"{"reading":"かいぎ","word":"会議","pos":"noun","comment":"3階","at":10,"seq":0,\#(by)}"#,
            #"{"reading":"りゃく","word":"略語","pos":"short-reading","comment":"略","at":10,"seq":1,\#(by)}"#,
            #"{"reading":"やまだ","word":"山田","pos":"surname","comment":"","at":10,"seq":2,\#(by)}"#,
            #"{"reading":"とうきょう","word":"東京","pos":"place","comment":"都","at":10,"seq":3,\#(by)}"#
        ]
        folder["\(windowsID).json"] = windowsFile(received)
        try phone.sync(&folder, now: 20, publishes: false)
        let expected = try #require(phone.record).state.entries.mapValues(\.comment)

        // 辞書だけを保存して止まっても、コメントと品詞は変わらない
        phone.record = old
        phone.entries.append(entry("あ", "亜"))
        try phone.sync(&folder, now: 30)
        var entries = try #require(phone.record).state.entries
        #expect(entries.removeValue(forKey: SyncKey(reading: "あ", word: "亜", pos: "noun"))?.deleted == false)
        #expect(entries.mapValues(\.comment) == expected)

        // その間にほかの端末で消した単語と品詞は戻さない
        phone.record = old
        folder = ["\(windowsID).json": windowsFile([
            #"{"reading":"かいぎ","word":"会議","pos":"noun","deleted":true,"at":40,"seq":0,\#(by)}"#,
            #"{"reading":"とうきょう","word":"東京","pos":"place","deleted":true,"at":40,"seq":1,\#(by)}"#
        ])]
        try phone.sync(&folder, now: 50)
        #expect(!phone.words.contains("かいぎ/会議"))
        #expect(phone.words.contains("とうきょう/東京"))
    }

    @Test(arguments: [false, true]) func editBeforeResumingKeepsReceivedPartsOfSpeech(renames: Bool) throws {
        var folder: [String: Data] = [:]
        var phone = Device(entries: [entry("とうきょう", "東京")])
        try phone.sync(&folder, now: 1)
        let old = phone.entries
        let by = #""by":"0123456789abcdef0123456789abcdef""#
        folder["\(windowsID).json"] = windowsFile([
            #"{"reading":"とうきょう","word":"東京","pos":"place","comment":"都","at":10,"seq":0,\#(by)}"#
        ])
        try phone.sync(&folder, now: 20)

        // 記録だけを保存して止まった後、次の同期より前に編集する
        phone.entries = old
        let word = renames ? "東亰" : "東京"
        phone.edit(now: 30) {
            $0[0].word = word
            $0[0].isPersonName = true
        }
        let place = try #require(phone.record?.state.entries[SyncKey(reading: "とうきょう", word: word, pos: "place")])
        #expect(!place.deleted)
        #expect(place.comment == "都")
        try phone.sync(&folder, now: 40)
        #expect(phone.words == ["とうきょう/\(word)/人/地"])
    }

    @Test func recordedDeletionSurvivesAnUnsavedDictionary() throws {
        var folder: [String: Data] = [:]
        var phone = Device(entries: [entry("あ", "亜"), entry("い", "井")])
        try phone.sync(&folder, now: 1)
        let old = phone.entries
        phone.edit(now: 2) { $0.removeAll { $0.word == "亜" } }
        phone.entries = old
        try phone.sync(&folder, now: 3)
        #expect(phone.words == ["い/井"])

        // 消した単語を登録し直したときは残る
        phone.edit(now: 4) { $0.append(entry("あ", "亜")) }
        try phone.sync(&folder, now: 5)
        #expect(phone.words == ["あ/亜", "い/井"])
    }

    @Test func repeatedUnpublishedEditsKeepTheDeviceName() throws {
        var folder: [String: Data] = [:]
        var phone = Device(entries: [entry("あ", "亜")])
        try phone.sync(&folder, now: 1)
        let name = folder.keys.first
        for index in 0 ..< 300 {
            phone.edit(now: UInt64(index + 2)) { $0 = [entry("あ", "亜"), entry("い", "語\(index)")] }
            try phone.sync(&folder, now: UInt64(index + 2), publishes: false)
        }
        try phone.sync(&folder, now: 400)
        #expect(folder.count == 1)
        #expect(folder.keys.first == name)
    }

    @Test func keepsWordsThatCannotBeShared() throws {
        var folder: [String: Data] = [:]
        let local = [entry("いま", "", literal: "<date format=\"HH:mm\">"), entry("ios", "iOS"), entry("ながい", String(repeating: "長", count: 101))]
        var phone = Device(entries: local + [entry("ぐぐる", "ググる", verb: true)])
        try phone.sync(&folder, now: 1)
        #expect(DictionarySyncRecord.unsharedCount(in: phone.entries) == 3)
        #expect(Array(phone.entries.prefix(3)) == local)
        #expect(phone.words.contains("ぐぐる/ググる/動"))
        var tablet = Device()
        try tablet.sync(&folder, now: 2)
        #expect(tablet.words == ["ぐぐる/ググる"])
    }

    @Test func missingWordsAreNotTreatedAsDeleted() throws {
        var folder: [String: Data] = [:]
        var phone = Device(entries: [entry("くずきー", "KuzuKey")])
        try phone.sync(&folder, now: 1)
        phone.entries = []
        try phone.sync(&folder, now: 2)
        #expect(phone.words == ["くずきー/KuzuKey"])
    }

    @Test func deletionSurvivesALostRecord() throws {
        var folder: [String: Data] = [:]
        var phone = Device(entries: [entry("あ", "亜"), entry("い", "井")])
        var tablet = Device()
        try phone.sync(&folder, now: 1)
        try tablet.sync(&folder, now: 2)
        phone.edit(now: 3) { $0.removeAll { $0.word == "亜" } }
        try phone.sync(&folder, now: 4)
        try #expect(DictionarySyncRecord.load(from: Data("壊れた記録".utf8)) == nil)
        phone.record = nil
        try phone.sync(&folder, now: 5)
        try tablet.sync(&folder, now: 6)
        #expect(phone.words == ["い/井"])
        #expect(tablet.words == ["い/井"])

        // 記録が壊れた後に、ほかの端末で消した単語も戻さない
        tablet.edit(now: 7) { $0.removeAll() }
        try tablet.sync(&folder, now: 8)
        phone.record = nil
        phone.isRecordDamaged = true
        phone.entries.append(entry("う", "宇"))
        try phone.sync(&folder, now: 9)
        try tablet.sync(&folder, now: 10)
        #expect(phone.words == ["う/宇"])
        #expect(tablet.words == ["う/宇"])
    }

    @Test func renamingKeepsThePartOfSpeechAndComment() throws {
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
        let state = try #require(phone.record).state
        #expect(state.entries[SyncKey(reading: "かいぎ", word: "会議室B", pos: "short-reading")]?.comment == "3階")
        #expect(state.entries[SyncKey(reading: "やまた", word: "山田", pos: "surname")]?.comment == "同僚")
        #expect(state.entries.count { !$0.value.deleted } == 2)

        // 種類を変えて直したときは、合わない品詞だけを付け替え、コメントは残す
        phone.edit(now: 23) { entries in
            let index = entries.firstIndex { $0.ruby == "やまた" }!
            entries[index].word = "山多"
            entries[index].isPersonName = false
        }
        let changed = try #require(phone.record).state
        #expect(changed.livePartsOfSpeech[SyncKey(reading: "やまた", word: "山多")] == ["noun"])
        #expect(changed.entries[SyncKey(reading: "やまた", word: "山多", pos: "noun")]?.comment == "同僚")
    }

    @Test func wordsLikeTemplatesStayOnTheOtherDevice() throws {
        var folder = ["\(windowsID).json": windowsFile([
            #"{"reading":"さい","word":"<random type=\"int\" value=\"5\">","pos":"noun","comment":"","at":10,"seq":0,"by":"0123456789abcdef0123456789abcdef"}"#
        ])]
        var phone = Device(entries: [entry("あ", "亜")])
        try phone.sync(&folder, now: 20)
        phone.edit(now: 21) { $0.append(entry("い", "井")) }
        try phone.sync(&folder, now: 22)
        #expect(phone.words == ["あ/亜", "い/井"])
        // 消したことにはせず、ほかの端末へ渡す
        #expect(phone.record?.state.entries.values.filter(\.deleted).count == 0)
        #expect(phone.record?.state.entries.count == 3)
    }

    @Test func limitsWordsWithTheSameReading() throws {
        let lines = (0..<1_100).map { #"{"reading":"あ","word":"語\#($0)","pos":"noun","at":10,"seq":\#($0),"by":"0123456789abcdef0123456789abcdef"}"# }
        var folder = ["\(windowsID).json": windowsFile(lines)]
        var phone = Device()
        try phone.sync(&folder, now: 20)
        #expect(phone.entries.count == 1_000)
        try phone.sync(&folder, now: 21)
        #expect(phone.entries.count == 1_000)
        #expect(phone.record?.state.entries.values.filter(\.deleted).count == 0)
    }

    @Test func brokenTimestampsDoNotStopThisDevice() throws {
        var folder = ["\(windowsID).json": windowsFile([
            #"{"reading":"あ","word":"亜","pos":"noun","at":9007199254740992,"seq":2147483647,"by":"0123456789abcdef0123456789abcdef"}"#
        ])]
        var phone = Device()
        try phone.sync(&folder, now: 20)
        phone.edit(now: 21) { $0.append(entry("い", "井")) }
        try phone.sync(&folder, now: 22)
        #expect(phone.words == ["あ/亜", "い/井"])
        try #expect(phone.sync(&folder, now: 23).publication == nil)
        #expect(folder.count == 2)

        phone.edit(now: 24) { $0.removeAll() }
        try phone.sync(&folder, now: 25)
        #expect(phone.words == ["あ/亜"]) // 刻印が上限なので、上書きできない
        folder["\(windowsID).json"] = windowsFile([
            #"{"reading":"う","word":"宇","pos":"noun","at":9007199254740000,"seq":3,"by":"0123456789abcdef0123456789abcdef"}"#
        ])
        try phone.sync(&folder, now: 26)
        phone.edit(now: 27) { $0.removeAll { $0.word == "宇" } }
        try phone.sync(&folder, now: 28)
        #expect(phone.words == ["あ/亜"])

        var clock = SyncClock(at: 5, seq: SyncClock.maxSeq)
        #expect(clock.next(now: 1, by: "").at == 6)
    }

    @Test func detectsTemplatesTheConverterCannotExpand() {
        for word in ["亜", "<", "<random type=\"int\" value=\"1,6\">", "<random type=\"string\" value=\"大吉,凶\">", "<random type=\"int\" value=\"a,b\">", "<date format=\"y\" type=\"western\" language=\"ja_JP\" delta=\"1000000000000000\" deltaunit=\"1\">", "今日は<date format=\"HH:mm\" type=\"western\" language=\"ja_JP\" delta=\"0\" deltaunit=\"1\">"] {
            #expect(TemplateLiteralStorage.canExpand(word), Comment(rawValue: word))
            _ = Candidate.parseTemplate(word)
        }
        for word in [
            "<random type=\"int\" value=\"5\">", "<random type=\"int\" value=\"6,1\">", "<random type=\"x\" value=\"1\">", "<random type=\"double\" value=\"a,b\">",
            "<date format=\"y\" type=\"x\" language=\"ja_JP\" delta=\"0\" deltaunit=\"1\">", "<date format=\"y\" type=\"western\" language=\"fr\" delta=\"0\" deltaunit=\"1\">",
            "<date format=\"y\" type=\"western\" language=\"ja_JP\" delta=\"9223372036854775807\" deltaunit=\"2\">"
        ] {
            #expect(!TemplateLiteralStorage.canExpand(word), Comment(rawValue: word))
        }
    }

    @Test func restoredDeviceTakesANewName() throws {
        var folder: [String: Data] = [:]
        var phone = Device(entries: [entry("あ", "亜")])
        try phone.sync(&folder, now: 1)
        var restored = phone
        phone.edit(now: 2) { $0.append(entry("い", "井")) }
        try phone.sync(&folder, now: 3)
        restored.edit(now: 4) { $0.append(entry("う", "宇")) }
        try restored.sync(&folder, now: 5)
        #expect(folder.count == 2)
        try phone.sync(&folder, now: 6)
        #expect(phone.words == ["あ/亜", "い/井", "う/宇"])
        #expect(restored.words == phone.words)
        #expect(folder.count == 2)
    }

    @Test func interruptedPublicationIsNotAnotherDevice() throws {
        var folder: [String: Data] = [:]
        var phone = Device(entries: [entry("あ", "亜")])
        try phone.sync(&folder, now: 1)
        phone.edit(now: 2) { $0.append(entry("い", "井")) }
        try phone.sync(&folder, now: 3, publishes: false)
        try phone.sync(&folder, now: 4)
        #expect(folder.count == 1)
        try #expect(phone.sync(&folder, now: 5).publication == nil)
    }

    @Test func unreadableAndNewerFiles() throws {
        let unread = DictionarySyncFile(name: "\(windowsID).json", content: .unread)
        let newer = DictionarySyncFile(name: "\(windowsID).json", data: windowsFile([], version: 2))
        func merge(_ record: DictionarySyncRecord?, _ file: DictionarySyncFile) throws -> DictionarySyncResult {
            try DictionarySyncRecord.merge(record: record, files: [file], entries: [entry("あ", "亜")], computer: "", appVersion: "", now: 1) { 0 }
        }
        #expect(throws: (any Error).self) { try merge(nil, unread) }
        let result = try merge(nil, newer)
        #expect(result.hasNewerVersion)
        #expect(result.entries.count == 1)
        try #expect(merge(result.record, unread).hasUnreadFile)
        #expect(throws: (any Error).self) {
            try DictionarySyncRecord.load(from: Data(#"{"format":"kuzukey-user-dictionary-sync-state","version":2}"#.utf8))
        }
    }

    @Test func canonicallyEquivalentWordsStayDifferent() {
        let composed = SyncKey(reading: "が", word: "が")
        let decomposed = SyncKey(reading: "が", word: "か\u{3099}")
        #expect(composed != decomposed)
        #expect((composed < decomposed) != (decomposed < composed))
    }

    @Test func folderRoundTrip() async throws {
        let base = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: base, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: base) }
        let folder = DictionarySyncFolder(bookmark: try DictionarySyncFolder.bookmark(for: base))
        let empty = try await folder.load()
        #expect(empty.files.isEmpty)
        try await folder.publish(name: "\(windowsID).json", data: windowsFile([]))
        try FileManager.default.createDirectory(at: base.appendingPathComponent("KuzuKey/UserDictionary/folder.json"), withIntermediateDirectories: true)
        let expected = base.appendingPathComponent("KuzuKey/UserDictionary/\(windowsID).json")
        #expect(FileManager.default.fileExists(atPath: expected.path))
        try Data().write(to: expected.deletingLastPathComponent().appendingPathComponent("~temporary.json"))
        let loaded = try await folder.load()
        #expect(loaded.files.map(\.name) == ["\(windowsID).json"])
        #expect(DictionarySyncFolder.directory(for: base.appendingPathComponent("KuzuKey")) { _ in true }.lastPathComponent == "UserDictionary")
        #expect(DictionarySyncFolder.directory(for: base.appendingPathComponent("KuzuKey")) { _ in true }.path == expected.deletingLastPathComponent().path)
        #expect(DictionarySyncFolder.directory(for: expected.deletingLastPathComponent()) { _ in false }.path == expected.deletingLastPathComponent().path)
        try FileManager.default.removeItem(at: base)
        do {
            _ = try await folder.load()
            Issue.record("消えたフォルダーは開けない")
        } catch DictionarySyncFolder.Failure.missing {}
    }

    @Test func cloudPlaceholderNames() {
        #expect(DictionarySyncFolder.deviceFileName(for: ".\(windowsID).json.icloud") == "\(windowsID).json")
        #expect(DictionarySyncFolder.deviceFileName(for: "\(windowsID) (1).json") == "\(windowsID) (1).json")
        #expect(DictionarySyncFolder.deviceFileName(for: "~\(windowsID).json.tmp") == nil)
        #expect(DictionarySyncFolder.deviceFileName(for: ".DS_Store") == nil)
    }
}
