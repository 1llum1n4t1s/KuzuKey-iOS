import AzooKeyUtils
import Foundation
import Testing

struct DictionaryBuildRecordTests {
    private struct ExportError: Error {}

    @Test func failedBuildIsRepeated() throws {
        let userDefaults = try #require(UserDefaults(suiteName: "DictionaryBuildRecordTests.\(UUID().uuidString)"))
        #expect(DictionaryBuildRecord.needsBuild(source: "a", userDefaults: userDefaults))

        DictionaryBuildRecord.build(source: "a", userDefaults: userDefaults) {}
        #expect(!DictionaryBuildRecord.needsBuild(source: "a", userDefaults: userDefaults))
        #expect(DictionaryBuildRecord.needsBuild(source: "b", userDefaults: userDefaults))

        #expect(throws: ExportError.self) {
            try DictionaryBuildRecord.build(source: "a", userDefaults: userDefaults) { throw ExportError() }
        }
        #expect(DictionaryBuildRecord.needsBuild(source: "a", userDefaults: userDefaults))
    }
}
