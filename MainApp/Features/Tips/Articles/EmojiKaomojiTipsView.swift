import AzooKeyUtils
import KeyboardViews
import SwiftUI

struct EmojiKaomojiTipsView: View {
    var body: some View {
        TipsArticleView(.emoji) {
            Section {
                TipsStep(1, "キーの上に並ぶ顔のボタンを押すと絵文字、「記号」を押すと記号の一覧が開きます。") {
                    TipsKeyFigure(.image("face.smiling"), .press)
                }
                TipsStep(2, "「(^^)」を押すと、顔文字の一覧が開きます。")
                TipsStep(3, "同じボタンをもう一度押すと、元のキーボードに戻ります。")
                TipsStep(4, "キーの上に並ぶボタンを長押しすると、並べ替え、追加、削除ができます。")
            } header: {
                Text("一覧から選ぶ")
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
