//
//  ApplicationSpecificKeyboardViewSettingProvider.swift
//
//
//  Created by ensan on 2023/07/22.
//

import Foundation
import KeyboardThemes
import SwiftUI

/// キーボードの中の設定パネルの分類。
public enum KeyboardSettingsSection: CaseIterable, Sendable {
    case input
    case conversion
    case theme
    case sizeAndSound

    var title: LocalizedStringKey {
        switch self {
        case .input: "入力"
        case .conversion: "変換"
        case .theme: "着せ替え"
        case .sizeAndSound: "大きさと音"
        }
    }

    var systemImage: String {
        switch self {
        case .input: "keyboard"
        case .conversion: "character.cursor.ibeam"
        case .theme: "tshirt"
        case .sizeAndSound: "speaker.wave.2"
        }
    }
}

/// キーボードの中で切り替えられる、オンとオフの設定。
public struct KeyboardQuickToggle: Identifiable {
    public init(id: String, section: KeyboardSettingsSection, title: LocalizedStringResource, systemImage: String, requiresFullAccess: Bool, isOn: Bool, set: @escaping @MainActor (Bool) -> Void) {
        self.id = id
        self.section = section
        self.title = title
        self.systemImage = systemImage
        self.requiresFullAccess = requiresFullAccess
        self.isOn = isOn
        self.set = set
    }

    public let id: String
    let section: KeyboardSettingsSection
    let title: LocalizedStringResource
    let systemImage: String
    let requiresFullAccess: Bool
    let isOn: Bool
    let set: @MainActor (Bool) -> Void
}

/// キーボードの中で選べる着せ替え。
public struct KeyboardThemeChoice<ThemeExtension: ApplicationSpecificTheme>: Identifiable {
    public init(id: Int, title: LocalizedStringKey?, theme: ThemeData<ThemeExtension>) {
        self.id = id
        self.title = title
        self.theme = theme
    }

    public let id: Int
    let title: LocalizedStringKey?
    let theme: ThemeData<ThemeExtension>
}

/// キーボードの中から着せ替えを選ぶための窓口。
@MainActor public protocol ApplicationSpecificKeyboardViewThemeProvider {
    associatedtype ThemeExtension: ApplicationSpecificTheme
    static func themeChoices() -> [KeyboardThemeChoice<ThemeExtension>]
    static func selectedThemeID(for colorScheme: ColorScheme) -> Int
    /// ライトとダークで別の着せ替えを使っているときは、`colorScheme`の側だけを変える。
    static func selectTheme(id: Int, for colorScheme: ColorScheme)
}

@MainActor public protocol ApplicationSpecificKeyboardViewSettingProvider {
    static var japaneseKeyboardLayout: LanguageLayout { get }
    static var englishKeyboardLayout: LanguageLayout { get }
    static func setJapaneseKeyboardLayout(_ layout: LanguageLayout)
    static func setEnglishKeyboardLayout(_ layout: LanguageLayout)
    /// 入力方法をまだ一度も選んでいない
    static var needsLayoutChoice: Bool { get }

    static var quickToggles: [KeyboardQuickToggle] { get }

    static var flickSensitivity: Double { get }
    static var resultViewFontSize: Double { get }
    /// キーと変換候補の文字の書体
    static var keyboardFont: KeyboardFont { get }

    static var enableSound: Bool { get }
    static var enableHaptics: Bool { get }
    /// 同じキーを続けて押して文字を送る入力を使わない
    static var flickOnly: Bool { get }
    /// フリックのキーに、上下左右で入る文字を添える
    static var showsFlickGuide: Bool { get }
    /// キーの地をリキッドグラスで描く。使えないiOSでは`false`
    static var usesLiquidGlass: Bool { get }
    /// 削除キーを左へ滑らせて文節ごとに、上フリックで全部を消すかどうか
    static var deleteKeyFlick: Bool { get }
    static var hideResetButtonInOneHandedMode: Bool { get }
    static var flickPanels: Set<FlickPanel> { get }
    static var showsFlickPanelLamps: Bool { get }
    static var usesSlideCursorMode: Bool { get }
    static var useFlickNextCandidateKey: Bool { get }
    static var useQwertyNextCandidateKey: Bool { get }

    /// カーソルバーを自動表示する（実験的機能）
    ///  - note: この機能は実験的に導入しているが、仕様に議論がある。[#346](https://github.com/azooKey/azooKey/issues/346)も参照。
    static var displayCursorBarAutomatically: Bool { get }

    static var canResetLearningForCandidate: Bool { get }
}
