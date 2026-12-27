import AzooKeyUtils
import SwiftUI

/// Zenzaiのスイッチと、オンのときだけ出る優先度の選択。
@MainActor
struct ZenzaiSettingItemView: View {
    @State private var effort = SettingUpdater<ZenzaiEffortSettingKey>()
    @State private var enabled = SettingUpdater<EnableZenzai>()

    var body: some View {
        Group {
            Toggle(isOn: $enabled.value) {
                SettingLabel(title: EnableZenzai.title, explanation: EnableZenzai.explanation)
            }
            if enabled.value {
                Picker(selection: $effort.value) {
                    Text("速さ").tag(ZenzaiEffortSettingKey.Value.low)
                    Text("標準").tag(ZenzaiEffortSettingKey.Value.medium)
                    Text("精度").tag(ZenzaiEffortSettingKey.Value.high)
                } label: {
                    SettingLabel(title: ZenzaiEffortSettingKey.title, explanation: ZenzaiEffortSettingKey.explanation)
                }
            }
        }
        .onReloadSettings {
            effort.reload()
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
            Section("優先度の選び方") {
                Text("一部の端末では動作が重い場合があります。")
                Text("iPhone 15 Proより上位の端末では「標準」か「精度」でも快適に利用できます。")
                Text("それ以前の端末では、「速さ」を推奨します。")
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
