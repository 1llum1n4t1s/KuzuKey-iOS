import AzooKeyUtils
import Foundation
import XCTest

final class DictionaryBuildRecordTests: XCTestCase {
    private struct ExportError: Error {}

    /// 前に書き出せた辞書があっても、書き出しに失敗したら次の起動で作り直すこと
    func test_failedBuildIsRepeated() throws {
        let userDefaults = try XCTUnwrap(UserDefaults(suiteName: "DictionaryBuildRecordTests.\(UUID().uuidString)"))
        XCTAssertTrue(DictionaryBuildRecord.needsBuild(source: "a", userDefaults: userDefaults))

        DictionaryBuildRecord.build(source: "a", userDefaults: userDefaults) {}
        XCTAssertFalse(DictionaryBuildRecord.needsBuild(source: "a", userDefaults: userDefaults))
        XCTAssertTrue(DictionaryBuildRecord.needsBuild(source: "b", userDefaults: userDefaults))

        XCTAssertThrowsError(try DictionaryBuildRecord.build(source: "a", userDefaults: userDefaults) { throw ExportError() })
        XCTAssertTrue(DictionaryBuildRecord.needsBuild(source: "a", userDefaults: userDefaults))
    }
}
