import AzooKeyUtils
import KeyboardViews
import SwiftUI

struct CursorMoveTipsView: View {
    var body: some View {
        TipsArticleView(.cursor) {
            Section {
                TipsStep(1, "「空白」を長押しします。") {
                    TipsKeyFigure(.text("空白"), .longPress)
                }
                TipsStep(2, "押したまま左右に滑らせると、滑らせた向きにカーソルが動きます。指を離すと終わります。")
            }
            Section {
                Text("何も入力していないときは、キーの上に並ぶ左右の矢印のボタンでも動かせます。押すとカーソルバーが出ます。バーをなぞるか、両端の矢印を押すと動きます。右端の×で閉じます。")
                Text("設定「スライドで動かす」をオンにすると、左右の矢印のボタンも、触れている間だけ滑らせて動かす形になります。")
            }
        }
    }
}
