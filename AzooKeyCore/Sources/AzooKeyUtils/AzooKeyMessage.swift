//
//  AzooKeyMessage.swift
//  azooKey
//
//  Created by β α on 2023/07/22.
//  Copyright © 2023 DevEn3. All rights reserved.
//

import Foundation
import KeyboardViews

public enum MessageIdentifier: String, CaseIterable, MessageIdentifierProtocol {
    case mock = "mock_alert_2022_09_16_03"
    case ver3_0_zenzai_introduction = "ver3.0_zenzai_introduction"
    case iOS26_4_new_emoji = "iOS_26_4_new_emoji_commit"                    // MARK: frozen
    case iOS18_4_new_emoji = "iOS_18_4_new_emoji_commit"                    // MARK: frozen
    case ver1_9_user_dictionary_update = "ver1_9_user_dictionary_update_release" // MARK: frozen

    // MARK: 過去にプロダクションで用いていたメッセージID
    // ver1_9_user_dictionary_updateが実行されれば不要になるので、この宣言は削除
    // case ver1_5_update_loudstxt = "ver1_5_update_loudstxt"           // MARK: frozen
    // 対応するiOSの下限を上げて不要になったので、これらの宣言は削除
    // case iOS17_4_new_emoji = "iOS_17_4_new_emoji_commit"                    // MARK: frozen
    // case iOS16_4_new_emoji = "iOS_16_4_new_emoji_commit"                    // MARK: frozen
    // case iOS14_5_new_emoji = "iOS_14_5_new_emoji_fixed_ver_1_6_1"    // MARK: frozen
    // case iOS15_4_new_emoji = "iOS_15_4_new_emoji"                    // MARK: frozen
    // 新機能の紹介も削除
    // case liveconversion_introduction = "liveconversion_introduction" // MARK: frozen
    // case ver1_8_autocomplete_introduction = "ver1_8_autocomplete_introduction" // MARK: frozen

    public var key: String {
        self.rawValue + "_status"
    }

    public var needUsingContainerApp: Bool {
        switch self {
        case .ver1_9_user_dictionary_update:
            return true
        case .iOS26_4_new_emoji, .iOS18_4_new_emoji, .mock, .ver3_0_zenzai_introduction:
            return false
        }
    }

    public var id: String {
        self.rawValue
    }
}

public enum AzooKeyMessageProvider: ApplicationSpecificKeyboardViewMessageProvider {
    public typealias MessageID = MessageIdentifier

    public static var userDefaults: UserDefaults { UserDefaults(suiteName: SharedStore.appGroupKey)! }

    public static var messages: [MessageData<MessageIdentifier>] {
        [
            MessageData(
                id: .ver3_0_zenzai_introduction,
                title: "Zenzaiを導入しました",
                description: "ニューラル言語モデルを用いた最先端の高精度なかな漢字変換システム「Zenzai」を設定から有効化できます。",
                button: .two(primary: .openContainerURL(text: "設定する", url: "kuzukey://settings/zenzai", autoDone: true), secondary: .later),
                precondition: {
                    true
                },
                silentDoneCondition: {
                    EnableZenzai.value
                },
                containerAppShouldMakeItDone: { false }
            ),
            MessageData(
                id: .iOS26_4_new_emoji,
                title: "お知らせ",
                description: "iOS26.4で「🫈 (イエティ)」「🫪 (ゆがんだ顔)」「🫯 (土煙)」などの新しい絵文字が追加されました。本体アプリを開き、データを更新しますか？",
                button: .two(primary: .openContainerURL(text: "更新", url: "kuzukey://", autoDone: false), secondary: .later),
                precondition: {
                    if #available(iOS 26.4, *) {
                        return true
                    } else {
                        return false
                    }
                },
                silentDoneCondition: {
                    // 辞書の作り直しは本体アプリの起動時に自動で行う
                    true
                },
                containerAppShouldMakeItDone: { false }
            ),
            MessageData(
                id: .iOS18_4_new_emoji,
                title: "お知らせ",
                description: "iOS18.4で「🫩 (眠そうな顔)」「🫆 (指紋)」「🫟 (飛び散った液体)」などの新しい絵文字が追加されました。本体アプリを開き、データを更新しますか？",
                button: .two(primary: .openContainerURL(text: "更新", url: "kuzukey://", autoDone: false), secondary: .later),
                precondition: {
                    if #available(iOS 18.4, *) {
                        return true
                    } else {
                        return false
                    }
                },
                silentDoneCondition: {
                    // 辞書の作り直しは本体アプリの起動時に自動で行う
                    true
                },
                containerAppShouldMakeItDone: { false }
            ),
            MessageData(
                id: .ver1_9_user_dictionary_update,
                title: "お願い",
                description: "内部データの更新のため本体アプリを開いてください。\n更新は数秒で終わります。",
                button: .one(.openContainerURL(text: "更新", url: "kuzukey://", autoDone: false)),
                precondition: {
                    // ユーザ辞書に登録があるのが条件。
                    let directoryPath = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: SharedStore.appGroupKey)!
                    let binaryFilePath = directoryPath.appendingPathComponent("user.louds", isDirectory: false).path
                    return FileManager.default.fileExists(atPath: binaryFilePath)
                },
                silentDoneCondition: {
                    // 辞書の作り直しは本体アプリの起動時に自動で行う
                    true
                },
                containerAppShouldMakeItDone: {
                    // ユーザ辞書に登録がない場合はDoneにして良い。
                    let directoryPath = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: SharedStore.appGroupKey)!
                    let binaryFilePath = directoryPath.appendingPathComponent("user.louds", isDirectory: false).path
                    return !FileManager.default.fileExists(atPath: binaryFilePath)
                }
            ),
        ]
    }
}

public extension MessageManager where ID == MessageIdentifier {
    @MainActor init() {
        self.init(necessaryMessages: AzooKeyMessageProvider.messages, userDefaults: UserDefaults(suiteName: SharedStore.appGroupKey)!)
    }
}
