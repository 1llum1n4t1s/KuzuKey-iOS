import AzooKeyUtils
import KeyboardViews
import SwiftUI

@MainActor
struct FlickPanelsSettingView: View {
    @State private var setting = SettingUpdater<FlickPanelsSetting>()

    private func title(of panel: FlickPanel) -> LocalizedStringKey {
        switch panel {
        case .japanese: "カナ（あいう）"
        case .english: "英字（ABC）"
        case .numbers: "数字（123）"
        }
    }

    private func isUsed(_ panel: FlickPanel) -> Binding<Bool> {
        Binding(
            get: { setting.value.contains(panel) },
            set: { isUsed in
                var panels: Set<FlickPanel> = setting.value
                if isUsed {
                    panels.insert(panel)
                } else {
                    panels.remove(panel)
                }
                if !panels.isEmpty {
                    setting.value = panels
                }
            }
        )
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            SettingLabel(title: FlickPanelsSetting.title, explanation: FlickPanelsSetting.explanation)
            ForEach(FlickPanel.allCases, id: \.self) { panel in
                Toggle(title(of: panel), isOn: isUsed(panel))
                    .disabled(setting.value == [panel])
            }
        }
        .onReloadSettings {
            setting.reload()
        }
    }
}
