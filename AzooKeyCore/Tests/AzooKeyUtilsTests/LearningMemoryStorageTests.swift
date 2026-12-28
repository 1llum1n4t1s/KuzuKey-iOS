import AzooKeyUtils
import Foundation
import Testing

struct LearningMemoryStorageTests {
    private let directories = TemporaryDirectories()

    private func makeDirectory(files: [String]) throws -> URL {
        let directory = try directories.make()
        for file in files {
            try Data("a".utf8).write(to: directory.appendingPathComponent(file))
        }
        return directory
    }

    @Test func removesOnlyLearningFiles() throws {
        let directory = try makeDirectory(files: ["memory.louds", "memory.loudschars2", "memory0.loudstxt3", "memory.memorymetadata.2", ".pause", "chosenWords.json", "Preferences.plist"])
        #expect(LearningMemoryStorage.removeAll(in: directory))
        try #expect(FileManager.default.contentsOfDirectory(atPath: directory.path) == ["Preferences.plist"])
    }

    @Test func reportsFailureWhenFilesRemain() throws {
        let directory = try makeDirectory(files: ["memory.louds"])
        try FileManager.default.setAttributes([.posixPermissions: 0o555], ofItemAtPath: directory.path)
        #expect(!LearningMemoryStorage.removeAll(in: directory))

        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: directory.path)
        #expect(LearningMemoryStorage.removeAll(in: directory))
        #expect(!LearningMemoryStorage.removeAll(in: directory.appendingPathComponent("missing")))
    }
}
