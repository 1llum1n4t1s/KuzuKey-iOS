//
//  BoolKeyboardSetting.swift
//  BoolKeyboardSetting
//
//  Created by ensan on 2021/08/10.
//  Copyright © 2021 ensan. All rights reserved.
//

import Foundation
import KeyboardViews
import SwiftUI
import SwiftUtils

public protocol BoolKeyboardSettingKey: KeyboardSettingKey, StoredInUserDefault where Value == Bool {}
public extension StoredInUserDefault where Value == Bool {
    @MainActor
    static func get() -> Value? {
        SharedStore.settings.object(forKey: key) as? Bool
    }
    @MainActor
    static func set(newValue: Value) {
        SharedStore.settings.set(newValue, forKey: key)
    }
}

public extension BoolKeyboardSettingKey {
    @MainActor static var value: Value {
        get {
            get() ?? defaultValue
        }
        set {
            set(newValue: newValue)
        }
    }
}

public struct LiveConversionInputMode: BoolKeyboardSettingKey {
    public static let title: LocalizedStringResource = "ライブ変換"
    public static let explanation: LocalizedStringResource = "候補を選ばなくても、入力した文を自動で漢字かな交じりに変換します。"
    public static let defaultValue = true
    public static let key: String = "live_conversion"
}

public extension KeyboardSettingKey where Self == LiveConversionInputMode {
    static var liveConversion: Self { .init() }
}

public struct EnableZenzai: BoolKeyboardSettingKey {
    public static let title: LocalizedStringResource = "Zenzaiを使う"
    public static let explanation: LocalizedStringResource = "端末の中で動く言語モデルが、文脈に合わせて変換します。動作が重いときはオフにしてください。"
    public static let defaultValue = true
    public static let key: String = "enable_zenzai"
}

public extension KeyboardSettingKey where Self == EnableZenzai {
    static var zenzaiEnable: Self { .init() }
}

public struct TypographyLetter: BoolKeyboardSettingKey {
    public static let title: LocalizedStringResource = "装飾文字の候補を表示"
    public static let explanation: LocalizedStringResource = "英字を入力すると「𝕥𝕪𝕡𝕠𝕘𝕣𝕒𝕡𝕙𝕪」のような文字も候補に出します。"
    public static let defaultValue = true
    public static let key: String = "typography_roman_candidate"
}

public extension KeyboardSettingKey where Self == TypographyLetter {
    static var typographyLetter: Self { .init() }
}

public struct EnglishCandidate: BoolKeyboardSettingKey {
    public static let title: LocalizedStringResource = "日本語入力中に英単語も候補に表示"
    public static let explanation: LocalizedStringResource = "ローマ字入力で「いんてれsちんg」と打っても「interesting」を候補に出します。"
    public static let defaultValue = true
    public static let key: String = "roman_english_candidate"
}

public extension KeyboardSettingKey where Self == EnglishCandidate {
    static var englishCandidate: Self { .init() }
}

public struct MemoryResetFlag: BoolKeyboardSettingKey {
    public static let title: LocalizedStringResource = "学習のリセット"
    public static let explanation: LocalizedStringResource = "学習履歴を全て消去します。この操作は取り消せません。"
    public static let defaultValue = false
    public static let key: String = "memory_reset_setting"
}

public extension KeyboardSettingKey where Self == MemoryResetFlag {
    static var memoryResetFlag: Self { .init() }
}

public struct EnableKeySound: BoolKeyboardSettingKey {
    public static let title: LocalizedStringResource = "キーの音"
    public static let explanation: LocalizedStringResource = "キーを押したときに音を鳴らします。"
    public static let defaultValue = false
    public static let key: String = "sound_enable_setting"
}

public extension KeyboardSettingKey where Self == EnableKeySound {
    static var enableKeySound: Self { .init() }
}

/// キーボードの触覚フィードバックを有効化する設定
/// - note: この機能はフルアクセスがないと実現できない
public struct EnableKeyHaptics: BoolKeyboardSettingKey {
    public static let title: LocalizedStringResource = "キーの振動"
    public static let explanation: LocalizedStringResource = "キーを押したときに端末を振動させます。"
    public static let defaultValue = false
    public static let key: String = "enable_key_haptics"
    public static let requireFullAccess: Bool = true
}

public extension KeyboardSettingKey where Self == EnableKeyHaptics {
    static var enableKeyHaptics: Self { .init() }
}

public struct UseOSUserDict: BoolKeyboardSettingKey {
    public static let title: LocalizedStringResource = "iOSのユーザ辞書も使う"
    public static let explanation: LocalizedStringResource = "「設定」アプリで登録した単語も変換候補に出します。"
    public static let defaultValue = true
    public static let key: String = "use_OS_user_dict"
}

public extension KeyboardSettingKey where Self == UseOSUserDict {
    static var useOSUserDict: Self { .init() }
}

public struct DisplayCursorBarAutomatically: BoolKeyboardSettingKey {
    public static let title: LocalizedStringResource = "カーソルバーを自動表示"
    public static let explanation: LocalizedStringResource = "カーソル移動の際にカーソルバーを自動表示します"
    public static let defaultValue = false
    public static let key: String = "display_cursor_bar_automatically"
}

public extension KeyboardSettingKey where Self == DisplayCursorBarAutomatically {
    static var displayCursorBarAutomatically: Self { .init() }
}

protocol NextCandidateKeySettingKey: BoolKeyboardSettingKey {}

extension NextCandidateKeySettingKey {
    static var keyBeforeSplit: String { "use_next_candidate_key" }

    @MainActor static var storedValue: Bool {
        get {
            get() ?? SharedStore.settings.object(forKey: keyBeforeSplit) as? Bool ?? defaultValue
        }
        set {
            set(newValue: newValue)
        }
    }
}

public struct UseFlickNextCandidateKey: NextCandidateKeySettingKey {
    public static let title: LocalizedStringResource = "フリックで次候補キーを使う"
    public static let explanation: LocalizedStringResource = "フリック入力で文字を打っている間だけ、空白キーを「次候補」キーに切り替えます。"
    public static let defaultValue = true
    public static let key: String = "use_next_candidate_key_flick"
    @MainActor public static var value: Bool {
        get { storedValue }
        set { storedValue = newValue }
    }
}

public extension KeyboardSettingKey where Self == UseFlickNextCandidateKey {
    static var useFlickNextCandidateKey: Self { .init() }
}

public struct UseQwertyNextCandidateKey: NextCandidateKeySettingKey {
    public static let title: LocalizedStringResource = "ローマ字で次候補キーを使う"
    public static let explanation: LocalizedStringResource = "「確定入力」は、英字を打つとそのまま確定し、空白キーで空白が入ります。「次候補」は、文字を打っている間だけ空白キーが「次候補」キーになります。どちらも変換候補が出ます。"
    public static let defaultValue = false
    public static let key: String = "use_next_candidate_key_qwerty"
    @MainActor public static var value: Bool {
        get { storedValue }
        set { storedValue = newValue }
    }
}

public extension KeyboardSettingKey where Self == UseQwertyNextCandidateKey {
    static var useQwertyNextCandidateKey: Self { .init() }
}

public struct HideResetButtonInOneHandedMode: BoolKeyboardSettingKey {
    public static let title: LocalizedStringResource = "片手モードの解除ボタンを隠す"
    public static let explanation: LocalizedStringResource = "キーボードの横に出る解除ボタンを消します。調整は、キーボードの設定パネルの「大きさと音」から行えます。"
    public static let defaultValue = false
    public static let key: String = "hide_reset_button_in_one_handed_mode"
}

public extension KeyboardSettingKey where Self == HideResetButtonInOneHandedMode {
    static var hideResetButtonInOneHandedMode: Self { .init() }
}

/// 同じキーを続けて押して文字を送る入力（ケータイ入力）を使わない設定
public struct FlickOnly: BoolKeyboardSettingKey {
    public static let title: LocalizedStringResource = "フリックのみ"
    public static let explanation: LocalizedStringResource = "オフにすると、フリックに加えて、同じキーを続けて押すと「あ→い→う」と文字が変わるケータイ入力も使えます。「ああ」のように同じ行の文字を続けるときは、間に「→」キーを押します。"
    public static let defaultValue = true
    public static let key: String = "flick_only"
}

public extension KeyboardSettingKey where Self == FlickOnly {
    static var flickOnly: Self { .init() }
}

/// フリックのキーに、上下左右のフリックで入る文字を添える設定
public struct ShowsFlickGuide: BoolKeyboardSettingKey {
    public static let title: LocalizedStringResource = "フリックガイドを表示する"
    public static let explanation: LocalizedStringResource = "フリック入力のキーに、上下左右のフリックで入る文字を小さく表示します。"
    public static let defaultValue = false
    public static let key: String = "shows_flick_guide"
}

public extension KeyboardSettingKey where Self == ShowsFlickGuide {
    static var showsFlickGuide: Self { .init() }
}

public struct UsesSlideCursorMode: BoolKeyboardSettingKey {
    public static let title: LocalizedStringResource = "スライドで動かす"
    public static let explanation: LocalizedStringResource = "カーソル移動のボタンに触れたまま指を左右に滑らせると、滑らせた向きにカーソルが動きます。オフのときは、前後の文字が見えるカーソルバーを使います。"
    public static let defaultValue = false
    public static let key: String = "uses_slide_cursor_mode"
}

public extension KeyboardSettingKey where Self == UsesSlideCursorMode {
    static var usesSlideCursorMode: Self { .init() }
}

public struct ShowsFlickPanelLamps: BoolKeyboardSettingKey {
    public static let title: LocalizedStringResource = "パネルのランプを表示する"
    public static let explanation: LocalizedStringResource = "フリックのパネルを切り替えるキーに、今のパネルを示す色のランプを表示します。"
    public static let defaultValue = false
    public static let key: String = "shows_flick_panel_lamps"
}

public extension KeyboardSettingKey where Self == ShowsFlickPanelLamps {
    static var showsFlickPanelLamps: Self { .init() }
}

/// キーの地を、iOSのリキッドグラスで描く設定。どの着せ替えにも効く。
public struct LiquidGlass: BoolKeyboardSettingKey {
    public static let title: LocalizedStringResource = "リキッドグラス"
    public static let explanation: LocalizedStringResource = "キーを、背景が透けるガラスのように表示します。色や写真の背景でよく映えます。"
    public static let defaultValue = true
    public static let key: String = "liquid_glass"

    /// ガラスの効果はiOS 26からなので、それより前では設定も出さない
    public static var isSupported: Bool {
        if #available(iOS 26, macOS 26, *) { true } else { false }
    }
}

public extension KeyboardSettingKey where Self == LiquidGlass {
    static var liquidGlass: Self { .init() }
}

/// 削除キーを左へ滑らせて文節ごとに、上フリックで全部をまとめて消す設定
public struct DeleteKeyFlick: BoolKeyboardSettingKey {
    public static let title: LocalizedStringResource = "削除キーのフリック"
    public static let explanation: LocalizedStringResource = "削除キーを左へ滑らせると選んだ範囲を文節ごとに、上へフリックすると入力欄の文字を全部消します。誤って消してしまうときは、オフにしてください。"
    public static let defaultValue = true
    public static let key: String = "delete_key_flick"
}

public extension KeyboardSettingKey where Self == DeleteKeyFlick {
    static var deleteKeyFlick: Self { .init() }
}

/// ローマ字入力の文字キーの上に、数字の段を出す設定
public struct QwertyNumberRow: BoolKeyboardSettingKey {
    public static let title: LocalizedStringResource = "数字キーを上の段に表示"
    public static let explanation: LocalizedStringResource = "ローマ字入力の文字キーの上に、1〜0のキーを並べます。その分だけキーボードが高くなり、フリック入力も同じ高さになります。"
    public static let defaultValue = false
    public static let key: String = "qwerty_number_row"
}

public extension KeyboardSettingKey where Self == QwertyNumberRow {
    static var qwertyNumberRow: Self { .init() }
}

/// 「連絡先」アプリの名前情報を読み込む設定
/// - note: この機能はフルアクセスがないと実現できない
public struct EnableContactImport: BoolKeyboardSettingKey {
    public static let title: LocalizedStringResource = "連絡先の名前を変換に使う"
    public static let explanation: LocalizedStringResource = "「連絡先」アプリに登録した、ふりがなのある氏名を変換候補に出します。"
    public static let defaultValue = false
    public static let key: String = "enable_contact_import"
    public static let requireFullAccess: Bool = true
}

public extension KeyboardSettingKey where Self == EnableContactImport {
    static var enableContactImport: Self { .init() }
}

/// 連絡先の氏名を、ユーザ辞書の同期でほかの端末に流す設定
public struct SyncsContacts: BoolKeyboardSettingKey {
    public static let title: LocalizedStringResource = "連絡先の名前"
    public static let explanation: LocalizedStringResource = "ふりがなのある氏名と会社名"
    public static let defaultValue = false
    public static let key: String = "dictionary_sync_contacts"
}

public extension KeyboardSettingKey where Self == SyncsContacts {
    static var syncsContacts: Self { .init() }
}

/// iOS のユーザ辞書の単語を、ユーザ辞書の同期でほかの端末に流す設定
/// - note: 単語はキーボードが受け取り、App Group に書くので、フルアクセスがないと実現できない
public struct SyncsSystemDictionary: BoolKeyboardSettingKey {
    public static let title: LocalizedStringResource = "iOSのユーザ辞書"
    public static let explanation: LocalizedStringResource = "「設定」アプリで登録した単語。iOSが加える連絡先の名前も含みます"
    public static let defaultValue = false
    public static let key: String = "dictionary_sync_system_dictionary"
    public static let requireFullAccess: Bool = true
}

public extension KeyboardSettingKey where Self == SyncsSystemDictionary {
    static var syncsSystemDictionary: Self { .init() }
}

/// クリップボード履歴マネージャを有効化する設定
/// - note: この機能はフルアクセスがないと実現できない
public struct EnableClipboardHistoryManagerTab: BoolKeyboardSettingKey {
    public static let title: LocalizedStringResource = "コピーの履歴を残す"
    public static let explanation: LocalizedStringResource = "コピーした文字列を保存し、何も入力していないときに上に並ぶ履歴ボタンから入力できるようにします。オフにすると、保存した履歴を消します。"
    public static let defaultValue = false
    public static let key: String = "enable_clipboard_history_manager_tab"
    public static let requireFullAccess: Bool = true

    @MainActor public static var value: Bool {
        get {
            get() ?? defaultValue
        }
        set {
            set(newValue: newValue)
            removeStoredHistoryIfDisabled()
        }
    }

    /// オフのときは、保存した履歴を残さない。消せなかったときや、消さない版でオフにしていたときのため、本体アプリの起動時にも呼ぶ。
    @MainActor public static func removeStoredHistoryIfDisabled() {
        if !value {
            ClipboardHistoryManager.removeStoredHistory(config: ClipboardHistoryManagerConfig())
        }
    }
}

public extension KeyboardSettingKey where Self == EnableClipboardHistoryManagerTab {
    static var enableClipboardHistoryManagerTab: Self { .init() }
}

/// 削除した設定を記録するためのenum。おもに`key`の情報を残すため、ソースに維持している。
private enum DeprecatedSetting {
    public struct HalfKanaCandidate: BoolKeyboardSettingKey {
        public static let title: LocalizedStringResource = "半角カナ変換"
        public static let explanation: LocalizedStringResource = "半角ｶﾀｶﾅへの変換を候補に表示します。"
        public static let defaultValue = true
        public static let key: String = "half_kana_candidate"
    }

    public struct FullRomanCandidate: BoolKeyboardSettingKey {
        public static let title: LocalizedStringResource = "全角英数字変換"
        public static let explanation: LocalizedStringResource = "全角英数字(ａｂｃ１２３)への変換候補を表示します。"
        public static let defaultValue = true
        public static let key: String = "full_roman_candidate"
    }

    public struct UnicodeCandidate: BoolKeyboardSettingKey {
        public static let title: LocalizedStringResource = "unicode変換"
        public static let explanation: LocalizedStringResource = "「u3042→あ」のように、入力されたunicode番号に対応する文字に変換します。接頭辞にはu, u+, U, U+が使えます。"
        public static let defaultValue = true
        public static let key: String = "unicode_candidate"
    }

    public struct DisplayTabBarButton: BoolKeyboardSettingKey {
        public static let title: LocalizedStringResource = "タブバーボタン"
        public static let explanation: LocalizedStringResource = "変換候補欄が空のときにタブバーボタンを表示します"
        public static let defaultValue = true
        public static let key: String = "display_tab_bar_button"
    }

    public struct UseShiftKey: BoolKeyboardSettingKey {
        public static let title: LocalizedStringResource = "シフトキーを使う"
        public static let explanation: LocalizedStringResource = "ローマ字入力の英語キーボードで、左下をシフトキーにします。数字キーは右隣へ移り、Aaキーはなくなります。"
        public static let defaultValue = false
        public static let key: String = "use_shift_key"
    }

    public struct UseReflectStyleCursorBar: BoolKeyboardSettingKey {
        public static let title: LocalizedStringResource = "新しいカーソルバーを使う"
        public static let explanation: LocalizedStringResource = "カーソル移動用のバーを新しい表示にします。オフにすると、以前のスライダー型に戻ります。"
        public static let defaultValue = true
        public static let key: String = "use_move_cursor_bar_beta"
    }

    public struct EnablePasteButton: BoolKeyboardSettingKey {
        public static let title: LocalizedStringResource = "ペーストボタン"
        public static let explanation: LocalizedStringResource = "フリック入力の「→」キーを上にフリックすると、ペーストできるようにします。"
        public static let defaultValue = false
        public static let key: String = "enable_paste_button_on_flick_cursorbar_key"
        public static let requireFullAccess: Bool = true
    }
}
