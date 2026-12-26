import AzooKeyUtils
import SwiftUI

@MainActor
struct BoolSettingView<SettingKey: BoolKeyboardSettingKey>: View {
    @Environment(KeyboardConfigurationState.self) private var keyboardConfiguration
    @State private var setting: SettingUpdater<SettingKey>

    init(_ key: SettingKey) {
        self._setting = State(initialValue: .init())
    }

    var body: some View {
        if SettingKey.requireFullAccess && !keyboardConfiguration.hasFullAccess {
            PermissionRequiredSettingView(
                title: SettingKey.title,
                explanation: SettingKey.explanation,
                requirement: "使うには、「設定」アプリの「キーボード」でフルアクセスを許可してください。"
            )
        } else {
            Toggle(isOn: $setting.value) {
                SettingLabel(title: SettingKey.title, explanation: SettingKey.explanation)
            }
            .onReloadSettings {
                setting.reload()
            }
        }
    }
}
