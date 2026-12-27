import AzooKeyUtils
import KeyboardViews
import SwiftUI

struct SelectInputStyleTipsView: View {
    @Environment(KeyboardConfigurationState.self) private var keyboardConfiguration

    var body: some View {
        TipsArticleView(.inputStyle) {
            Section {
                LanguageLayoutSettingView(.japaneseKeyboardLayout, language: .japanese)
            }
            Section {
                LanguageLayoutSettingView(.englishKeyboardLayout, language: .english)
            }
            if keyboardConfiguration.japaneseLayout == .flick || keyboardConfiguration.englishLayout == .flick {
                Section {
                    BoolSettingView(.flickOnly)
                }
            }
            Section("あわせて使える機能") {
                BoolSettingView(.liveConversion)
            }
        }
    }
}
