import AzooKeyUtils
import KeyboardViews
import SwiftUI

/// 「使い方」に並ぶ記事。一覧の行と記事の題は、どちらもここから作る。
enum TipsArticle: String, Hashable, Identifiable {
    case inputStyle, fullAccess
    case cursor, deleteSentence, space, capsLock, emoji, passwordAutoFill
    case keyboardSize, largeText
    case zenzai, dateTime, contacts
    case keyboardNotShown, brokenInput, pasteDialog, contact

    struct Group: Identifiable {
        let title: LocalizedStringResource
        let articles: [TipsArticle]

        var id: TipsArticle? { articles.first }
    }

    static let groups: [Group] = [
        .init(title: "はじめに", articles: [.inputStyle, .fullAccess]),
        .init(title: "打つ・直す", articles: [.cursor, .deleteSentence, .space, .capsLock, .emoji, .passwordAutoFill]),
        .init(title: "見やすくする", articles: [.keyboardSize, .largeText]),
        .init(title: "変換を便利にする", articles: [.zenzai, .dateTime, .contacts]),
        .init(title: "困ったときは", articles: [.keyboardNotShown, .brokenInput, .pasteDialog, .contact])
    ]

    var id: Self { self }

    var title: LocalizedStringResource {
        switch self {
        case .inputStyle: "入力方法を選ぶ"
        case .fullAccess: "フルアクセスでできること"
        case .cursor: "カーソルを動かす"
        case .deleteSentence: "まとめて消す"
        case .space: "空白とタブを打ち分ける"
        case .capsLock: "大文字に固定する"
        case .emoji: "絵文字と記号を入れる"
        case .passwordAutoFill: "保存したパスワードを入れる"
        case .keyboardSize: "大きさを変える・片手で使う"
        case .largeText: "文字を大きく見る"
        case .zenzai: "Zenzaiで変換する"
        case .dateTime: "今日の日付や時刻を入れる"
        case .contacts: "連絡先の名前を変換に出す"
        case .keyboardNotShown: "キーボードが開かない"
        case .brokenInput: "入力がおかしくなる"
        case .pasteDialog: "ペーストの確認が何度も出る"
        case .contact: "不具合の報告・要望"
        }
    }

    /// 記事を開かなくても操作が分かるように、一覧にはやり方を先に書く。
    @MainActor func summary(in configuration: KeyboardConfigurationState) -> LocalizedStringResource {
        switch self {
        case .inputStyle: "フリックかローマ字を、日本語と英語で別々に選べます"
        case .fullAccess: "振動、コピーの履歴、連絡先、iOSのユーザ辞書"
        case .cursor: "「空白」を長押し"
        case .deleteSentence: "削除キーを左か上へフリック"
        case .space: "「空白」を上・右・下へフリック"
        case .capsLock where !configuration.hasFullAccess: "「a/A」かシフトキーを上へフリック"
        case .capsLock: configuration.englishLayout == .flick ? "「a/A」を上へフリック" : "シフトキーを上へフリック"
        case .emoji: "顔のマークか「記号」のボタンを押す"
        case .passwordAutoFill: "入力欄を長押しして「自動入力」を選ぶ"
        case .keyboardSize: "設定ボタンを押し、「大きさと音」を選ぶ"
        case .largeText: "変換候補を長押し"
        case .zenzai: "端末の中のAIが、文脈に合わせて変換します"
        case .dateTime: "「きょう」などと入力して、候補から選ぶ"
        case .contacts: "家族や友人の名前を候補に出します"
        case .keyboardNotShown: "インストールした直後や、一部のアプリで"
        case .brokenInput: "一部のアプリで、うまく入力できない"
        case .pasteDialog: "「設定」アプリで許可すると出なくなります"
        case .contact: "GitHubで受け付けています"
        }
    }

    var systemImage: String {
        switch self {
        case .inputStyle: "keyboard"
        case .fullAccess: "lock.open"
        case .cursor: "arrow.left.and.right"
        case .deleteSentence: "delete.left"
        case .space: "space"
        case .capsLock: "capslock"
        case .emoji: "face.smiling"
        case .passwordAutoFill: "key"
        case .keyboardSize: "aspectratio"
        case .largeText: "plus.magnifyingglass"
        case .zenzai: "sparkles"
        case .dateTime: "calendar"
        case .contacts: "person.crop.circle"
        case .keyboardNotShown: "keyboard.badge.eye"
        case .brokenInput: "exclamationmark.bubble"
        case .pasteDialog: "doc.on.clipboard"
        case .contact: "envelope"
        }
    }

    /// 今の入力方法や権限では起きない話は出さない。
    @MainActor func isAvailable(in configuration: KeyboardConfigurationState) -> Bool {
        switch self {
        case .pasteDialog:
            configuration.hasFullAccess
        default:
            true
        }
    }
}
