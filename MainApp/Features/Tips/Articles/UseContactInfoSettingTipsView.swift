import AzooKeyUtils
import KeyboardViews
import SwiftUI

struct UseContactInfoSettingTipsView: View {
    @Environment(KeyboardConfigurationState.self) private var keyboardConfiguration

    var body: some View {
        TipsArticleView(.contacts) {
            Section {
                ContactImportSettingView()
            } footer: {
                if keyboardConfiguration.hasFullAccess {
                    Text("オンにすると、連絡先の利用を確認する画面が出ます。「許可」を選んでください。")
                }
            }
            if !keyboardConfiguration.hasFullAccess {
                Section {
                    NavigationLink(value: TipsArticle.fullAccess) {
                        Text(TipsArticle.fullAccess.title)
                    }
                }
            }
        }
    }
}
