import Foundation
@testable import KeyboardViews
import Testing

@MainActor
struct ClipboardHistoryManagerTests {
    private struct Config: ClipboardHistoryManagerConfiguration {
        var enabled = true
        var saveDirectory: URL?
        var maxCount = 50
    }

    private final class Pasteboard: ClipboardPasteboard {
        var changeCount = 1
        var strings: [String]? = ["コピー"]
        var hasStrings: Bool { strings?.isEmpty == false }
    }

    private func withStorage(_ body: (_ directory: URL, _ userDefaults: UserDefaults) throws -> Void) throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let suiteName = "ClipboardHistoryManagerTests.\(UUID().uuidString)"
        let hadFullAccess = SemiStaticStates.shared.hasFullAccess
        SemiStaticStates.shared.setHasFullAccess(true)
        defer {
            SemiStaticStates.shared.setHasFullAccess(hadFullAccess)
            UserDefaults.standard.removePersistentDomain(forName: suiteName)
            try? FileManager.default.removeItem(at: directory)
        }
        try body(directory, try #require(UserDefaults(suiteName: suiteName)))
    }

    @Test func deletedItemIsNotRegisteredAgainAfterRestartUntilCopiedAgain() throws {
        try withStorage { directory, userDefaults in
            let config = Config(saveDirectory: directory)
            let pasteboard = Pasteboard()
            func makeManager() -> ClipboardHistoryManager {
                ClipboardHistoryManager(config: config, userDefaults: userDefaults, pasteboard: pasteboard)
            }

            var manager = makeManager()
            manager.checkUpdate()
            #expect(manager.items.count == 1)
            manager.items = []
            manager.save()

            var restarted = makeManager()
            restarted.checkUpdate()
            #expect(restarted.items.isEmpty)

            pasteboard.changeCount += 1
            restarted.checkUpdate()
            #expect(restarted.items.map(\.content) == [.text("コピー")])
        }
    }

    @Test func editedItemsAreSavedWithoutClosingTheKeyboard() throws {
        try withStorage { directory, userDefaults in
            let config = Config(saveDirectory: directory)
            let pasteboard = Pasteboard()
            var manager = ClipboardHistoryManager(config: config, userDefaults: userDefaults, pasteboard: pasteboard)
            manager.checkUpdate()
            manager.save()
            manager.replaceItems([])

            var restarted = ClipboardHistoryManager(config: config, userDefaults: userDefaults, pasteboard: pasteboard)
            restarted.checkUpdate()
            #expect(restarted.items.isEmpty)
        }
    }

    @Test func oldestItemIsDroppedAfterUnpinning() throws {
        try withStorage { directory, userDefaults in
            let config = Config(saveDirectory: directory, maxCount: 2)
            var manager = ClipboardHistoryManager(config: config, userDefaults: userDefaults, pasteboard: Pasteboard())
            manager.replaceItems([
                .init(content: .text("古い"), createdData: Date(timeIntervalSince1970: 1)),
                .init(content: .text("新しい"), createdData: Date(timeIntervalSince1970: 2)),
            ])
            manager.checkUpdate()
            #expect(manager.items.map(\.content) == [.text("コピー"), .text("新しい")])
        }
    }

    @Test func pinnedItemIsKeptWhenANewCopyExceedsTheLimit() throws {
        try withStorage { directory, userDefaults in
            let pinned = ClipboardHistoryItem(content: .text("ピン留め"), createdData: Date(timeIntervalSince1970: 1), pinnedDate: Date(timeIntervalSince1970: 3))
            let recent = ClipboardHistoryItem(content: .text("新しい"), createdData: Date(timeIntervalSince1970: 2))
            let config = Config(saveDirectory: directory, maxCount: 2)
            try ClipboardHistoryManager.save([recent, pinned], config: config)
            var manager = ClipboardHistoryManager(config: config, userDefaults: userDefaults, pasteboard: Pasteboard())
            manager.reload()
            manager.checkUpdate()
            #expect(manager.items.map(\.content) == [.text("ピン留め"), .text("コピー")])
        }
    }

    @Test func veryLongCopyIsNotKept() throws {
        try withStorage { directory, userDefaults in
            let pasteboard = Pasteboard()
            var manager = ClipboardHistoryManager(config: Config(saveDirectory: directory), userDefaults: userDefaults, pasteboard: pasteboard)
            let longest = String(repeating: "a", count: ClipboardHistoryManager.maxTextLength)
            pasteboard.strings = [longest + "a"]
            manager.checkUpdate()
            #expect(manager.items.isEmpty)

            pasteboard.changeCount += 1
            pasteboard.strings = [longest]
            manager.checkUpdate()
            #expect(manager.items.map(\.content) == [.text(longest)])
        }
    }

    @Test func copyIsReadAgainWhenItCouldNotBeSaved() throws {
        try withStorage { directory, userDefaults in
            let config = Config(saveDirectory: directory)
            let pasteboard = Pasteboard()
            var manager = ClipboardHistoryManager(config: config, userDefaults: userDefaults, pasteboard: pasteboard)
            manager.checkUpdate()
            SemiStaticStates.shared.setHasFullAccess(false)
            manager.save()
            SemiStaticStates.shared.setHasFullAccess(true)

            manager.reload()
            manager.checkUpdate()
            manager.save()

            try #expect(ClipboardHistoryManager.load(config: config).map(\.content) == [.text("コピー")])
        }
    }

    @Test func itemDeletedInAnotherProcessIsNotReadAgain() throws {
        try withStorage { directory, userDefaults in
            let config = Config(saveDirectory: directory)
            let pasteboard = Pasteboard()
            var app = ClipboardHistoryManager(config: config, userDefaults: userDefaults, pasteboard: pasteboard)
            var keyboard = ClipboardHistoryManager(config: config, userDefaults: userDefaults, pasteboard: pasteboard)
            app.checkUpdate()
            app.items = []
            app.save()

            keyboard.reload()
            keyboard.checkUpdate()

            #expect(keyboard.items.isEmpty)
        }
    }

    @Test func removedHistoryIsNotWrittenBack() throws {
        try withStorage { directory, userDefaults in
            let config = Config(saveDirectory: directory)
            let pasteboard = Pasteboard()
            var keyboard = ClipboardHistoryManager(config: config, userDefaults: userDefaults, pasteboard: pasteboard)
            keyboard.checkUpdate()
            keyboard.save()

            ClipboardHistoryManager.removeStoredHistory(config: config)
            keyboard.save()
            #expect(keyboard.items.isEmpty)
            try #expect(ClipboardHistoryManager.load(config: config).isEmpty)

            pasteboard.changeCount += 1
            keyboard.checkUpdate()
            keyboard.save()
            try #expect(ClipboardHistoryManager.load(config: config).map(\.content) == [.text("コピー")])
        }
    }

    @Test func turningOffClearsTheItemsInMemory() throws {
        try withStorage { directory, userDefaults in
            var manager = ClipboardHistoryManager(config: Config(saveDirectory: directory), userDefaults: userDefaults, pasteboard: Pasteboard())
            manager.checkUpdate()
            manager.config = Config(enabled: false, saveDirectory: manager.config.saveDirectory)
            manager.reload()
            #expect(manager.items.isEmpty)
        }
    }

    @Test func unreadableItemsDoNotDiscardTheRest() throws {
        try withStorage { directory, _ in
            let valid = try JSONEncoder().encode(ClipboardHistoryItem(content: .text("残る"), createdData: Date()))
            let json = "[{\"unknown\":1}," + String(decoding: valid, as: UTF8.self) + ",null]"
            try Data(json.utf8).write(to: directory.appendingPathComponent("clipboard_history.json"))

            try #expect(ClipboardHistoryManager.load(config: Config(saveDirectory: directory)).map(\.content) == [.text("残る")])
        }
    }

    @Test func brokenHistoryFileIsRebuilt() throws {
        try withStorage { directory, userDefaults in
            let file = directory.appendingPathComponent("clipboard_history.json")
            try Data("[{".utf8).write(to: file)

            var manager = ClipboardHistoryManager(config: Config(saveDirectory: directory), userDefaults: userDefaults, pasteboard: Pasteboard())
            manager.checkUpdate()
            manager.save()

            let saved = try JSONDecoder().decode([ClipboardHistoryItem].self, from: Data(contentsOf: file))
            #expect(saved.map(\.content) == [.text("コピー")])
        }
    }
}
