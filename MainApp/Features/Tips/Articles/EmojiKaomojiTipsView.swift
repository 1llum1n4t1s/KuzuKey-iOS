import AzooKeyUtils
import KeyboardViews
import SwiftUI

struct EmojiKaomojiTipsView: View {
    var body: some View {
        TipsArticleView(.emoji) {
            Section {
                TipsStep(1, "キーボードの左下にある顔のキーを押します。") {
                    TipsKeyFigure(.image("face.smiling"), .press)
                }
                TipsStep(2, "一番下の「絵文字」「記号」で、一覧を切り替えます。")
                TipsStep(3, "左下の「あいう」などのキーで、元のキーボードに戻ります。")
            } header: {
                Text("一覧から選ぶ")
            } footer: {
                Text("左下が地球儀のキーのときは、キーの上に並ぶ顔のボタンを押します。")
            }
            Section("変換候補に出す") {
                Text("読みを入力したときに、絵文字や顔文字を候補に出せます。")
                NavigationLink("絵文字と顔文字の設定") {
                    AdditionalDictManageView()
                }
            }
        }
    }
}
