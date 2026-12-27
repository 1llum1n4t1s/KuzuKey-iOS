@testable import AzooKeyUtils
import KeyboardViews
import XCTest

@MainActor
final class LayeredSettingsTests: XCTestCase {
    private final class Access {
        var isFull = false
    }

    private let access = Access()
    private let shared = UserDefaults(suiteName: "LayeredSettingsTests.shared.\(UUID().uuidString)")!
    private let local = UserDefaults(suiteName: "LayeredSettingsTests.local.\(UUID().uuidString)")!

    func test_failedSharedWriteKeepsTheLocalValue() {
        let settings = makeSettings()
        settings.store([1, 1], over: [0, 0], forKey: "selection") {}
        access.isFull = true

        XCTAssertThrowsError(try settings.store([2, 2], over: [0, 0], forKey: "selection") { throw CocoaError(.fileWriteOutOfSpace) })

        access.isFull = false
        XCTAssertEqual(settings.resolve([0, 0], forKey: "selection") as? [Int], [1, 1])
    }

    private func makeSettings() -> LayeredSettings {
        let access = access
        return LayeredSettings(shared: shared, local: local, canWriteShared: { access.isFull })
    }

    func test_changeWithoutFullAccessStaysInTheKeyboard() {
        let settings = makeSettings()
        settings.set(true, forKey: "a")
        XCTAssertEqual(settings.object(forKey: "a") as? Bool, true)
        XCTAssertNil(shared.object(forKey: "a"))
    }

    func test_layoutChoiceIsNeededUntilALayoutIsSaved() {
        let settings = makeSettings()
        XCTAssertTrue(AzooKeySettingProvider.needsLayoutChoice(in: settings))
        // 既定と同じ配列を選んだときも、フルアクセスがないときも、もう聞かない
        settings.set(JapaneseKeyboardLayout.defaultValue.saveValue, forKey: JapaneseKeyboardLayout.key)
        XCTAssertFalse(AzooKeySettingProvider.needsLayoutChoice(in: settings))
        XCTAssertNil(shared.object(forKey: JapaneseKeyboardLayout.key))
    }

    func test_layoutChoiceIsNotNeededAfterChoosingInTheApp() {
        shared.set(LanguageLayout.qwerty.saveValue, forKey: EnglishKeyboardLayout.key)
        XCTAssertFalse(AzooKeySettingProvider.needsLayoutChoice(in: makeSettings()))
    }

    func test_laterChangeInTheAppWins() {
        let settings = makeSettings()
        shared.set(false, forKey: "a")
        settings.set(true, forKey: "a")
        shared.set("changed", forKey: "a")
        XCTAssertEqual(settings.object(forKey: "a") as? String, "changed")
        // 捨てた控えは、共有の値が元に戻っても復活しない
        shared.set(false, forKey: "a")
        XCTAssertEqual(settings.object(forKey: "a") as? Bool, false)
    }

    func test_changingAndRevertingInTheAppDiscardsTheKeyboardValue() {
        let app = LayeredSettings(shared: shared, local: nil, canWriteShared: { true })
        let settings = makeSettings()
        app.set(false, forKey: "a")
        settings.set(true, forKey: "a")
        app.set(true, forKey: "a")
        app.set(false, forKey: "a")
        XCTAssertEqual(settings.object(forKey: "a") as? Bool, false)
    }

    func test_reloadingASettingInTheAppDoesNotWriteIt() {
        enum Key: KeyboardSettingKey {
            static let defaultValue = false
            static let title: LocalizedStringResource = ""
            static let explanation: LocalizedStringResource = ""
            @MainActor static var writeCount = 0
            @MainActor static var value: Bool {
                get { true }
                set { writeCount += 1 }
            }
        }
        var setting = SettingUpdater<Key>()
        setting.reload()
        XCTAssertTrue(setting.value)
        XCTAssertEqual(Key.writeCount, 0)
        setting.value = false
        XCTAssertEqual(Key.writeCount, 1)
    }

    func test_changeWithFullAccessIsWrittenToShared() {
        let settings = makeSettings()
        settings.set(true, forKey: "a")
        access.isFull = true
        settings.set(false, forKey: "a")
        XCTAssertEqual(shared.object(forKey: "a") as? Bool, false)
        XCTAssertEqual(settings.object(forKey: "a") as? Bool, false)
    }

    func test_localChangesMoveToSharedAfterFullAccessIsGranted() {
        let settings = makeSettings()
        shared.set(1, forKey: "stale")
        settings.set(2, forKey: "stale")
        shared.set(3, forKey: "stale")
        settings.set(Data([1]), forKey: "kept")
        settings.set([1, 2], forKey: "excluded")
        access.isFull = true
        settings.moveOverridesToShared(except: ["excluded"])
        XCTAssertEqual(shared.object(forKey: "stale") as? Int, 3)
        XCTAssertEqual(shared.data(forKey: "kept"), Data([1]))
        XCTAssertNil(shared.object(forKey: "excluded"))
        XCTAssertEqual(settings.object(forKey: "excluded") as? [Int], [1, 2])
    }
}
