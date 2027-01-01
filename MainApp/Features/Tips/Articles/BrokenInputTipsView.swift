import AzooKeyUtils
import KeyboardViews
import SwiftUI

struct BrokenInputTipsView: View {
    var body: some View {
        TipsArticleView(.brokenInput) {
            Section {
                Text("アプリとの相性で、うまく入力できないことがあります。ライブ変換をオフにすると、入力中の書き換えが減り、直る場合があります。")
                BoolSettingView(.liveConversion)
            }
            Section {
                NavigationLink(value: TipsArticle.contact) {
                    Text("直らないときは報告する")
                }
            }
        }
    }
}
