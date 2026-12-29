import SwiftUI

struct SpaceKeyTipsView: View {
    var body: some View {
        TipsArticleView(.space) {
            Section {
                TipsStep(nil, "全角の空白を入れます。") {
                    TipsKeyFigure(.text("空白"), .flickUp)
                }
                TipsStep(nil, "半角の空白を入れます。キーが「次候補」に変わっている間も使えます。") {
                    TipsKeyFigure(.text("空白"), .flickRight)
                }
                TipsStep(nil, "タブ文字を入れます。") {
                    TipsKeyFigure(.text("空白"), .flickDown)
                }
            } footer: {
                Text("フリック入力でもローマ字入力でも同じです。「空白」を押すだけなら、半角の空白が入ります。")
            }
            Section("左へフリック") {
                Text("変換候補を選んでいる間は、1つ前の候補に戻ります。フリック入力では、それ以外のときにカーソルが左へ動きます。")
            }
        }
    }
}
