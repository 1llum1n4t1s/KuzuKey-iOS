//
//  DoubleKeyboardSetting.swift
//  DoubleKeyboardSetting
//
//  Created by ensan on 2021/08/10.
//  Copyright © 2021 ensan. All rights reserved.
//

import Foundation
import SwiftUI

public protocol DoubleKeyboardSettingKey: KeyboardSettingKey, StoredInUserDefault where Value == Double {}

public extension StoredInUserDefault where Value == Double {
    @MainActor
    static func get() -> Value? {
        let object = SharedStore.userDefaults.object(forKey: key)
        return object as? Value
    }
    @MainActor
    static func set(newValue: Value) {
        SharedStore.userDefaults.set(newValue, forKey: key)
    }
}

public extension DoubleKeyboardSettingKey {
    @MainActor static var value: Value {
        get {
            get() ?? defaultValue
        }
        set {
            set(newValue: newValue)
        }
    }
}

public struct ResultViewFontSize: DoubleKeyboardSettingKey {
    public static let title: LocalizedStringResource = "変換候補の文字サイズ"
    public static let explanation: LocalizedStringResource = "変換候補に使う文字の大きさです。"
    public static let defaultValue: Double = -1
    public static let key: String = "result_view_font_size"
}

extension KeyboardSettingKey where Self == ResultViewFontSize {
    public static var resultViewFontSize: Self { .init() }
}

/// フリック感度。値は0.33~4を想定。大きいほど、短い移動でフリックになる。
public struct FlickSensitivitySettingKey: DoubleKeyboardSettingKey {
    public static let title: LocalizedStringResource = "フリックの感度"
    public static let explanation: LocalizedStringResource = "高くすると、少し指を動かすだけでフリックになります。"
    public static let defaultValue: Double = 1
    public static let key: String = "flick_sensitivity_setting"
}

extension KeyboardSettingKey where Self == FlickSensitivitySettingKey {
    public static var flickSensitivity: Self { .init() }
}

/// キーボードの高さを調整できます。
public struct KeyboardHeightScaleSettingKey: DoubleKeyboardSettingKey {
    public static let title: LocalizedStringResource = "キーボードの高さ"
    public static let explanation: LocalizedStringResource = "キーボードの高さを調整できます。"
    public static let defaultValue: Double = 1
    public static let key: String = "keyboard_height_scale"
}

extension KeyboardSettingKey where Self == KeyboardHeightScaleSettingKey {
    public static var keyboardHeightScale: Self { .init() }
}
