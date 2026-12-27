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
            if keyboardConfiguration.mayUse(.flick) {
                Section {
                    BoolSettingView(.flickOnly)
                }
            }
            if keyboardConfiguration.mayUse(.qwerty) {
                Section {
                    BoolSettingView(.qwertyNumberRow)
                }
            }
            Section {
                BoolSettingView(.liveConversion)
            } header: {
                Text("あわせて使える機能")
            } footer: {
                HiddenKeyboardChangesNote()
            }
        }
    }
}
