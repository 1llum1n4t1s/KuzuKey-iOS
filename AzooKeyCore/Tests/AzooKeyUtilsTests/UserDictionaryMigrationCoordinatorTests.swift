@testable import AzooKeyUtils
import Foundation
import KanaKanjiConverterModule
import Testing

private final class FakeStore: KeyValueBoolDataStore {
    var dataStore: [String: Data] = [:]
    var boolStore: [String: Bool] = [:]
    func data(forKey key: String) -> Data? {
        dataStore[key]
    }
    func set(_ data: Data, forKey key: String) {
        dataStore[key] = data
    }
    func bool(forKey key: String) -> Bool {
        boolStore[key] ?? false
    }
    func set(_ value: Bool, forKey key: String) {
        boolStore[key] = value
    }
}

struct UserDictionaryMigrationCoordinatorTests {
    func makeEntry(id: Int, word: String) -> UserDictionaryEntryCore {
        .init(ruby: "てんぷれ", word: word, isVerb: false, isPersonName: false, isPlaceName: false, id: id, isTemplateMode: false, formatLiteral: nil)
    }

    @MainActor
    @Test func backup_created_once_and_not_overwritten() {
        let store = FakeStore()
        let flagKey = "flag"
        let backupKey = "backup"
        let rawV1 = Data("v1".utf8)
        let templates: [TemplateData] = []
        let entries: [UserDictionaryEntryCore] = []

        // First run: creates backup and sets flag
        let r1 = UserDictionaryMigrationCoordinator.runIfNeeded(store: store, flagKey: flagKey, backupKey: backupKey, currentRawData: rawV1, currentEntries: entries, templates: templates)
        #expect(!r1.didMigrate)
        #expect(store.data(forKey: backupKey) == rawV1)
        #expect(store.bool(forKey: flagKey))

        // Reset only flag, change raw to v2
        store.set(false, forKey: flagKey)
        let rawV2 = Data("v2".utf8)
        let r2 = UserDictionaryMigrationCoordinator.runIfNeeded(store: store, flagKey: flagKey, backupKey: backupKey, currentRawData: rawV2, currentEntries: entries, templates: templates)
        #expect(!r2.didMigrate)
        // backup must remain v1
        #expect(store.data(forKey: backupKey) == rawV1)
        #expect(store.bool(forKey: flagKey))
    }
}
