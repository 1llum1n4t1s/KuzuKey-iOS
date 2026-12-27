import AzooKeyUtils
import KeyboardViews
import SwiftUI

struct SmoothDeleteTipsView: View {
    var body: some View {
        TipsArticleView(.deleteSentence) {
            Section {
                TipsStep(nil, "フリック入力のキーボードで、削除キーを左へフリックします。カーソルの前の、直前の句読点か改行までが消えます。") {
                    TipsKeyFigure(.image("delete.left"), .flickLeft)
                }
            } footer: {
                Text("消しすぎたときは、消した直後にキーの上の左端へ出る、取り消しのボタンを押します。端末を振るか、入力欄を3本指で左へスワイプしても元に戻せます。")
            }
        }
    }
}
