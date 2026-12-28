import AzooKeyUtils
import XCTest

final class LearningMemoryStorageTests: XCTestCase {
    private func makeDirectory(files: [String]) throws -> URL {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        for file in files {
            try Data("a".utf8).write(to: directory.appendingPathComponent(file))
        }
        addTeardownBlock {
            try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: directory.path)
            try FileManager.default.removeItem(at: directory)
        }
        return directory
    }

    func test_removesOnlyLearningFiles() throws {
        let directory = try makeDirectory(files: ["memory.louds", "memory.loudschars2", "memory0.loudstxt3", "memory.memorymetadata.2", ".pause", "chosenWords.json", "Preferences.plist"])
        XCTAssertTrue(LearningMemoryStorage.removeAll(in: directory))
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: directory.path), ["Preferences.plist"])
    }

    func test_reportsFailureWhenFilesRemain() throws {
        let directory = try makeDirectory(files: ["memory.louds"])
        try FileManager.default.setAttributes([.posixPermissions: 0o555], ofItemAtPath: directory.path)
        XCTAssertFalse(LearningMemoryStorage.removeAll(in: directory))

        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: directory.path)
        XCTAssertTrue(LearningMemoryStorage.removeAll(in: directory))
        XCTAssertFalse(LearningMemoryStorage.removeAll(in: directory.appendingPathComponent("missing")))
    }
}
