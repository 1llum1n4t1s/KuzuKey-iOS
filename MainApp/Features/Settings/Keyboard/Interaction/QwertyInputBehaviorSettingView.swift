import AzooKeyUtils
import SwiftUI

@MainActor
struct QwertyInputBehaviorSettingView: View {
    @State private var setting = SettingUpdater<UseQwertyNextCandidateKey>()

    var body: some View {
        Picker(selection: $setting.value) {
            Text("確定入力").tag(false)
            Text("次候補").tag(true)
        } label: {
            SettingLabel(title: SettingsItem.qwertyNextCandidateKey.title, explanation: UseQwertyNextCandidateKey.explanation)
        }
        .onAppear {
            setting.reload()
        }
    }
}
