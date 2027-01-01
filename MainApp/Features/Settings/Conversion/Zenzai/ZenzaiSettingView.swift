import AzooKeyUtils
import SwiftUI

/// Zenzaiのスイッチ。
@MainActor
struct ZenzaiSettingItemView: View {
    @State private var enabled = SettingUpdater<EnableZenzai>()

    var body: some View {
        Toggle(isOn: $enabled.value) {
            SettingLabel(title: EnableZenzai.title, explanation: EnableZenzai.explanation)
        }
        .onReloadSettings {
            enabled.reload()
        }
    }
}

struct ZenzaiSettingView: View {
    /// 「使い方」から開いたときは、一覧の行と同じ題にする
    var title: LocalizedStringResource = "Zenzai"

    var body: some View {
        Form {
            Section {
                ZenzaiSettingItemView()
            } footer: {
                HiddenKeyboardChangesNote()
            }
            Section("Zenzaiについて") {
                Text("「Zenzai」はazooKeyの新しいかな漢字変換システムです。")
                Text("ニューラル言語モデルを用いることで、高精度な変換と文脈の理解を実現しました。")
            }
            Section("Zenzaiの安全性について") {
                Text("Zenzaiはインターネット接続を一切要さず、デバイスの中だけで使用できます。")
                Text("このため、フルアクセスは不要で、プライバシーは完全に守られます。")
            }
            Section("Zenzaiの機能的制約について") {
                Text("ユーザ辞書や学習については十分に動作しない場合があります。")
                Text("入力誤り訂正についても現在サポートしていません。")
            }
        }
        .navigationTitle(Text(title))
        .navigationBarTitleDisplayMode(.inline)
    }
}
