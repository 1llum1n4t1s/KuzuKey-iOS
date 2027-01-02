import AzooKeyUtils
import KeyboardViews
import SwiftUI
import SwiftUtils

enum SettingsItem: String, Hashable, Identifiable {
    case japaneseLayout, englishLayout, flickPanels, flickPanelLamps, flickOnly, flickGuide, flickSensitivity, qwertyNumberRow, deleteKeyFlick, slideCursorMode, flickNextCandidateKey, qwertyNextCandidateKey
    case liveConversion, automaticCompletion, zenzai, englishCandidate, typographyLetter, learning, learningReset
    case userDictionary, dictionarySync, osUserDictionary, contactImport, additionalDictionary
    case keyboardFont, resultFontSize, keySound, keyHaptics, oneHandedMode, clipboardHistory, pastePermission
    case tips, contact, contribution, version, updateHistory, urlScheme, privacyPolicy, termsOfService, sourceCode, licenses

    var id: Self { self }

    @MainActor var title: LocalizedStringResource {
        switch self {
        case .japaneseLayout: "日本語キーボード"
        case .englishLayout: "英語キーボード"
        case .flickOnly: FlickOnly.title
        case .flickGuide: ShowsFlickGuide.title
        case .flickPanels: FlickPanelsSetting.title
        case .flickPanelLamps: ShowsFlickPanelLamps.title
        case .flickSensitivity: FlickSensitivitySettingKey.title
        case .qwertyNumberRow: QwertyNumberRow.title
        case .deleteKeyFlick: DeleteKeyFlick.title
        case .slideCursorMode: UsesSlideCursorMode.title
        case .flickNextCandidateKey: UseFlickNextCandidateKey.title
        case .qwertyNextCandidateKey: "ローマ字入力の動作"
        case .liveConversion: LiveConversionInputMode.title
        case .automaticCompletion: AutomaticCompletionStrengthKey.title
        case .zenzai: EnableZenzai.title
        case .englishCandidate: EnglishCandidate.title
        case .typographyLetter: TypographyLetter.title
        case .learning: LearningTypeSetting.title
        case .learningReset: "学習のリセット"
        case .userDictionary: "KuzuKeyのユーザ辞書"
        case .dictionarySync: "ほかの端末との同期"
        case .osUserDictionary: UseOSUserDict.title
        case .contactImport: EnableContactImport.title
        case .additionalDictionary: "絵文字と顔文字"
        case .keyboardFont: KeyboardFontSetting.title
        case .resultFontSize: ResultViewFontSize.title
        case .keySound: EnableKeySound.title
        case .keyHaptics: EnableKeyHaptics.title
        case .oneHandedMode: HideResetButtonInOneHandedMode.title
        case .clipboardHistory: EnableClipboardHistoryManagerTab.title
        case .pastePermission: "ペーストの確認が何度も出る"
        case .tips: "使い方を見る"
        case .contact: "お問い合わせ"
        case .contribution: "フィードバック"
        case .version: "バージョン"
        case .updateHistory: "更新履歴"
        case .urlScheme: "URL Scheme"
        case .privacyPolicy: "プライバシーポリシー"
        case .termsOfService: "利用規約"
        case .sourceCode: "GitHubでソースコードを見る"
        case .licenses: "オープンソースライセンス"
        }
    }

    private var keywords: [String] {
        switch self {
        case .japaneseLayout, .englishLayout: ["キーボードの種類", "レイアウト", "配列", "入力方式", "フリック", "ローマ字", "にほんご", "えいご", "layout", "flick", "qwerty"]
        case .flickPanels: ["ぱねる", "切り替え", "数字", "英字", "カナ", "123", "ABC", "あいう", "panel", "flick"]
        case .flickPanelLamps: ["らんぷ", "LED", "ライト", "光る", "色", "パネル", "切り替え", "lamp", "light"]
        case .flickOnly: ["ケータイ入力", "ガラケー", "トグル入力", "連打", "同じキー", "あいうえお", "multi-tap"]
        case .flickGuide: ["ふりっくがいど", "上下左右", "文字の表示", "向き", "ヒント", "guide", "hint"]
        case .flickSensitivity: ["かんど", "反応", "誤入力", "sensitivity"]
        case .qwertyNumberRow: ["すうじ", "123", "数字の段", "ローマ字", "高さ", "number row", "qwerty"]
        case .deleteKeyFlick: ["バックスペース", "全部消す", "全消し", "文節", "さくじょ", "delete", "backspace"]
        case .slideCursorMode: ["かーそる", "カーソルバー", "矢印", "ドラッグ", "スライド", "cursor"]
        case .flickNextCandidateKey: ["空白キー", "スペース", "じこうほ", "space", "flick"]
        case .qwertyNextCandidateKey: ["空白キー", "スペース", "じこうほ", "次候補", "確定入力", "英字", "英語", "space", "english", "qwerty"]
        case .liveConversion: ["自動変換", "らいぶへんかん", "live"]
        case .automaticCompletion: ["ライブ変換", "じどうかくてい", "live"]
        case .zenzai: ["ぜんざい", "AI", "ニューラル", "精度"]
        case .englishCandidate: ["英語変換", "えいたんご", "english"]
        case .typographyLetter: ["フォント", "太字", "タイポグラフィ", "そうしょく", "font"]
        case .learning: ["がくしゅう", "履歴", "learning"]
        case .learningReset: ["がくしゅう", "履歴", "消去", "削除", "reset"]
        case .userDictionary, .osUserDictionary: ["単語登録", "たんごとうろく", "じしょ", "dictionary"]
        case .dictionarySync: ["どうき", "クラウド", "共有", "バックアップ", "フォルダー", "iCloud Drive", "OneDrive", "Google ドライブ", "Google Drive", "ログイン", "Windows", "パソコン", "PC", "連絡先", "iOSのユーザ辞書", "sync"]
        case .contactImport: ["れんらくさき", "氏名", "人名", "知り合い", "フルアクセス", "contacts"]
        case .additionalDictionary: ["えもじ", "かおもじ", "特殊文字", "辞書", "emoji"]
        case .keyboardFont: ["書体", "字体", "ふぉんと", "ゴシック", "丸ゴシック", "等幅", "font", "typeface"] + KeyboardFont.allCases.compactMap(\.name)
        case .resultFontSize: ["フォント", "大きさ", "もじさいず", "font"]
        case .keySound: ["サウンド", "クリック音", "おと", "sound"]
        case .keyHaptics: ["バイブ", "触覚", "しんどう", "フルアクセス", "haptics"]
        case .oneHandedMode: ["かたて", "one-handed"]
        case .clipboardHistory, .pastePermission: ["クリップボード履歴", "コピー履歴", "ペースト", "りれき", "フルアクセス", "clipboard"]
        case .tips: ["ヘルプ", "説明", "つかいかた", "help"]
        case .contact, .contribution: ["質問", "連絡", "不具合", "要望", "バグ", "contact"]
        case .version, .updateHistory: ["アップデート", "変更点", "version"]
        case .urlScheme: ["URLスキーム"]
        case .privacyPolicy: ["個人情報", "privacy"]
        case .termsOfService: ["規約", "terms"]
        case .sourceCode, .licenses: ["オープンソース", "OSS", "ライセンス", "謝辞", "license"]
        }
    }

    var isChangeableInKeyboard: Bool {
        switch self {
        case .japaneseLayout, .englishLayout, .flickOnly, .flickGuide, .qwertyNumberRow, .deleteKeyFlick, .slideCursorMode,
             .flickNextCandidateKey, .qwertyNextCandidateKey,
             .liveConversion, .zenzai, .keySound:
            true
        default:
            false
        }
    }

    @MainActor func isAvailable(in configuration: KeyboardConfigurationState) -> Bool {
        switch self {
        case .flickPanels, .flickPanelLamps, .flickOnly, .flickGuide, .flickSensitivity, .flickNextCandidateKey:
            configuration.mayUse(.flick)
        case .qwertyNumberRow, .qwertyNextCandidateKey:
            configuration.mayUse(.qwerty)
        case .keyHaptics:
            SemiStaticStates.shared.hapticsAvailable
        case .pastePermission:
            configuration.hasFullAccess
        case .contribution:
            ExternalSubmission.isEnabled
        default:
            true
        }
    }

    @MainActor func matches(_ query: String, headings: [LocalizedStringResource]) -> Bool {
        let targets = (([title] + headings).map { String(localized: $0) } + keywords).map(Self.normalize)
        return query.split(whereSeparator: \.isWhitespace).allSatisfy { word in
            let word = Self.normalize(String(word))
            return targets.contains { $0.contains(word) }
        }
    }

    private static func normalize(_ text: String) -> String {
        text.folding(options: [.caseInsensitive, .widthInsensitive], locale: .current).toKatakana()
    }
}
