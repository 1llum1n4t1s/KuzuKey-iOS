import SwiftUI

struct PasswordAutoFillTipsView: View {
    var body: some View {
        TipsArticleView(.passwordAutoFill) {
            Section {
                TipsStep(1, "ログインの入力欄で、キーの上に並ぶ鍵のボタンを押します。次のキーボードに切り替わります。") {
                    TipsKeyFigure(.image("key"), .press)
                }
                TipsStep(2, "iOSの標準のキーボードの上に出る、保存したアカウントか「パスワード」を押します。")
                TipsStep(3, "地球儀のキーを長押しして、KuzuKeyに戻します。") {
                    TipsKeyFigure(.image("globe"), .longPress)
                }
            } footer: {
                Text("絵文字などのキーボードに切り替わったときは、地球儀のキーを長押しして「日本語」などの標準のキーボードを選びます。")
            }
            Section {
                Text("入力欄を長押しして「自動入力」、「パスワード」の順に選びます。")
            } header: {
                Text("キーボードを切り替えずに入れる")
            } footer: {
                Text("アプリやWebサイトによっては、メニューに「自動入力」が出ないことがあります。")
            }
            Section("キーボードが切り替わる理由") {
                Text("保存したパスワードをキーの上に出せるのは、iOSの標準のキーボードだけです。KuzuKeyがパスワードを受け取ることはありません。")
            }
        }
    }
}
