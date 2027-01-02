import KeyboardThemes
import SwiftUI

enum KuzuKeyTheme: Int, CaseIterable {
    case light = -9
    case white = -10
    case dark = -3
    case oneDark = -4
    case claudeCode = -11
    case claudeCodeLight = -12
    case pastelPink = -5
    case pastelBlue = -6
    case pastelAurora = -7
    case windowsXP = -8

    var title: LocalizedStringKey {
        switch self {
        case .light: "ライト"
        case .white: "ホワイト"
        case .dark: "ダーク"
        case .oneDark: "OneDark"
        case .claudeCode: "Claude Code 風"
        case .claudeCodeLight: "Claude Code 風（ライト）"
        case .pastelPink: "パステルピンク"
        case .pastelBlue: "パステルブルー"
        case .pastelAurora: "パステルオーロラ"
        case .windowsXP: "WindowsXP 風"
        }
    }

    var theme: AzooKeyTheme {
        switch self {
        case .light: Self.lightTheme
        case .white: Self.whiteTheme
        case .dark: Self.darkTheme
        case .oneDark: Self.oneDarkTheme
        case .claudeCode: Self.claudeCodeTheme
        case .claudeCodeLight: Self.claudeCodeLightTheme
        case .pastelPink: Self.pastelPinkTheme
        case .pastelBlue: Self.pastelBlueTheme
        case .pastelAurora: Self.pastelAuroraTheme
        case .windowsXP: Self.windowsXPTheme
        }
    }

    private static let lightTheme = make(
        background: 0xD1D2D8, key: 0xFFFFFF, specialKey: 0xC6C8CF, pushedKey: 0xE4E5EA,
        text: 0x000000, border: nil, suggest: 0xFFFFFF, accent: 0x0A6CFF, accentText: 0xFFFFFF,
        keyShadow: .init(color: .color(.black.opacity(0.35)), radius: 0.5, x: 0, y: 0.75)
    )
    private static let whiteTheme = make(
        background: 0xFFFFFF, key: 0xFFFFFF, specialKey: 0xF3F5F8, pushedKey: 0xE3E8EF,
        text: 0x1C1C1E, border: 0xD5DAE1, suggest: 0xFFFFFF, accent: 0x6B7280, accentText: 0xFFFFFF
    )
    private static let darkTheme = make(
        background: 0x1C1C1E, key: 0x48484A, specialKey: 0x2C2C2E, pushedKey: 0x5E5E61,
        text: 0xF5F5F7, border: 0x3A3A3C, suggest: 0x48484A, accent: 0x0A6CFF, accentText: 0xFFFFFF
    )
    private static let oneDarkTheme = make(
        background: 0x21252B, key: 0x3E4451, specialKey: 0x2C313A, pushedKey: 0x4B5263,
        text: 0xABB2BF, border: 0x3E4451, suggest: 0x3E4451, accent: 0x61AFEF, accentText: 0x1B1F27
    )
    private static let claudeCodeTheme = make(
        background: 0x1F1E1D, key: 0x45433F, specialKey: 0x30302E, pushedKey: 0x5A5751,
        text: 0xFAF9F5, border: 0x3D3C38, suggest: 0x45433F, accent: 0xD97757, accentText: 0x1F1E1D
    )
    private static let claudeCodeLightTheme = make(
        background: 0xF0EEE6, key: 0xFFFFFF, specialKey: 0xE3DFD3, pushedKey: 0xD9D4C5,
        text: 0x1F1E1D, border: 0xD6D1C3, suggest: 0xFAF9F5, accent: 0xD97757, accentText: 0x1F1E1D
    )
    private static let pastelPinkTheme = make(
        background: 0xF5DCE7, key: 0xFFFFFF, specialKey: 0xEAC1D3, pushedKey: 0xF7C5DA,
        text: 0x4A3440, border: 0xEAC1D3, suggest: 0xFFF8FB, accent: 0xA8336A, accentText: 0xFFFFFF
    )
    private static let pastelBlueTheme = make(
        background: 0xD9ECF5, key: 0xFFFFFF, specialKey: 0xB8D8E8, pushedKey: 0xBCE3F4,
        text: 0x24404F, border: 0xB8D8E8, suggest: 0xF7FCFE, accent: 0x1B6A8F, accentText: 0xFFFFFF
    )
    private static let pastelAuroraTheme = make(
        background: 0xE1EFF8, picture: .asset("KuzuKeyAuroraBackground"), key: 0xFFFFFF, specialKey: 0xFFFFFF, specialKeyOpacity: 0.5, pushedKey: 0xB4DFF0,
        text: 0x1F3247, border: nil, suggest: 0xFFFFFF, accent: 0x6CC3E0, accentText: 0x1F3247,
        keyShadow: .init(color: .color(Color(.sRGB, red: 0.15, green: 0.3, blue: 0.45, opacity: 0.25)), radius: 0.5, x: 0, y: 0.75)
    )
    private static let windowsXPTheme = make(
        background: 0xECE9D8, key: 0xFFFFFF, specialKey: 0xD6D2C2, pushedKey: 0xBFD0EC,
        text: 0x000000, border: 0x7F9DB9, suggest: 0xFFFFFF, accent: 0x316AC5, accentText: 0xFFFFFF
    )

    private static func make(
        background: Int, picture: ThemePicture = .none, key: Int, specialKey: Int, specialKeyOpacity: Double = 1, pushedKey: Int,
        text: Int, border: Int?, suggest: Int, accent: Int, accentText: Int,
        keyShadow: ThemeShadowData<AzooKeyTheme.ColorData>? = nil
    ) -> AzooKeyTheme {
        AzooKeyTheme(
            backgroundColor: color(background),
            picture: picture,
            textColor: color(text),
            textFont: .regular,
            resultTextColor: color(text),
            resultBackgroundColor: picture == .none ? color(background) : .color(.white.opacity(0)),
            borderColor: border.map { color($0) } ?? .color(.clear),
            borderWidth: 1,
            normalKeyFillColor: color(key),
            specialKeyFillColor: color(specialKey, opacity: specialKeyOpacity),
            pushedKeyFillColor: color(pushedKey),
            suggestKeyFillColor: color(suggest),
            suggestLabelTextColor: color(text),
            keyShadow: keyShadow,
            accentColor: color(accent),
            accentTextColor: color(accentText)
        )
    }

    private static func color(_ hex: Int, opacity: Double = 1) -> AzooKeyTheme.ColorData {
        .color(Color(
            .sRGB,
            red: Double(hex >> 16 & 0xFF) / 255,
            green: Double(hex >> 8 & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: opacity
        ))
    }
}
