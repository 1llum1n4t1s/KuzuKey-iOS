import KeyboardThemes
import SwiftUI

/// 設定や着せ替えのように、文字を打たないタブの枠。下の段に、戻るボタンと本体アプリを開くボタンを置く。
@MainActor
struct PanelTabContainer<Extension: ApplicationSpecificKeyboardViewExtension, Content: View>: View {
    let title: LocalizedStringKey
    let appLinkTitle: LocalizedStringKey
    let appURL: String
    @ViewBuilder let content: () -> Content

    @Environment(VariableStates.self) private var variableStates
    @Environment(Extension.Theme.self) private var theme
    @Environment(\.userActionManager) private var action

    private var keysHeight: CGFloat {
        TabDependentDesign(
            width: 1,
            height: 1,
            interfaceSize: variableStates.interfaceSize,
            layoutContext: variableStates.layoutContext
        ).keysHeight
    }

    private var footerHeight: CGFloat {
        max(44, keysHeight * 0.2)
    }

    var body: some View {
        VStack(spacing: 0) {
            ScrollView(.vertical) {
                content()
                    .padding(.horizontal, 7.5)
                    .padding(.vertical, 4)
            }
            .frame(height: max(0, keysHeight - footerHeight))
            footer
                .frame(height: footerHeight)
        }
        .foregroundStyle(theme.resultTextColor.color)
        .frame(width: variableStates.interfaceSize.width)
        // 枠の大きさが決まっているので、キーの文字と同じ上限で止める
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
    }

    private var footer: some View {
        HStack(spacing: 6) {
            Button("戻る", systemImage: "chevron.left") {
                KeyboardFeedback<Extension>.tabOrOtherKey()
                self.action.registerAction(.moveTab(.system(.last_tab)), variableStates: variableStates)
            }
            .labelStyle(.iconOnly)
            .foregroundStyle(theme.keyAccentColor == nil ? theme.textColor.color : theme.keyAccentTextColor)
            .frame(width: 48, height: footerHeight - 6)
            .background(theme.keyAccentColor ?? theme.specialKeyFillColor.color, in: RoundedRectangle(cornerRadius: 8))
            .contentShape(Rectangle())

            Text(title)
                .font(.subheadline.bold())
                .lineLimit(1)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: 0)
            Button(appLinkTitle, systemImage: "arrow.up.forward.app") {
                self.action.registerAction(.openApp(appURL), variableStates: variableStates)
            }
            .font(.subheadline)
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .padding(.horizontal, 10)
            .frame(height: footerHeight - 6)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .padding(.horizontal, 7.5)
    }
}

/// パネルのボタンの地。
struct PanelButtonBackground<Extension: ApplicationSpecificKeyboardViewExtension>: View {
    let isSelected: Bool
    @Environment(Extension.Theme.self) private var theme

    var body: some View {
        let color = isSelected ? theme.pushedKeyFillColor : theme.normalKeyFillColor
        RoundedRectangle(cornerRadius: 8)
            .fill(color.color)
            .blendMode(color.blendMode)
            .overlay {
                if isSelected {
                    RoundedRectangle(cornerRadius: 8)
                        .strokeBorder(theme.keyAccentColor ?? theme.textColor.color, lineWidth: 2)
                }
            }
    }
}
