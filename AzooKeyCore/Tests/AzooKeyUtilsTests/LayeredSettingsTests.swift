@testable import AzooKeyUtils
import Foundation
import KeyboardViews
import Testing

@MainActor
struct LayeredSettingsTests {
    private final class Access {
        var isFull = false
    }

    private let access = Access()
    private let shared = UserDefaults(suiteName: "LayeredSettingsTests.shared.\(UUID().uuidString)")!
    private let local = UserDefaults(suiteName: "LayeredSettingsTests.local.\(UUID().uuidString)")!

    @Test func failedSharedWriteKeepsTheLocalValue() {
        let settings = makeSettings()
        settings.store([1, 1], over: [0, 0], forKey: "selection") {}
        access.isFull = true

        #expect(throws: CocoaError.self) {
            try settings.store([2, 2], over: [0, 0], forKey: "selection") { throw CocoaError(.fileWriteOutOfSpace) }
        }

        access.isFull = false
        #expect((settings.resolve([0, 0], forKey: "selection") as? [Int]) == [1, 1])
    }

    private func makeSettings() -> LayeredSettings {
        let access = access
        return LayeredSettings(shared: shared, local: local, canWriteShared: { access.isFull })
    }

    @Test func changeWithoutFullAccessStaysInTheKeyboard() {
        let settings = makeSettings()
        settings.set(true, forKey: "a")
        #expect((settings.object(forKey: "a") as? Bool) == true)
        #expect(shared.object(forKey: "a") == nil)
    }

    @Test func layoutChoiceIsNeededUntilALayoutIsSaved() {
        let settings = makeSettings()
        #expect(AzooKeySettingProvider.needsLayoutChoice(in: settings))
        // 既定と同じ配列を選んだときも、フルアクセスがないときも、もう聞かない
        settings.set(JapaneseKeyboardLayout.defaultValue.saveValue, forKey: JapaneseKeyboardLayout.key)
        #expect(!AzooKeySettingProvider.needsLayoutChoice(in: settings))
        #expect(shared.object(forKey: JapaneseKeyboardLayout.key) == nil)
    }

    @Test func layoutChoiceIsNotNeededAfterChoosingInTheApp() {
        shared.set(LanguageLayout.qwerty.saveValue, forKey: EnglishKeyboardLayout.key)
        #expect(!AzooKeySettingProvider.needsLayoutChoice(in: makeSettings()))
    }

    @Test func laterChangeInTheAppWins() {
        let settings = makeSettings()
        shared.set(false, forKey: "a")
        settings.set(true, forKey: "a")
        shared.set("changed", forKey: "a")
        #expect((settings.object(forKey: "a") as? String) == "changed")
        // 捨てた控えは、共有の値が元に戻っても復活しない
        shared.set(false, forKey: "a")
        #expect((settings.object(forKey: "a") as? Bool) == false)
    }

    @Test func changingAndRevertingInTheAppDiscardsTheKeyboardValue() {
        let app = LayeredSettings(shared: shared, local: nil, canWriteShared: { true })
        let settings = makeSettings()
        app.set(false, forKey: "a")
        settings.set(true, forKey: "a")
        app.set(true, forKey: "a")
        app.set(false, forKey: "a")
        #expect((settings.object(forKey: "a") as? Bool) == false)
    }

    @Test func reloadingASettingInTheAppDoesNotWriteIt() {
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
        #expect(setting.value)
        #expect(Key.writeCount == 0)
        setting.value = false
        #expect(Key.writeCount == 1)
    }

    @Test func changeWithFullAccessIsWrittenToShared() {
        let settings = makeSettings()
        settings.set(true, forKey: "a")
        access.isFull = true
        settings.set(false, forKey: "a")
        #expect((shared.object(forKey: "a") as? Bool) == false)
        #expect((settings.object(forKey: "a") as? Bool) == false)
    }

    @Test func localChangesMoveToSharedAfterFullAccessIsGranted() {
        let settings = makeSettings()
        shared.set(1, forKey: "stale")
        settings.set(2, forKey: "stale")
        shared.set(3, forKey: "stale")
        settings.set(Data([1]), forKey: "kept")
        settings.set([1, 2], forKey: "excluded")
        access.isFull = true
        settings.moveOverridesToShared(except: ["excluded"])
        #expect((shared.object(forKey: "stale") as? Int) == 3)
        #expect(shared.data(forKey: "kept") == Data([1]))
        #expect(shared.object(forKey: "excluded") == nil)
        #expect((settings.object(forKey: "excluded") as? [Int]) == [1, 2])
    }
}
