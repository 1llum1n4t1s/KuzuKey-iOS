import AzooKeyUtils
import KeyboardViews
import SwiftUI

struct KanjiLargeTextTipsView: View {
    var body: some View {
        TipsArticleView(.largeText) {
            Section {
                TipsStep(1, "見たい文字を入力して、キーの上に出た変換候補を長押しします。") {
                    TipsKeyFigure(.text("魑魅魍魎"), .longPress)
                }
                TipsStep(2, "「大きな文字で表示」を押します。")
                TipsStep(3, "はみ出した文字は、横にスクロールすると見られます。")
            } footer: {
                Text("文字はヒラギノ明朝で表示します。手書きの字の形とは違うことがあります。")
            }
        }
    }
}
