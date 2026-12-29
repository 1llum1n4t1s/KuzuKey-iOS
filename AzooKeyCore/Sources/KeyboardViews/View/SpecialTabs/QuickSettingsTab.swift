import KeyboardThemes
import SwiftUI

/// よく変える設定を、本体アプリを開かずに切り替えるタブ。下の段で分類を選ぶ。
@MainActor
struct QuickSettingsTab<Extension: ApplicationSpecificKeyboardViewExtension>: View {
    @Environment(VariableStates.self) private var variableStates
    @Environment(Extension.Theme.self) private var theme
    @Environment(\.userActionManager) private var action

    @State private var toggles = Extension.SettingProvider.quickToggles
    @State private var japaneseLayout = Extension.SettingProvider.japaneseKeyboardLayout
    @State private var englishLayout = Extension.SettingProvider.englishKeyboardLayout

    private var isWide: Bool {
        variableStates.interfaceSize.width >= 600
    }

    var body: some View {
        VStack(spacing: 0) {
            ScrollView(.vertical) {
                VStack(spacing: 6) {
                    content
                }
                .padding(.horizontal, Design.panelHorizontalPadding)
                .padding(.vertical, 4)
            }
            // 分類を変えたら、前の分類のスクロール位置を引き継がない
            .id(section)
            .frame(height: max(0, keysHeight - footerHeight))
            footer
        }
        .foregroundStyle(theme.resultTextColor.color)
        .frame(width: variableStates.interfaceSize.width)
        // 枠の大きさが決まっているので、キーの文字と同じ上限で止める
        .dynamicTypeSize(...Design.maximumDynamicTypeSize)
        .onAppear(perform: reload)
    }

    private var section: KeyboardSettingsSection {
        variableStates.settingsSection
    }

    private var keysHeight: CGFloat {
        PaletteMetrics(variableStates).keysHeight
    }

    private var footerHeight: CGFloat {
        max(44, keysHeight * 0.2)
    }

    @ViewBuilder
    private var content: some View {
        switch section {
        case .input:
            // 横向きは縦が狭いので、横に並べて下の設定も見えるようにする
            let rows = isWide ? AnyLayout(HStackLayout(spacing: 12)) : AnyLayout(VStackLayout(spacing: 6))
            rows {
                layoutRow("日本語", selection: japaneseLayout) { layout in
                    Extension.SettingProvider.setJapaneseKeyboardLayout(layout)
                }
                layoutRow("英語", selection: englishLayout) { layout in
                    Extension.SettingProvider.setEnglishKeyboardLayout(layout)
                }
            }
            toggleGrid
            settingsAppLink
        case .conversion:
            toggleGrid
            settingsAppLink
        case .theme:
            ForEach(toggles.filter { $0.section == section }) { toggle in
                toggleButton(toggle)
            }
            ThemeChoiceGrid<Extension>()
            appLink("アプリで作る", url: "kuzukey://theme")
        case .sizeAndSound:
            rowButton("キーボードの大きさを変える", systemImage: "aspectratio") {
                KeyboardFeedback<Extension>.tabOrOtherKey()
                // 文字のキーを見ながら変えられるように、パネルを閉じてから始める
                self.action.registerActions([.setTabBar(.off), .moveTab(.system(.last_tab)), .enableResizingMode], variableStates: variableStates)
            }
            toggleGrid
            settingsAppLink
        }
    }

    private var toggleGrid: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: isWide ? 3 : 2), spacing: 6) {
            ForEach(toggles.filter { $0.section == section }) { toggle in
                toggleButton(toggle)
            }
        }
    }

    private var footer: some View {
        HStack(spacing: 4) {
            ForEach(KeyboardSettingsSection.allCases, id: \.self) { item in
                PaletteCategoryButton<Extension, _>(title: item.title, isSelected: item == section) {
                    variableStates.settingsSection = item
                } label: {
                    VStack(spacing: 2) {
                        Image(systemName: item.systemImage)
                            .font(.system(size: 16))
                            .symbolVariant(item == section ? .fill : .none)
                            .frame(height: 18)
                        Text(item.title)
                            .font(.caption2.weight(item == section ? .bold : .regular))
                            .minimumScaleFactor(0.7)
                    }
                }
            }
        }
        .padding(.horizontal, Design.panelHorizontalPadding)
        .frame(height: footerHeight)
    }

    /// 使えない項目がある分類では、許可の手順がある画面へ直接移す
    private var settingsAppLink: some View {
        let needsFullAccess = !SemiStaticStates.shared.hasFullAccess
            && toggles.contains { $0.section == section && $0.requiresFullAccess }
        return needsFullAccess
            ? appLink("アプリでフルアクセスを許可する", url: "kuzukey://settings/full-access")
            : appLink("アプリですべて見る", url: section == .input ? "kuzukey://settings/input-method" : "kuzukey://settings")
    }

    private func appLink(_ title: LocalizedStringKey, url: String) -> some View {
        rowButton(title, systemImage: "arrow.up.forward.app") {
            self.action.registerAction(.openApp(url), variableStates: variableStates)
        }
    }

    private func rowButton(_ title: LocalizedStringKey, systemImage: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: systemImage)
                .font(.subheadline)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .foregroundStyle(theme.textColor.color)
                .padding(.horizontal, 10)
                .frame(maxWidth: .infinity)
                .frame(height: 44)
                .background(PanelButtonBackground<Extension>())
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func reload() {
        self.toggles = Extension.SettingProvider.quickToggles
        self.japaneseLayout = Extension.SettingProvider.japaneseKeyboardLayout
        self.englishLayout = Extension.SettingProvider.englishKeyboardLayout
    }

    private func apply(_ change: () -> Void) {
        let usedClipboardHistory = variableStates.clipboardHistoryManager.config.enabled
        change()
        if usedClipboardHistory != variableStates.clipboardHistoryManager.config.enabled {
            // オフにすると保存した履歴も消えるので、手元の一覧も合わせる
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
        let contentOpacity: Double = isAvailable ? 1 : 0.5
        return Button {
            self.apply { toggle.set(!toggle.isOn) }
        } label: {
            HStack(spacing: 8) {
                Image(systemName: toggle.systemImage)
                    .frame(width: 24)
                    .opacity(contentOpacity)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 1) {
                    Text(toggle.title)
                        .font(.subheadline)
                        .opacity(contentOpacity)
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
            .contentShape(Rectangle())
        }
        .buttonStyle(QuickToggleButtonStyle())
        .disabled(!isAvailable)
        .accessibilityLabel(Text(toggle.title))
        .accessibilityValue(Text(state))
    }
}

/// 使えない項目でも、理由の文字は読める濃さのままにする。`.plain` は全体を薄くするので使わない。
private struct QuickToggleButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(configuration.isPressed ? 0.6 : 1)
    }
}
