import AzooKeyUtils
import enum KanaKanjiConverterModule.LearningType
import SwiftUI

@MainActor
struct LearningTypeSettingView: View {
    @State private var setting = SettingUpdater<LearningTypeSetting>()

    var body: some View {
        Picker(selection: $setting.value) {
            ForEach(LearningType.allCases, id: \.self) { type in
                Text(type.string).tag(type)
            }
        } label: {
            SettingLabel(title: LearningTypeSetting.title, explanation: LearningTypeSetting.explanation)
        }
        .onAppear {
            setting.reload()
        }
    }
}
