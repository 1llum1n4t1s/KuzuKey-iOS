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
            TipsStep(nil, "シフトキーを長押しするか、続けて2回押します。") {
                TipsKeyFigure(.image("shift"), .longPress)
                TipsKeyFigure(.image("shift"), .doublePress)
            }
        }
    }
}
