import AzooKeyUtils
import KeyboardViews
import SwiftUI

@MainActor
struct FontSizeSettingView<SettingKey: DoubleKeyboardSettingKey>: View {
    private let availableValueRange: ClosedRange<Double>
    @State private var setting: SettingUpdater<SettingKey>

    init(_ key: SettingKey, availableValueRange: ClosedRange<Double>) {
        self.availableValueRange = availableValueRange
        self._setting = State(initialValue: .init())
    }

    private var isAutomatic: Bool {
        setting.value == SettingKey.defaultValue
    }

    /// 自動のときに、つまみと見本に使う大きさ。
    private var displayedSize: Double {
        isAutomatic ? 18 : setting.value
    }

    private var valueText: Text {
        isAutomatic ? Text("自動") : Text(verbatim: "\(Int(setting.value.rounded())) pt")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            LabeledContent {
                valueText
                    .monospacedDigit()
            } label: {
                SettingLabel(title: SettingKey.title, explanation: SettingKey.explanation)
            }
            sample
                .frame(maxWidth: .infinity, minHeight: 48)
                .accessibilityHidden(true)
            Slider(value: Binding(get: { displayedSize }, set: { setting.value = $0 }), in: availableValueRange, step: 1) {
                Text(SettingKey.title)
            } minimumValueLabel: {
                Image(systemName: "textformat.size.smaller")
            } maximumValueLabel: {
                Image(systemName: "textformat.size.larger")
            }
            .accessibilityValue(valueText)
            if !isAutomatic {
                Button("自動に戻す") {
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

    private var sample: some View {
        Text("変換候補")
            .font(.system(size: displayedSize))
    }
}
