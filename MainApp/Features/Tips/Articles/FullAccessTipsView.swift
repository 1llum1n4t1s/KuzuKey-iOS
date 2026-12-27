import AzooKeyUtils
import KeyboardViews
import SwiftUI

struct FullAccessTipsView: View {
    @Environment(\.openURL) private var openURL
    @Environment(KeyboardConfigurationState.self) private var keyboardConfiguration

    var body: some View {
        TipsArticleView(.fullAccess) {
            Section {
                if keyboardConfiguration.hasFullAccess {
                    Text("フルアクセスを許可しなくても、文字の入力と変換はすべて使えます。")
                } else {
                    Text("フルアクセスを許可しなくても、文字の入力と変換はすべて使えます。下の機能を使わないなら、オフのままにしてください。")
                }
                if let url = URL(string: UIApplication.openSettingsURLString) {
                    Button("「設定」アプリを開く") {
                        openURL(url)
                    }
                }
            } header: {
                Text(keyboardConfiguration.hasFullAccess ? "今はオンです" : "今はオフです")
            } footer: {
                Text("許可しただけでは、キーボードの動きは変わりません。いつでもオフに戻せます。")
            }
            Section("フルアクセスが必要な機能") {
                if keyboardConfiguration.hasFullAccess {
                    settings
                } else {
                    features
                }
            }
            Section("プライバシー") {
                Text("オンにするときにiOSが出す警告は、すべてのキーボードアプリで同じものです。")
                Text("KuzuKeyは、同意なく個人情報を外部に送信したり、保存したりしません。")
                FallbackLink("KuzuKeyのソースコードを閲覧する", destination: URL(string: "https://github.com/1llum1n4t1s/KuzuKey-iOS")!)
                FallbackLink("Appleによるフルアクセスの説明（英語）", destination: URL(string: "https://developer.apple.com/documentation/uikit/keyboards_and_input/creating_a_custom_keyboard/configuring_open_access_for_a_custom_keyboard")!)
            }
        }
    }

    private var usesFlick: Bool {
        keyboardConfiguration.japaneseLayout == .flick || keyboardConfiguration.englishLayout == .flick
    }

    @ViewBuilder
    private var settings: some View {
        if SemiStaticStates.shared.hapticsAvailable {
            BoolSettingView(.enableKeyHaptics)
        }
        if usesFlick {
            BoolSettingView(.enablePasteButton)
        }
        BoolSettingView(.enableClipboardHistoryManagerTab)
        ContactImportSettingView()
    }

    // 許可するまでは変えられないので、同じ案内を項目ごとに繰り返さず、何ができるかだけを見せる
    @ViewBuilder
    private var features: some View {
        if SemiStaticStates.shared.hapticsAvailable {
            SettingLabel(title: EnableKeyHaptics.title, explanation: EnableKeyHaptics.explanation)
        }
        if usesFlick {
            SettingLabel(title: EnablePasteButton.title, explanation: EnablePasteButton.explanation)
        }
        SettingLabel(title: EnableClipboardHistoryManagerTab.title, explanation: EnableClipboardHistoryManagerTab.explanation)
        SettingLabel(title: EnableContactImport.title, explanation: EnableContactImport.explanation)
    }
}
