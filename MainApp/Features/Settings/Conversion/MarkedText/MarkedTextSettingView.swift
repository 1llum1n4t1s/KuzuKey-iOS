import AzooKeyUtils
import SwiftUI
import SwiftUIUtils

@MainActor
struct MarkedTextSettingView: View {
    @State private var setting = SettingUpdater<MarkedTextSettingKey>()

    var body: some View {
        Toggle(isOn: $setting.value.converted(forward: { $0 != .disabled }, backward: { $0 ? .enabled : .disabled })) {
            SettingLabel(title: MarkedTextSettingKey.title, explanation: MarkedTextSettingKey.explanation)
        }
        .onAppear {
            setting.reload()
        }
    }
}
