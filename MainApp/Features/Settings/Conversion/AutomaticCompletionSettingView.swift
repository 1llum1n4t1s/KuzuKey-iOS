import AzooKeyUtils
import SwiftUI

@MainActor
struct AutomaticCompletionSettingView: View {
    @State private var setting = SettingUpdater<AutomaticCompletionStrengthKey>()

    var body: some View {
        Picker(selection: $setting.value) {
            Text("しない").tag(AutomaticCompletionStrengthKey.Value.disabled)
            Text("ゆっくり").tag(AutomaticCompletionStrengthKey.Value.weak)
            Text("普通").tag(AutomaticCompletionStrengthKey.Value.normal)
            Text("少し速い").tag(AutomaticCompletionStrengthKey.Value.strong)
            Text("速い").tag(AutomaticCompletionStrengthKey.Value.ultrastrong)
        } label: {
            SettingLabel(title: AutomaticCompletionStrengthKey.title, explanation: AutomaticCompletionStrengthKey.explanation)
        }
        .onAppear {
            setting.reload()
        }
    }
}
