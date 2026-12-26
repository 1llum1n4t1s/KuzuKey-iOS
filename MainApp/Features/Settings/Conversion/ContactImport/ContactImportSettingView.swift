import AzooKeyUtils
import Contacts
import SwiftUI

@MainActor
struct ContactImportSettingView: View {
    @Environment(\.scenePhase) private var scenePhase
    @EnvironmentObject private var keyboardConfiguration: KeyboardConfigurationState
    @State private var setting = SettingUpdater<EnableContactImport>()
    @State private var authorization = CNContactStore.authorizationStatus(for: .contacts)

    var body: some View {
        Group {
            if !keyboardConfiguration.hasFullAccess {
                permissionRequired("使うには、「設定」アプリの「キーボード」でフルアクセスを許可してください。")
            } else if authorization == .restricted {
                permissionRequired("この端末では、連絡先の利用が制限されています。", canOpenSettings: false)
            } else if authorization != .authorized && authorization != .notDetermined {
                permissionRequired("使うには、「設定」アプリですべての連絡先へのアクセスを許可してください。")
            } else {
                Toggle(isOn: isOn) {
                    SettingLabel(title: EnableContactImport.title, explanation: EnableContactImport.explanation)
                }
            }
        }
        .onAppear {
            setting.reload()
            authorization = CNContactStore.authorizationStatus(for: .contacts)
        }
        .onChange(of: scenePhase) {
            authorization = CNContactStore.authorizationStatus(for: .contacts)
        }
    }

    private func permissionRequired(_ requirement: LocalizedStringResource, canOpenSettings: Bool = true) -> some View {
        PermissionRequiredSettingView(
            title: EnableContactImport.title,
            explanation: EnableContactImport.explanation,
            requirement: requirement,
            canOpenSettings: canOpenSettings
        )
    }

    // 許可がないと連絡先を読めないので、許可されているときだけオンとして扱う
    private var isOn: Binding<Bool> {
        Binding(get: { setting.value && authorization == .authorized }, set: { newValue in
            if newValue, authorization != .authorized {
                Task {
                    await requestAuthorization()
                }
            } else {
                setting.value = newValue
            }
        })
    }

    private func requestAuthorization() async {
        _ = try? await CNContactStore().requestAccess(for: .contacts)
        authorization = CNContactStore.authorizationStatus(for: .contacts)
        setting.value = authorization == .authorized
    }
}
