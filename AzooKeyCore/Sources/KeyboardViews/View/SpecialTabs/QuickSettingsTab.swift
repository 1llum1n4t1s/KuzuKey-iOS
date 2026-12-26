import KeyboardThemes
import SwiftUI

/// よく変える設定を、本体アプリを開かずに切り替えるタブ。
@MainActor
struct QuickSettingsTab<Extension: ApplicationSpecificKeyboardViewExtension>: View {
    @Environment(VariableStates.self) private var variableStates
    @Environment(Extension.Theme.self) private var theme
    @Environment(\.userActionManager) private var action

    @State private var toggles = Extension.SettingProvider.quickToggles
    @State private var japaneseLayout = Extension.SettingProvider.japaneseKeyboardLayout
    @State private var englishLayout = Extension.SettingProvider.englishKeyboardLayout

    private var columnCount: Int {
        variableStates.interfaceSize.width >= 600 ? 3 : 2
    }

    var body: some View {
        PanelTabContainer<Extension, _>(title: "設定", appLinkTitle: "アプリですべて見る", appURL: "kuzukey://settings") {
            VStack(spacing: 6) {
                layoutRow("日本語", selection: japaneseLayout) { layout in
                    Extension.SettingProvider.setJapaneseKeyboardLayout(layout)
                }
                layoutRow("英語", selection: englishLayout) { layout in
                    Extension.SettingProvider.setEnglishKeyboardLayout(layout)
                }
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: columnCount), spacing: 6) {
                    ForEach(toggles) { toggle in
                        toggleButton(toggle)
                    }
                }
            }
        }
        .onAppear(perform: reload)
    }

    private func reload() {
        self.toggles = Extension.SettingProvider.quickToggles
        self.japaneseLayout = Extension.SettingProvider.japaneseKeyboardLayout
        self.englishLayout = Extension.SettingProvider.englishKeyboardLayout
    }

    private func apply(_ change: () -> Void) {
        let usedClipboardHistory = variableStates.clipboardHistoryManager.config.enabled
        // オフにすると保存されなくなるので、まだ保存していない履歴を先に書く
        variableStates.clipboardHistoryManager.save()
        change()
        if !usedClipboardHistory, variableStates.clipboardHistoryManager.config.enabled {
            // オフの間に持っていた古い一覧で、保存済みの履歴を上書きしないようにする
            variableStates.clipboardHistoryManager.reload()
        }
        self.reload()
        self.action.notifySettingsChanged()
        KeyboardFeedback<Extension>.tabOrOtherKey()
    }

    private func layoutRow(_ title: LocalizedStringKey, selection: LanguageLayout, select: @escaping (LanguageLayout) -> Void) -> some View {
        HStack(spacing: 6) {
            Text(title)
                .font(.subheadline)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .frame(width: 56, alignment: .leading)
            ForEach([LanguageLayout.flick, .qwerty], id: \.self) { layout in
                let isSelected = layout == selection
                Button {
                    self.apply { select(layout) }
                } label: {
                    Text(layout == .flick ? "フリック入力" : "ローマ字入力")
                        .font(.subheadline.weight(isSelected ? .bold : .regular))
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .foregroundStyle(theme.textColor.color)
                        .frame(maxWidth: .infinity)
                        .frame(height: 44)
                        .background(PanelButtonBackground<Extension>(isSelected: isSelected))
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text(title))
    }

    private func toggleButton(_ toggle: KeyboardQuickToggle) -> some View {
        let isAvailable = !toggle.requiresFullAccess || SemiStaticStates.shared.hasFullAccess
        let isOn = toggle.isOn && isAvailable
        let state: LocalizedStringKey = if !isAvailable {
            "フルアクセスが必要です"
        } else if isOn {
            "オン"
        } else {
            "オフ"
        }
        return Button {
            self.apply { toggle.set(!toggle.isOn) }
        } label: {
            HStack(spacing: 8) {
                Image(systemName: toggle.systemImage)
                    .frame(width: 24)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 1) {
                    Text(toggle.title)
                        .font(.subheadline)
                    Text(state)
                        .font(.caption.weight(isOn ? .bold : .regular))
                }
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                Spacer(minLength: 0)
            }
            .foregroundStyle(theme.textColor.color)
            .padding(.horizontal, 10)
            .frame(maxWidth: .infinity)
            .frame(height: 52)
            .background(PanelButtonBackground<Extension>(isSelected: isOn))
            .opacity(isAvailable ? 1 : 0.6)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!isAvailable)
        .accessibilityLabel(Text(toggle.title))
        .accessibilityValue(Text(state))
    }
}
