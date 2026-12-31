import KeyboardThemes
import SwiftUI

/// パネルで共通の、キーの並びの高さ・分類の段の高さ・一覧の幅。
@MainActor
struct PaletteMetrics {
    let keysHeight: CGFloat
    let gridWidth: CGFloat

    init(_ variableStates: VariableStates) {
        self.gridWidth = max(0, variableStates.interfaceSize.width - Design.panelHorizontalPadding * 2)
        self.keysHeight = max(0, TabDependentDesign(
            width: 1,
            height: 1,
            interfaceSize: variableStates.interfaceSize,
            layoutContext: variableStates.layoutContext
        ).keysHeight)
    }

    var categoryBarHeight: CGFloat {
        max(minimumBarHeight, min(48, keysHeight * 0.18))
    }

    /// 押しやすい44ptを保つ。低い横向きでは、一覧が見えなくならないように縮める。
    private var minimumBarHeight: CGFloat {
        min(44, keysHeight * 0.22)
    }
}

/// 履歴がまだ無いときに、一覧の代わりに出す案内。
struct PaletteEmptyHistory<Extension: ApplicationSpecificKeyboardViewExtension>: View {
    let message: LocalizedStringKey

    @Environment(Extension.Theme.self) private var theme

    var body: some View {
        Text(message)
            .font(.subheadline)
            .foregroundStyle(theme.resultTextColor.color)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
            .padding(.horizontal, Design.panelHorizontalPadding)
            .padding(.vertical, 16)
    }
}

/// 一覧の下に等幅で並べる、分類のボタン。
struct PaletteCategoryButton<Extension: ApplicationSpecificKeyboardViewExtension, Label: View>: View {
    let title: LocalizedStringKey
    let isSelected: Bool
    let action: () -> Void
    @ViewBuilder let label: () -> Label

    @Environment(Extension.Theme.self) private var theme

    var body: some View {
        Button {
            KeyboardFeedback<Extension>.tabOrOtherKey()
            action()
        } label: {
            label()
                .lineLimit(1)
                .foregroundStyle(theme.resultTextColor.color)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(
                    isSelected ? theme.highlightFillColor : .clear,
                    in: RoundedRectangle(cornerRadius: Design.panelCornerRadius)
                )
                .padding(.vertical, 2)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(title))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

/// 分類の段の右端に置く削除のボタン。文字のキーに戻らずに、選び間違えたものを消せる。
struct PaletteDeleteButton<Extension: ApplicationSpecificKeyboardViewExtension>: View {
    var onDelete: () -> Void = {}

    @Environment(VariableStates.self) private var variableStates
    @Environment(\.userActionManager) private var action

    private var metrics: PaletteMetrics {
        .init(variableStates)
    }

    var body: some View {
        Button {
            let delete = ActionType.delete(1)
            delete.feedback(variableStates: variableStates, extension: Extension.self)
            action.registerAction(delete, variableStates: variableStates)
            onDelete()
        } label: {
            Image(systemName: "delete.left")
                .font(.system(size: 18))
        }
        .buttonStyle(PaletteDeleteButtonStyle<Extension>())
        .frame(width: min(48, metrics.gridWidth * 0.14))
        .accessibilityLabel("削除")
    }
}

private struct PaletteDeleteButtonStyle<Extension: ApplicationSpecificKeyboardViewExtension>: ButtonStyle {
    @Environment(Extension.Theme.self) private var theme

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(theme.textColor.color)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(PanelButtonBackground<Extension>(isPressed: configuration.isPressed))
            .padding(.vertical, 4)
            .padding(.leading, 4)
            .contentShape(Rectangle())
    }
}
