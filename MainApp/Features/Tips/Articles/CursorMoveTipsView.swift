import AzooKeyUtils
import KeyboardViews
import SwiftUI

struct CursorMoveTipsView: View {
    var body: some View {
        TipsArticleView(.cursor) {
            Section {
                TipsStep(1, "「空白」を長押しします。キーの上にカーソルバーが出ます。フリック入力では、文字を打っていないときに左上のキーを押しても出ます。") {
                    TipsKeyFigure(.text("空白"), .longPress)
                }
                TipsStep(2, "バーを左右になぞると、カーソルが動きます。")
                TipsStep(3, "両端の矢印を押すと、1文字ずつ動きます。") {
                    TipsKeyFigure(.image("chevron.left.2"), .press)
                }
            } footer: {
                Text("右端の×を押すか、文字を入れるか消すと、バーは閉じます。何も入力していないときは、キーの上に並ぶ左右の矢印のボタンでも出せます。")
            }
            Section {
                Text("設定「スライドで動かす」をオンにすると、カーソル移動のボタンに触れたまま左右に滑らせて動かせます。")
            }
        }
    }
}
