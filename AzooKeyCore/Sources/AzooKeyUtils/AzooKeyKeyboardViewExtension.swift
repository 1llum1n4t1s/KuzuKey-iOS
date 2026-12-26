//
//  AzooKeyKeyboardViewExtension.swift
//  azooKey
//
//  Created by β α on 2023/07/22.
//  Copyright © 2023 DevEn3. All rights reserved.
//

import Foundation
import KeyboardViews

public enum AzooKeyKeyboardViewExtension: ApplicationSpecificKeyboardViewExtension {
    public typealias ThemeExtension = AzooKeySpecificTheme

    public typealias MessageProvider = AzooKeyMessageProvider

    public typealias SettingProvider = AzooKeySettingProvider
}

@MainActor public enum AzooKeySettingProvider: ApplicationSpecificKeyboardViewSettingProvider {
    public static var japaneseKeyboardLayout: KeyboardViews.LanguageLayout {
        JapaneseKeyboardLayout.value
    }

    public static var englishKeyboardLayout: KeyboardViews.LanguageLayout {
        EnglishKeyboardLayout.value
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
