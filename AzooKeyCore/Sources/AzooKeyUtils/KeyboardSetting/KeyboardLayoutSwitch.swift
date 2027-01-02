import Foundation
import KeyboardViews

@MainActor public enum KeyboardLayoutSwitch {
    private static let mixedLayoutsKey = "mixed_keyboard_layouts"

    private static var mixedLayouts: (japanese: LanguageLayout, english: LanguageLayout)? {
        let stored = (SharedStore.settings.object(forKey: mixedLayoutsKey) as? [Data] ?? []).compactMap(LanguageLayout.get)
        return stored.count == 2 ? (stored[0], stored[1]) : nil
    }

    static func forgetMixedLayouts() {
        SharedStore.settings.set([Data](), forKey: mixedLayoutsKey)
    }

    public static func switchLayouts(to target: LanguageLayout, isEnglish: Bool) {
        let japanese = JapaneseKeyboardLayout.value
        let english = EnglishKeyboardLayout.value
        if japanese != english {
            SharedStore.settings.set([japanese.saveValue, english.saveValue], forKey: mixedLayoutsKey)
        } else if let mixedLayouts, (isEnglish ? mixedLayouts.english : mixedLayouts.japanese) == target {
            JapaneseKeyboardLayout.set(newValue: mixedLayouts.japanese)
            EnglishKeyboardLayout.set(newValue: mixedLayouts.english)
            return
        }
        JapaneseKeyboardLayout.set(newValue: target)
        EnglishKeyboardLayout.set(newValue: target)
    }
}
