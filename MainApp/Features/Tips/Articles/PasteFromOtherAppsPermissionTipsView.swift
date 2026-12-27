import AzooKeyUtils
import KeyboardViews
import SwiftUI

struct PasteFromOtherAppsPermissionTipsView: View {
    @Environment(\.openURL) private var openURL

    var body: some View {
        TipsArticleView(.pasteDialog) {
            Section {
                TipsStep(1, "「設定」アプリでKuzuKeyの画面を開きます。")
                TipsStep(2, "「ほかのAppからペースト」を押し、「許可」を選びます。")
                if let url = URL(string: UIApplication.openSettingsURLString) {
                    Button("「設定」アプリを開く") {
                        openURL(url)
                    }
                }
            }
            Section("確認が出る理由") {
                Text("「コピーの履歴を残す」がオンのとき、KuzuKeyは履歴に残すためにクリップボードを定期的に確認します。ペーストボタンを使うときにも読み取ります。")
                Text("「コピーの履歴を残す」がオフなら、定期的な確認はしません。読み取った内容は、アプリの中だけで使います。")
            }
        }
    }
}
