import KeyboardThemes
import SwiftUI

/// 着せ替えを、本体アプリを開かずに選ぶタブ。
@MainActor
struct ThemeListTab<Extension: ApplicationSpecificKeyboardViewExtension>: View {
    @Environment(VariableStates.self) private var variableStates
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.userActionManager) private var action

    @State private var choices: [KeyboardThemeChoice<Extension.ThemeExtension>] = []
    @State private var selectedID: Int?

    private var columnCount: Int {
        variableStates.interfaceSize.width >= 600 ? 5 : 3
    }

    var body: some View {
        PanelTabContainer<Extension, _>(title: "着せ替え", appLinkTitle: "アプリで作る", appURL: "kuzukey://theme") {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: columnCount), spacing: 6) {
                ForEach(choices) { choice in
                    button(choice)
                }
            }
        }
        .onAppear {
            self.choices = Extension.ThemeProvider.themeChoices()
            self.selectedID = Extension.ThemeProvider.selectedThemeID(for: colorScheme)
        }
        .onChange(of: colorScheme) { (_, newValue) in
            self.selectedID = Extension.ThemeProvider.selectedThemeID(for: newValue)
        }
    }

    private func button(_ choice: KeyboardThemeChoice<Extension.ThemeExtension>) -> some View {
        let isSelected = choice.id == selectedID
        return Button {
            Extension.ThemeProvider.selectTheme(id: choice.id, for: colorScheme)
            // 保存できなかったときに、選んだように見せない
            self.selectedID = Extension.ThemeProvider.selectedThemeID(for: colorScheme)
            self.action.notifySettingsChanged()
            KeyboardFeedback<Extension>.tabOrOtherKey()
        } label: {
            VStack(spacing: 4) {
                ThemeSample<Extension>(theme: choice.theme)
                    .frame(height: 48)
                    .overlay(alignment: .topTrailing) {
                        if isSelected {
                            Image(systemName: "checkmark.circle.fill")
                                .symbolRenderingMode(.palette)
                                .foregroundStyle(.white, .blue)
                                .padding(3)
                        }
                    }
                title(choice)
                    .font(.caption.weight(isSelected ? .bold : .regular))
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title(choice))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func title(_ choice: KeyboardThemeChoice<Extension.ThemeExtension>) -> Text {
        if let title = choice.title {
            Text(title)
        } else {
            Text("自作\(choice.id)")
        }
    }
}

/// 着せ替えの色が分かる、小さなキーの見本。
private struct ThemeSample<Extension: ApplicationSpecificKeyboardViewExtension>: View {
    let theme: Extension.Theme

    var body: some View {
        HStack(spacing: 4) {
            key(theme.specialKeyFillColor, label: "☆")
            key(theme.normalKeyFillColor, label: "あ")
            key(theme.normalKeyFillColor, label: "か")
            RoundedRectangle(cornerRadius: 4)
                .fill(theme.keyAccentColor ?? theme.specialKeyFillColor.color)
        }
        .padding(8)
        .background {
            // 地が透明の着せ替えは、OSのキーボードに近い色の上に見せる
            Color(.systemGray4)
            theme.backgroundColor.color
            theme.picture.image?
                .resizable()
                .scaledToFill()
        }
        .compositingGroup()
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }

    private func key(_ color: Extension.Theme.ColorData, label: String) -> some View {
        RoundedRectangle(cornerRadius: 4)
            .fill(color.color)
            .blendMode(color.blendMode)
            .overlay {
                Text(verbatim: label)
                    .font(.system(size: 12))
                    .foregroundStyle(theme.textColor.color)
            }
    }
}
