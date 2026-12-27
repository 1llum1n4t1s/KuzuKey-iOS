import AzooKeyUtils
import KeyboardViews
import SwiftUI

struct UseMarkedTextTipsView: View {
    var body: some View {
        TipsArticleView(.brokenInput) {
            Section {
                Text("アプリとの相性で、うまく入力できないことがあります。次の設定をオンにすると直る場合があります。")
                MarkedTextSettingView()
            }
            Section {
                NavigationLink(value: TipsArticle.contact) {
                    Text("直らないときは報告する")
                }
            }
        }
    }
}
