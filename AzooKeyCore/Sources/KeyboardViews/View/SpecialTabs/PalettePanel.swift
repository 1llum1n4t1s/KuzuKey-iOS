import KeyboardThemes
import SwiftUI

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

    private var minimumBarHeight: CGFloat {
        min(44, keysHeight * 0.22)
    }
}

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

struct PaletteCategoryButton<Extension: ApplicationSpecificKeyboardViewExtension, Label: View>: View {
    let title: LocalizedStringKey
    let isSelected: Bool
    let action: () -> Void
    @ViewBuilder let label: () -> Label

    @Environment(Extension.Theme.self) private var theme
    @Environment(\.usesLiquidGlass) private var usesLiquidGlass

    private var selectionColor: Color {
        theme.resultTextColor.color.opacity(0.14)
    }

    private var selectionShape: AnyShape {
        usesLiquidGlass ? AnyShape(Capsule()) : AnyShape(RoundedRectangle(cornerRadius: Design.panelCornerRadius))
    }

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
                    isSelected ? selectionColor : .clear,
                    in: selectionShape
                )
                .padding(usesLiquidGlass ? .all : .vertical, 2)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(title))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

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
        .buttonStyle(PaletteEdgeButtonStyle<Extension>(innerEdge: .leading))
        .frame(width: min(48, metrics.gridWidth * 0.14))
        .accessibilityLabel("削除")
    }
}

struct PaletteReturnButton<Extension: ApplicationSpecificKeyboardViewExtension>: View {
    @Environment(VariableStates.self) private var variableStates
    @Environment(\.userActionManager) private var action

    var body: some View {
        Button {
            KeyboardFeedback<Extension>.tabOrOtherKey()
            action.registerActions([.setTabBar(.off), .moveTab(.system(.last_tab))], variableStates: variableStates)
        } label: {
            Image(systemName: "chevron.backward")
                .font(.system(size: 18))
        }
        .buttonStyle(PaletteEdgeButtonStyle<Extension>(innerEdge: .trailing))
        .frame(width: min(48, PaletteMetrics(variableStates).gridWidth * 0.14))
        .accessibilityLabel("文字のキーに戻る")
    }
}

private struct PaletteEdgeButtonStyle<Extension: ApplicationSpecificKeyboardViewExtension>: ButtonStyle {
    let innerEdge: Edge.Set
    @Environment(Extension.Theme.self) private var theme

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(theme.textColor.color)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(PanelButtonBackground<Extension>(isPressed: configuration.isPressed))
            .padding(.vertical, 4)
            .padding(innerEdge, 4)
            .contentShape(Rectangle())
    }
}
