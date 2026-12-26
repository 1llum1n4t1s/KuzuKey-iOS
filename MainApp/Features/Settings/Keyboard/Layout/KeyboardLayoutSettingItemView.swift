import AzooKeyUtils
import KeyboardViews
import SwiftUI
import SwiftUIUtils

extension LanguageLayout {
    var label: LocalizedStringKey {
        switch self {
        case .flick:
            return "フリック入力"
        case .qwerty:
            return "ローマ字入力"
        }
    }
}

@MainActor
struct LanguageLayoutSettingView<SettingKey: LanguageLayoutKeyboardSetting>: View {
    enum Language {
        case japanese
        case english
    }

    @Environment(KeyboardConfigurationState.self) private var keyboardConfiguration
    @State private var setting: SettingUpdater<SettingKey>
    private let language: Language
    private let setTogether: Bool

    init(_ key: SettingKey, language: Language = .japanese, setTogether: Bool = false) {
        self.language = language
        self.setTogether = setTogether
        self._setting = State(initialValue: .init())
    }

    private var title: LocalizedStringResource {
        if setTogether {
            "キーボードの種類"
        } else {
            switch language {
            case .japanese: "日本語キーボード"
            case .english: "英語キーボード"
            }
        }
    }

    private var tab: KeyboardTab.ExistentialTab {
        switch (setting.value, language) {
        case (.flick, .japanese): .flick_hira
        case (.flick, .english): .flick_abc
        case (.qwerty, .japanese): .qwerty_hira
        case (.qwerty, .english): .qwerty_abc
        }
    }

    private var selection: Binding<LanguageLayout> {
        Binding(get: { setting.value }, set: { layout in
            setting.value = layout
            switch language {
            case .japanese:
                keyboardConfiguration.japaneseLayout = layout
            case .english:
                keyboardConfiguration.englishLayout = layout
            }
            if setTogether {
                EnglishKeyboardLayout.value = layout
                keyboardConfiguration.englishLayout = layout
            }
        })
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title)
                .font(.headline)
            Picker(selection: selection) {
                ForEach([LanguageLayout.flick, .qwerty], id: \.self) { layout in
                    Text(layout.label).tag(layout)
                }
            } label: {
                Text(title)
            }
            .labelsHidden()
            .pickerStyle(.segmented)
            CenterAlignedView {
                KeyboardPreview(
                    sizing: .fitToExtension,
                    defaultTab: tab
                )
                .allowsHitTesting(false)
                .disabled(true)
                .accessibilityHidden(true)
            }
        }
        .padding(.vertical, 4)
        .onReloadSettings {
            setting.reload()
        }
    }
}
