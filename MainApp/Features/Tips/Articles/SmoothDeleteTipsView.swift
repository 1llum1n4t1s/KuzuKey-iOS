import AzooKeyUtils
import KeyboardViews
import SwiftUI

struct SmoothDeleteTipsView: View {
    var body: some View {
        TipsArticleView(.deleteSentence) {
            Section {
                TipsStep(nil, "削除キーを左へフリックすると、カーソルの前の1文節が消えます。続けてフリックすると、文節ごとに前へ消していきます。") {
                    TipsKeyFigure(.image("delete.left"), .flickLeft)
                }
                TipsStep(nil, "削除キーを上へフリックすると、入力欄の文字が全部消えます。") {
                    TipsKeyFigure(.image("delete.left"), .flickUp)
                }
            } footer: {
                Text("消しすぎたときは、消した直後にキーの上の左端へ出る、取り消しのボタンを押します。端末を振るか、入力欄を3本指で左へスワイプしても元に戻せます。")
            }
            Section {
                BoolSettingView(.deleteKeyFlick)
            } footer: {
                HiddenKeyboardChangesNote()
            }
        }
    }
}
