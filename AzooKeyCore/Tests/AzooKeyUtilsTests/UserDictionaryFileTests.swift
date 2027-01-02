@testable import AzooKeyUtils
import Foundation
import Testing

struct UserDictionaryFileTests {
    private let directories = TemporaryDirectories()

    private func withUserDefaults(_ body: (UserDefaults) throws -> Void) throws {
        let suiteName = "UserDictionaryFileTests.\(UUID().uuidString)"
        let userDefaults = try #require(UserDefaults(suiteName: suiteName))
        defer { userDefaults.removePersistentDomain(forName: suiteName) }
        try body(userDefaults)
    }

    @Test func dictionarySavedByAnOlderVersionMovesToTheFile() throws {
        let directory = try directories.make()
        try withUserDefaults { userDefaults in
            let file = UserDictionaryFile(directory: directory, userDefaults: userDefaults)
            try #expect(file.load() == nil)
            userDefaults.set(Data("old".utf8), forKey: "user_dict")
            try #expect(file.load() == Data("old".utf8))
            #expect(userDefaults.data(forKey: "user_dict") == nil)
            try #expect(file.load() == Data("old".utf8))

            let large = Data(repeating: 65, count: 5_000_000)
            try file.save(large)
            try #expect(UserDictionaryFile(directory: directory, userDefaults: userDefaults).load() == large)
        }
    }

    @Test func failedSaveKeepsTheOlderDictionary() throws {
        let directory = try directories.make()
        try FileManager.default.setAttributes([.posixPermissions: 0o555], ofItemAtPath: directory.path)
        try withUserDefaults { userDefaults in
            userDefaults.set(Data("old".utf8), forKey: "user_dict")
            let file = UserDictionaryFile(directory: directory, userDefaults: userDefaults)
            #expect(throws: (any Error).self) { try file.save(Data("new".utf8)) }
            try #expect(file.load() == Data("old".utf8))
        }
    }

    @Test func unreadableFileIsNotTreatedAsMissing() throws {
        let directory = try directories.make()
        try FileManager.default.createDirectory(at: directory.appendingPathComponent("user_dictionary.json"), withIntermediateDirectories: true)
        try withUserDefaults { userDefaults in
            userDefaults.set(Data("old".utf8), forKey: "user_dict")
            let file = UserDictionaryFile(directory: directory, userDefaults: userDefaults)
            #expect(throws: (any Error).self) { _ = try file.load() }
        }
    }
}
