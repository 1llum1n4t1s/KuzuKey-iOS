import SwiftUI

/// 設定の名前と、変えると何が起きるかの説明。
struct SettingLabel: View {
    let title: LocalizedStringResource
    let explanation: LocalizedStringResource

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
            Text(explanation)
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        .fixedSize(horizontal: false, vertical: true)
    }
}

/// 権限が足りないときに、スイッチの代わりに出す案内。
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
