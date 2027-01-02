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

    public static var needsLayoutChoice: Bool {
        needsLayoutChoice(in: SharedStore.settings)
    }

    static func needsLayoutChoice(in settings: LayeredSettings) -> Bool {
        [JapaneseKeyboardLayout.key, EnglishKeyboardLayout.key].allSatisfy { settings.object(forKey: $0) == nil }
    }

    public static var quickToggles: [KeyboardQuickToggle] {
        var toggles: [KeyboardQuickToggle] = []
        if japaneseKeyboardLayout == .flick || englishKeyboardLayout == .flick {
            toggles.append(quickToggle(FlickOnly.self, in: .input, systemImage: "hand.draw"))
            toggles.append(quickToggle(ShowsFlickGuide.self, in: .input, systemImage: "dpad"))
            toggles.append(quickToggle(UseFlickNextCandidateKey.self, in: .input, systemImage: "arrow.right.to.line"))
        }
        if usesQwerty {
            toggles.append(quickToggle(QwertyNumberRow.self, in: .input, systemImage: "textformat.123"))
            toggles.append(quickToggle(UseQwertyNextCandidateKey.self, in: .input, systemImage: "arrow.right.to.line"))
        }
        toggles += [
            quickToggle(DeleteKeyFlick.self, in: .input, systemImage: "delete.left"),
            quickToggle(UsesSlideCursorMode.self, in: .input, systemImage: "arrow.left.and.right"),
            quickToggle(EnableClipboardHistoryManagerTab.self, in: .input, systemImage: "doc.badge.clock"),
            quickToggle(LiveConversionInputMode.self, in: .conversion, systemImage: "wand.and.stars"),
            quickToggle(EnableZenzai.self, in: .conversion, systemImage: "cpu"),
            quickToggle(EnableKeySound.self, in: .sizeAndSound, systemImage: "speaker.wave.2"),
        ]
        if SemiStaticStates.shared.hapticsAvailable {
            toggles.append(quickToggle(EnableKeyHaptics.self, in: .sizeAndSound, systemImage: "iphone.radiowaves.left.and.right"))
        }
        if LiquidGlass.isSupported {
            toggles.append(quickToggle(LiquidGlass.self, in: .theme, systemImage: "drop"))
        }
        return toggles
    }

    private static func quickToggle<Key: BoolKeyboardSettingKey>(_ key: Key.Type, in section: KeyboardSettingsSection, systemImage: String) -> KeyboardQuickToggle {
        .init(id: key.key, section: section, title: key.title, systemImage: systemImage, requiresFullAccess: key.requireFullAccess, isOn: key.value) {
            key.value = $0
        }
    }

    private static var usesQwerty: Bool {
        japaneseKeyboardLayout == .qwerty || englishKeyboardLayout == .qwerty
    }

    /// ローマ字入力を使わない間は、数字の段が出ないので高さも変えない
    public static var showsNumberRow: Bool {
        QwertyNumberRow.value && usesQwerty
    }

    public static var flickSensitivity: Double {
        FlickSensitivitySettingKey.value
    }

    public static var resultViewFontSize: Double {
        ResultViewFontSize.value
    }

    public static var keyboardFont: KeyboardFont {
        KeyboardFontSetting.value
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

    public static var flickOnly: Bool {
        FlickOnly.value
    }

    public static var showsFlickGuide: Bool {
        ShowsFlickGuide.value
    }

    public static var usesLiquidGlass: Bool {
        LiquidGlass.isSupported && LiquidGlass.value
    }

    public static var deleteKeyFlick: Bool {
        DeleteKeyFlick.value
    }

    public static var hideResetButtonInOneHandedMode: Bool {
        HideResetButtonInOneHandedMode.value
    }

    public static var usesSlideCursorMode: Bool {
        UsesSlideCursorMode.value
    }

    public static var showsFlickPanelLamps: Bool {
        ShowsFlickPanelLamps.value
    }

    public static var flickPanels: Set<FlickPanel> {
        FlickPanelsSetting.value
    }

    public static var useFlickNextCandidateKey: Bool {
        UseFlickNextCandidateKey.value
    }

    public static var useQwertyNextCandidateKey: Bool {
        UseQwertyNextCandidateKey.value
    }

    public static var displayCursorBarAutomatically: Bool {
        DisplayCursorBarAutomatically.value
    }

    public static var canResetLearningForCandidate: Bool {
        // 変換器は、覚える設定のときしか学習を消せない
        LearningTypeSetting.value.needUpdateMemory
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

    public var flickPanels: Set<FlickPanel> {
        AzooKeySettingProvider.flickPanels
    }

    public var showsNumberRow: Bool {
        AzooKeySettingProvider.showsNumberRow
    }
}
