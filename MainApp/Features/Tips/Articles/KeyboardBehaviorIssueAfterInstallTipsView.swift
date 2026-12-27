import AzooKeyUtils
import KeyboardViews
import SwiftUI

struct KeyboardBehaviorIssueAfterInstallTipsView: View {
    var body: some View {
        TipsArticleView(.keyboardNotShown) {
            Section {
                TipsStep(1, "端末を再起動します。インストールした直後は、iOSのデータの更新が遅れて開かないことがあります。")
                TipsStep(2, "直らないときは、別のアプリで開くか試します。アプリによっては、追加したキーボードを使えないようにしています。")
            } footer: {
                Text("電話番号とパスワードの入力欄では、iOSが標準のキーボードに切り替えます。")
            }
        }
    }
}
