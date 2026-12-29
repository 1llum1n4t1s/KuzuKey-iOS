import AzooKeyUtils
import KeyboardViews
import SwiftUI

struct SmoothDeleteTipsView: View {
    var body: some View {
        TipsArticleView(.deleteSentence) {
            Section {
                TipsStep(nil, "削除キーを押したまま左へ滑らせると、消す範囲が文節ごとに広がり、キーの上に見本が出ます。右へ戻すと範囲が狭まり、指を離すと消えます。素早く左へ払うと、1文節だけ消えます。") {
                    TipsKeyFigure(.image("delete.left"), .flickLeft)
                }
                TipsStep(nil, "削除キーを押したまま、上に出る「全部」へ滑らせて指を離すと、入力欄の文字が全部消えます。素早く上へ払っても消えます。") {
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
