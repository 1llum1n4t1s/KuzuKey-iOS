import AzooKeyUtils
import KeyboardViews
import SwiftUI

struct SelectInputStyleTipsView: View {
    var body: some View {
        TipsArticleView(.inputStyle) {
            Section {
                LanguageLayoutSettingView(.japaneseKeyboardLayout, language: .japanese)
            }
            Section {
                LanguageLayoutSettingView(.englishKeyboardLayout, language: .english)
            } footer: {
                Text("同じキーを何度か押して文字を選ぶ、携帯電話式の入力には対応していません。")
            }
            Section("あわせて使える機能") {
                BoolSettingView(.liveConversion)
            }
        }
    }
}
