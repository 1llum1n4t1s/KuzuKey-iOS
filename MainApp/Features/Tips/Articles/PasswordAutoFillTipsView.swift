import SwiftUI

struct PasswordAutoFillTipsView: View {
    var body: some View {
        TipsArticleView(.passwordAutoFill) {
            Section {
                TipsStep(1, "ログインの入力欄を長押しします。")
                TipsStep(2, "メニューから「自動入力」、「パスワード」の順に選びます。")
                TipsStep(3, "使うアカウントを選びます。")
            } footer: {
                Text("アプリやWebサイトによっては、メニューに「自動入力」が出ないことがあります。")
            }
            Section {
                TipsStep(1, "地球儀のキーを長押しして、「日本語」などの標準のキーボードを選びます。") {
                    TipsKeyFigure(.image("globe"), .longPress)
                }
                TipsStep(2, "iOSの標準のキーボードの上に出る、保存したアカウントか「パスワード」を押します。")
                TipsStep(3, "地球儀のキーを長押しして、KuzuKeyに戻します。") {
                    TipsKeyFigure(.image("globe"), .longPress)
                }
            } header: {
                Text("メニューに「自動入力」が出ないとき")
            } footer: {
                Text("保存したパスワードをキーの上に出せるのは、iOSの標準のキーボードだけです。KuzuKeyがパスワードを受け取ることはありません。")
            }
        }
    }
}
