@testable import KeyboardViews
import XCTest

@MainActor
final class ClipboardHistoryManagerTests: XCTestCase {
    private struct Config: ClipboardHistoryManagerConfiguration {
        var enabled: Bool { true }
        var saveDirectory: URL?
        var maxCount: Int { 50 }
    }

    private final class Pasteboard: ClipboardPasteboard {
        var changeCount = 1
        var strings: [String]? = ["コピー"]
        var hasStrings: Bool { strings?.isEmpty == false }
    }

    /// 保存にはフルアクセスが要る。
    private func makeDirectory() throws -> URL {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let hadFullAccess = SemiStaticStates.shared.hasFullAccess
        SemiStaticStates.shared.setHasFullAccess(true)
        addTeardownBlock {
            SemiStaticStates.shared.setHasFullAccess(hadFullAccess)
            try FileManager.default.removeItem(at: directory)
        }
        return directory
    }

    private func makeUserDefaults() -> UserDefaults {
        let suiteName = "ClipboardHistoryManagerTests.\(UUID().uuidString)"
        addTeardownBlock {
            UserDefaults.standard.removePersistentDomain(forName: suiteName)
        }
        return UserDefaults(suiteName: suiteName)!
    }

    func test_deletedItemIsNotRegisteredAgainAfterRestartUntilCopiedAgain() throws {
        let config = Config(saveDirectory: try makeDirectory())
        let userDefaults = makeUserDefaults()
        let pasteboard = Pasteboard()
        func makeManager() -> ClipboardHistoryManager {
            ClipboardHistoryManager(config: config, userDefaults: userDefaults, pasteboard: pasteboard)
        }

        var manager = makeManager()
        manager.checkUpdate()
        XCTAssertEqual(manager.items.count, 1)
        manager.items = []
        manager.save()

        var restarted = makeManager()
        restarted.checkUpdate()
        XCTAssertTrue(restarted.items.isEmpty)

        pasteboard.changeCount += 1
        restarted.checkUpdate()
        XCTAssertEqual(restarted.items.map(\.content), [.text("コピー")])
    }

    func test_copyIsReadAgainWhenItCouldNotBeSaved() throws {
        let config = Config(saveDirectory: try makeDirectory())
        let pasteboard = Pasteboard()
        var manager = ClipboardHistoryManager(config: config, userDefaults: makeUserDefaults(), pasteboard: pasteboard)
        manager.checkUpdate()
        SemiStaticStates.shared.setHasFullAccess(false)
        manager.save()
        SemiStaticStates.shared.setHasFullAccess(true)

        manager.reload()
        manager.checkUpdate()
        manager.save()

        XCTAssertEqual(try ClipboardHistoryManager.load(config: config).map(\.content), [.text("コピー")])
    }

    func test_itemDeletedInAnotherProcessIsNotReadAgain() throws {
        let config = Config(saveDirectory: try makeDirectory())
        let userDefaults = makeUserDefaults()
        let pasteboard = Pasteboard()
        var app = ClipboardHistoryManager(config: config, userDefaults: userDefaults, pasteboard: pasteboard)
        var keyboard = ClipboardHistoryManager(config: config, userDefaults: userDefaults, pasteboard: pasteboard)
        app.checkUpdate()
        app.items = []
        app.save()

        keyboard.reload()
        keyboard.checkUpdate()

        XCTAssertTrue(keyboard.items.isEmpty)
    }

    func test_unreadableItemsDoNotDiscardTheRest() throws {
        let directory = try makeDirectory()
        let valid = try JSONEncoder().encode(ClipboardHistoryItem(content: .text("残る"), createdData: Date()))
        let json = "[{\"unknown\":1}," + String(decoding: valid, as: UTF8.self) + ",null]"
        try Data(json.utf8).write(to: directory.appendingPathComponent("clipboard_history.json"))

        XCTAssertEqual(try ClipboardHistoryManager.load(config: Config(saveDirectory: directory)).map(\.content), [.text("残る")])
    }

    func test_brokenHistoryFileIsRebuilt() throws {
        let directory = try makeDirectory()
        let file = directory.appendingPathComponent("clipboard_history.json")
        try Data("[{".utf8).write(to: file)

        var manager = ClipboardHistoryManager(config: Config(saveDirectory: directory), userDefaults: makeUserDefaults(), pasteboard: Pasteboard())
        manager.checkUpdate()
        manager.save()

        let saved = try JSONDecoder().decode([ClipboardHistoryItem].self, from: Data(contentsOf: file))
        XCTAssertEqual(saved.map(\.content), [.text("コピー")])
    }
}
