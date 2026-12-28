import Foundation

/// 設定画面の最初に並ぶ分類。
enum SettingsCategory: String, CaseIterable, Identifiable, Hashable {
    case inputMethod
    case conversion
    case dictionary
    case appearance
    case support

    struct Group: Identifiable {
        let title: LocalizedStringResource?
        let items: [SettingsItem]

        var id: SettingsItem? { items.first }
    }

    var id: Self { self }

    var title: LocalizedStringResource {
        switch self {
        case .inputMethod: "入力方法"
        case .conversion: "変換と学習"
        case .dictionary: "辞書"
        case .appearance: "見た目と操作感"
        case .support: "使い方とサポート"
        }
    }

    var summary: LocalizedStringResource {
        switch self {
        case .inputMethod: "フリックとローマ字の切り替え、キーの動作"
        case .conversion: "ライブ変換、Zenzai、変換候補、学習"
        case .dictionary: "単語の登録と同期、連絡先、絵文字と顔文字"
        case .appearance: "文字サイズ、音と振動、片手モード"
        case .support: "使い方、お問い合わせ、アプリの情報"
        }
    }

    var systemImage: String {
        switch self {
        case .inputMethod: "keyboard"
        case .conversion: "character.cursor.ibeam"
        case .dictionary: "character.book.closed"
        case .appearance: "textformat.size"
        case .support: "questionmark.circle"
        }
    }

    var groups: [Group] {
        switch self {
        case .inputMethod: [
            .init(title: nil, items: [.japaneseLayout]),
            .init(title: nil, items: [.englishLayout]),
            .init(title: "キーの動作", items: [.flickOnly, .flickGuide, .flickSensitivity, .qwertyNumberRow, .deleteKeyFlick, .nextCandidateKey])
        ]
        case .conversion: [
            .init(title: "ライブ変換", items: [.liveConversion, .automaticCompletion]),
            .init(title: "Zenzai", items: [.zenzai]),
            .init(title: "変換候補", items: [.englishCandidate, .typographyLetter]),
            .init(title: "学習", items: [.learning, .learningReset]),
            .init(title: "困ったとき", items: [.markedText])
        ]
        case .dictionary: [
            .init(title: "単語", items: [.userDictionary, .dictionarySync, .osUserDictionary, .contactImport]),
            .init(title: "絵文字と顔文字", items: [.additionalDictionary])
        ]
        case .appearance: [
            .init(title: "文字サイズ", items: [.resultFontSize]),
            .init(title: "音と振動", items: [.keySound, .keyHaptics]),
            .init(title: "片手モード", items: [.oneHandedMode]),
            .init(title: "コピーの履歴", items: [.clipboardHistory, .pastePermission])
        ]
        case .support: [
            .init(title: nil, items: [.tips, .contact, .contribution]),
            .init(title: "アプリの情報", items: [.version, .updateHistory, .urlScheme]),
            .init(title: "規約とライセンス", items: [.privacyPolicy, .termsOfService, .sourceCode, .licenses])
        ]
        }
    }
}
