import AzooKeyUtils
import SwiftUI
import SwiftUIUtils

@MainActor
struct FlickSensitivitySettingView: View {
    private typealias SettingKey = FlickSensitivitySettingKey
    @State private var setting = SettingUpdater<SettingKey>()

    private var valueText: Text {
        switch setting.value {
        case ..<0.5: Text("とても低い")
        case ..<0.8: Text("低い")
        case ...1.2: Text("標準")
        case ...2: Text("高い")
        default: Text("とても高い")
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            LabeledContent {
                valueText
            } label: {
                SettingLabel(title: SettingKey.title, explanation: SettingKey.explanation)
            }
            // 対数スケールでBindingすると編集がしやすい
            Slider(value: $setting.value.converted(forward: log2, backward: {pow(2, $0)}), in: -1.59 ... 2) {
                Text(SettingKey.title)
            } minimumValueLabel: {
                Text("低い")
                    .font(.footnote)
            } maximumValueLabel: {
                Text("高い")
                    .font(.footnote)
            }
            .accessibilityValue(valueText)
            if setting.value != SettingKey.defaultValue {
                Button("標準に戻す") {
                    setting.value = SettingKey.defaultValue
                }
                .buttonStyle(.bordered)
                .controlSize(.large)
            }
        }
        .onAppear {
            setting.reload()
        }
    }
}
