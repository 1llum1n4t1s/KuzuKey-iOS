//
//  AzooKeyKeyboardViewExtension.swift
//  azooKey
//
//  Created by β α on 2023/07/22.
//  Copyright © 2023 DevEn3. All rights reserved.
//

import Foundation
import KeyboardViews
import SwiftUI
import SwiftUtils

public enum AzooKeyKeyboardViewExtension: ApplicationSpecificKeyboardViewExtension {
    public typealias ThemeExtension = AzooKeySpecificTheme

    public typealias MessageProvider = AzooKeyMessageProvider

    public typealias SettingProvider = AzooKeySettingProvider

    public typealias ThemeProvider = AzooKeyThemeProvider
}

@MainActor public enum AzooKeyThemeProvider: ApplicationSpecificKeyboardViewThemeProvider {
    public static func themeChoices() -> [KeyboardThemeChoice<AzooKeySpecificTheme>] {
        let manager = ThemeIndexManager.load()
        return manager.indices.compactMap { index in
            guard let theme = try? manager.theme(at: index, maxPictureSize: 300) else { return nil }
            return .init(id: index, title: manager.themeTitle(at: index), theme: theme)
        }
    }

    public static func selectedThemeID(for colorScheme: ColorScheme) -> Int {
        let manager = ThemeIndexManager.load()
        return colorScheme == .dark ? manager.selectedIndexInDarkMode : manager.selectedIndex
    }

    public static func selectTheme(id: Int, for colorScheme: ColorScheme) {
        var manager = ThemeIndexManager.load()
        do {
            if manager.selectedIndex == manager.selectedIndexInDarkMode {
                try manager.select(at: id)
            } else if colorScheme == .dark {
                try manager.selectForDarkMode(at: id)
            } else {
                try manager.selectForLightMode(at: id)
            }
        } catch {
            debug(error)
        }
    }
}

@MainActor public enum AzooKeySettingProvider: ApplicationSpecificKeyboardViewSettingProvider {
    public static var japaneseKeyboardLayout: KeyboardViews.LanguageLayout {
        JapaneseKeyboardLayout.value
    }

    public static var englishKeyboardLayout: KeyboardViews.LanguageLayout {
        EnglishKeyboardLayout.value
    }

    public static func setJapaneseKeyboardLayout(_ layout: KeyboardViews.LanguageLayout) {
        JapaneseKeyboardLayout.value = layout
    }

    public static func setEnglishKeyboardLayout(_ layout: KeyboardViews.LanguageLayout) {
        EnglishKeyboardLayout.value = layout
    }

    public static var quickToggles: [KeyboardQuickToggle] {
        var toggles = [
            quickToggle(LiveConversionInputMode.self, systemImage: "wand.and.stars"),
            quickToggle(EnableZenzai.self, systemImage: "cpu"),
            quickToggle(UseNextCandidateKey.self, systemImage: "arrow.right.to.line"),
            quickToggle(EnableKeySound.self, systemImage: "speaker.wave.2"),
        ]
        if SemiStaticStates.shared.hapticsAvailable {
            toggles.append(quickToggle(EnableKeyHaptics.self, systemImage: "iphone.radiowaves.left.and.right"))
        }
        toggles.append(quickToggle(EnableClipboardHistoryManagerTab.self, systemImage: "doc.badge.clock"))
        return toggles
    }

    private static func quickToggle<Key: BoolKeyboardSettingKey>(_ key: Key.Type, systemImage: String) -> KeyboardQuickToggle {
        .init(id: key.key, title: key.title, systemImage: systemImage, requiresFullAccess: key.requireFullAccess, isOn: key.value) {
            key.value = $0
        }
    }

    public static var flickSensitivity: Double {
        FlickSensitivitySettingKey.value
    }

    public static var resultViewFontSize: Double {
        ResultViewFontSize.value
    }

    public static var keyboardHeight: Double {
        KeyboardHeightScaleSettingKey.value
    }

    public static var enableSound: Bool {
        EnableKeySound.value
    }

    public static var enableHaptics: Bool {
        EnableKeyHaptics.value
    }

    public static var enablePasteButton: Bool {
        EnablePasteButton.value
    }

    public static var hideResetButtonInOneHandedMode: Bool {
        HideResetButtonInOneHandedMode.value
    }

    public static var useReflectStyleCursorBar: Bool {
        UseReflectStyleCursorBar.value
    }

    public static var useNextCandidateKey: Bool {
        UseNextCandidateKey.value
    }

    public static var displayCursorBarAutomatically: Bool {
        DisplayCursorBarAutomatically.value
    }

    public static var canResetLearningForCandidate: Bool {
        LearningTypeSetting.value.needUsingMemory
    }
}

public struct ClipboardHistoryManagerConfig: ClipboardHistoryManagerConfiguration {
    public init() {}

    public var enabled: Bool {
        EnableClipboardHistoryManagerTab.value
    }

    public var saveDirectory: URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: SharedStore.appGroupKey)
    }

    public var maxCount: Int {
        50
    }
}

public struct TabManagerConfig: TabManagerConfiguration {
    public init() {}

    public var japaneseLayout: KeyboardViews.LanguageLayout {
        AzooKeySettingProvider.japaneseKeyboardLayout
    }

    public var englishLayout: KeyboardViews.LanguageLayout {
        AzooKeySettingProvider.englishKeyboardLayout
    }
}
