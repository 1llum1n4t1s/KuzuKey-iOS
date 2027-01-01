import SwiftUI

struct SettingLabel: View {
    let title: LocalizedStringResource
    let explanation: LocalizedStringResource

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
            Text(explanation)
                .explanationTextStyle()
        }
        .fixedSize(horizontal: false, vertical: true)
    }
}

struct PermissionRequiredSettingView: View {
    @Environment(\.openURL) private var openURL

    let title: LocalizedStringResource
    let explanation: LocalizedStringResource
    let requirement: LocalizedStringResource
    var canOpenSettings = true

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            SettingLabel(title: title, explanation: explanation)
            Label {
                Text(requirement)
            } icon: {
                Image(systemName: "lock.fill")
            }
            .font(.footnote)
            if canOpenSettings {
                Button("「設定」アプリを開く") {
                    if let url = URL(string: UIApplication.openSettingsURLString) {
                        openURL(url)
                    }
                }
                .buttonStyle(.bordered)
                .controlSize(.large)
            }
        }
    }
}
