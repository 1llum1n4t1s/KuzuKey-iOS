import AzooKeyUtils
import KeyboardViews
import SwiftUI

struct OneHandedModeTipsView: View {
    var body: some View {
        TipsArticleView(.keyboardSize) {
            Section {
                TipsStep(1, "何も入力していないときに、キーの上に並ぶ設定ボタンを押します。") {
                    TipsKeyFigure(.image("gearshape"), .press)
                }
                TipsStep(2, "「大きさと音」を選び、「キーボードの大きさを変える」を押します。")
                TipsStep(3, "枠の左右の端をドラッグすると幅が、上の端をドラッグすると高さが変わります。枠の中をドラッグすると、位置が動きます。")
                TipsStep(4, "「完了」を押すと、その大きさで使えます。")
            } footer: {
                Text("「リセット」を押すと、最初の大きさに戻ります。")
            }
            Section {
                TipsStep(1, "サイズ変更の画面で、寄せたい側のボタンを押します。") {
                    TipsKeyFigure(.image("keyboard.onehanded.left"), .press)
                }
                TipsStep(2, "両手用に戻すときは、空いた側に出るボタンを押します。") {
                    TipsKeyFigure(.image("arrow.up.backward.and.arrow.down.forward"), .press)
                }
            } header: {
                Text("片手で使う")
            }
            Section("関連する設定") {
                BoolSettingView(.hideResetButtonInOneHandedMode)
            }
        }
    }
}
