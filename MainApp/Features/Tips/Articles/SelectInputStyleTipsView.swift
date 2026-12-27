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
            if keyboardConfiguration.japaneseLayout == .qwerty || keyboardConfiguration.englishLayout == .qwerty {
                Section {
                    BoolSettingView(.qwertyNumberRow)
                }
            }
            Section("あわせて使える機能") {
                BoolSettingView(.liveConversion)
            }
        }
    }
}
