import AzooKeyUtils
import KeyboardViews
import SwiftUI

struct CapsLockTipsView: View {
    @Environment(KeyboardConfigurationState.self) private var keyboardConfiguration

    var body: some View {
        TipsArticleView(.capsLock) {
            if keyboardConfiguration.englishLayout == .flick {
                flick
                qwerty
            } else {
                qwerty
                flick
            }
            Section("解除する") {
                Text("固定している間は、キーの表示が\(Image(systemName: "capslock.fill"))に変わります。もう一度押すと解除します。")
                TipsStep(nil, "シフトキーは、下へフリックしても解除できます。次の1文字だけを大文字にする状態も取り消します。") {
                    TipsKeyFigure(.image("shift"), .flickDown)
                }
            }
        }
    }

    private var flick: some View {
        Section("フリック入力") {
            TipsStep(nil, "英語のキーボードで「a/A」を上へフリックします。") {
                TipsKeyFigure(.text("a/A"), .flickUp)
            }
        }
    }

    private var qwerty: some View {
        Section("ローマ字入力") {
            TipsStep(nil, "英語のキーボードで、シフトキーを上へフリックするか、続けて2回押します。長押しでも固定できます。") {
                TipsKeyFigure(.image("shift"), .flickUp)
                TipsKeyFigure(.image("shift"), .doublePress)
            }
        }
    }
}
