import Foundation
@testable import KeyboardViews
import Testing

struct TabBarPreferenceTests {
    private func decode(_ json: String) throws -> TabBarPreference {
        try JSONDecoder().decode(TabBarPreference.self, from: Data(json.utf8))
    }

    @Test func movingPutsTheButtonAtTheTarget() {
        for (kind, target) in [(TabBarItemKind.settings, TabBarItemKind.cursor), (.dismiss, .symbol), (.emoji, .emoji)] {
            var preference = TabBarPreference.initialValue
            let index = preference.kinds.firstIndex(of: target)
            let others = preference.kinds.filter { $0 != kind }
            preference.move(kind, to: target)
            #expect(preference.kinds.firstIndex(of: kind) == index)
            #expect(preference.kinds.filter { $0 != kind } == others)
        }
    }

    @Test func movingKeepsTheHiddenClipboardHistory() {
        var preference = TabBarPreference.initialValue
        preference.move(.dismiss, to: .settings)
        #expect(preference.visibleKinds(includesClipboardHistory: false) == [.dismiss, .settings, .symbol, .emoji, .kaomoji, .cursor])
        #expect(preference.visibleKinds(includesClipboardHistory: true).last == .clipboardHistory)
    }

    @Test func removedButtonsCanBeAddedAgain() {
        var preference = TabBarPreference.initialValue
        #expect(preference.addableKinds(includesClipboardHistory: true) == [.resize])
        preference.remove(.settings)
        preference.remove(.clipboardHistory)
        #expect(preference.addableKinds(includesClipboardHistory: false) == [.settings, .resize])
        #expect(preference.addableKinds(includesClipboardHistory: true) == [.settings, .clipboardHistory, .resize])
        preference.add(.settings)
        preference.add(.settings)
        #expect(preference.kinds.filter { $0 == .settings }.count == 1)
        #expect(preference.kinds.last == .settings)
    }

    @Test func aButtonAlwaysRemainsWithoutClipboardHistory() {
        var preference = TabBarPreference.initialValue
        for kind in TabBarItemKind.allCases where kind != .clipboardHistory {
            preference.remove(kind)
        }
        #expect(preference.kinds == [.clipboardHistory, .dismiss])
        #expect(!preference.canRemove(.dismiss))
        #expect(preference.canRemove(.clipboardHistory))
    }

    @Test func storedOrderIsReadAndUnknownButtonsAreIgnored() throws {
        #expect(try decode(#"{"kinds":["dismiss","future","emoji","dismiss"]}"#).kinds == [.dismiss, .emoji])
        #expect(try decode(#"{"kinds":["clipboard_history"]}"#) == .initialValue)
        #expect(try decode(#"{"kinds":[]}"#) == .initialValue)
    }

    @Test func editedOrderIsSharedThroughTheUserDefaults() throws {
        let name = "TabBarPreferenceTests.\(UUID().uuidString)"
        let userDefaults = try #require(UserDefaults(suiteName: name))
        defer { userDefaults.removePersistentDomain(forName: name) }
        var opened = KeyboardInternalSettingManager(userDefaults: userDefaults)
        var editing = KeyboardInternalSettingManager(userDefaults: userDefaults)
        editing.update(\.tabBarPreference) { $0.move(.dismiss, to: .settings) }
        #expect(opened.tabBarPreference == .initialValue)
        opened.reloadTabBarPreference()
        #expect(opened.tabBarPreference == editing.tabBarPreference)
        #expect(opened.tabBarPreference.kinds.first == .dismiss)
    }
}
