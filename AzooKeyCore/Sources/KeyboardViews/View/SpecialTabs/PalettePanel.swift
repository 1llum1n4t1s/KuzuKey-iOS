import CustardKit
import KeyboardThemes
import SwiftUI

/// 絵文字と記号の一覧で共通の、段の高さとボタンの幅。
@MainActor
struct PaletteMetrics {
    let keysHeight: CGFloat
    let gridWidth: CGFloat
    private let interfaceWidth: CGFloat

    init(_ variableStates: VariableStates) {
        self.interfaceWidth = variableStates.interfaceSize.width
        self.gridWidth = max(0, interfaceWidth - 15)
        self.keysHeight = max(0, TabDependentDesign(
            width: 1,
            height: 1,
            interfaceSize: variableStates.interfaceSize,
            layoutContext: variableStates.layoutContext
        ).keysHeight)
    }

    var categoryBarHeight: CGFloat {
        min(48, keysHeight * 0.18)
    }

    var footerHeight: CGFloat {
        min(56, keysHeight * 0.2)
    }

    var footerButtonHeight: CGFloat {
        max(0, footerHeight - 6)
    }

    /// 下の段のボタンのすき間
    var footerSpacing: CGFloat {
        min(6, interfaceWidth * 0.02)
    }

    /// 下の段のボタンの幅。枠を狭くしたときは、はみ出さないように縮める。
    func footerButtonWidth(_ width: CGFloat) -> CGFloat {
        min(width, interfaceWidth * 0.14)
    }
}

/// 下の段の左端に置く、文字のキーへ戻るキー。戻る先を「あいう」「ABC」「123」で示す。
struct PaletteReturnKey<Extension: ApplicationSpecificKeyboardViewExtension>: View {
    @Environment(VariableStates.self) private var variableStates

    var body: some View {
        let metrics = PaletteMetrics(variableStates)
        SimpleKeyView<Extension>(
            model: SimpleKeyModel<Extension>(
                keyLabelType: .text(variableStates.tabManager.returnTabLabel),
                unpressedKeyColorType: .special,
                pressActions: [.moveTab(.system(.last_tab))]
            ),
            width: metrics.footerButtonWidth(48),
            height: metrics.footerButtonHeight,
            hitHeight: metrics.footerHeight
        )
        .accessibilityHint(Text("文字のキーに戻ります"))
    }
}

/// 絵文字と記号の切り替え。
struct PaletteSwitch<Extension: ApplicationSpecificKeyboardViewExtension>: View {
    let isSymbol: Bool

    @Environment(VariableStates.self) private var variableStates
    @Environment(Extension.Theme.self) private var theme
    @Environment(\.userActionManager) private var action

    var body: some View {
        HStack(spacing: PaletteMetrics(variableStates).footerSpacing / 2) {
            segment("絵文字", systemImage: "face.smiling", isSelected: !isSymbol, tab: .emoji_tab)
            segment("記号", systemImage: "number", isSelected: isSymbol, tab: .symbol_list_tab)
        }
    }

    private func segment(_ title: LocalizedStringKey, systemImage: String, isSelected: Bool, tab: TabData.SystemTab) -> some View {
        let metrics = PaletteMetrics(variableStates)
        return Button {
            guard !isSelected else {
                return
            }
            KeyboardFeedback<Extension>.tabOrOtherKey()
            self.action.registerAction(.moveTab(.system(tab)), variableStates: variableStates)
        } label: {
            // 枠を狭くして文字が入らないときは、絵柄で見せる
            ViewThatFits(in: .horizontal) {
                Text(title)
                    .lineLimit(1)
                Image(systemName: systemImage)
            }
            .font(.footnote.weight(isSelected ? .bold : .regular))
            .foregroundStyle(theme.textColor.color)
            .frame(width: metrics.footerButtonWidth(48), height: metrics.footerButtonHeight)
            .background(PanelButtonBackground<Extension>(isSelected: isSelected))
            .frame(height: metrics.footerHeight)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(title))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

/// 下の段の右端に置く削除キー。
struct PaletteDeleteKey<Extension: ApplicationSpecificKeyboardViewExtension>: View {
    @Environment(VariableStates.self) private var variableStates

    var body: some View {
        let metrics = PaletteMetrics(variableStates)
        SimpleKeyView<Extension>(
            model: SimpleKeyModel<Extension>(
                keyLabelType: .image("delete.left"),
                unpressedKeyColorType: .special,
                pressActions: [.delete(1)],
                longPressActions: .init(repeat: [.delete(1)])
            ),
            width: metrics.footerButtonWidth(48),
            height: metrics.footerButtonHeight,
            hitHeight: metrics.footerHeight
        )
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
                    isSelected ? theme.pushedKeyFillColor.color.opacity(0.5) : .clear,
                    in: RoundedRectangle(cornerRadius: 8)
                )
                .padding(.vertical, 2)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(title))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

/// 一覧の終わりから、続けて次の分類へ移るボタン。
struct PaletteNextButton<Extension: ApplicationSpecificKeyboardViewExtension>: View {
    let title: LocalizedStringKey
    var systemImage: String?
    let action: () -> Void

    @Environment(Extension.Theme.self) private var theme

    var body: some View {
        Button {
            KeyboardFeedback<Extension>.tabOrOtherKey()
            action()
        } label: {
            HStack(spacing: 8) {
                if let systemImage {
                    Image(systemName: systemImage)
                }
                Text(title)
                Image(systemName: "chevron.right")
                    .font(.footnote)
            }
            .font(.subheadline)
            .lineLimit(1)
            .foregroundStyle(theme.textColor.color)
            .frame(maxWidth: .infinity)
            .frame(height: 44)
            .background(PanelButtonBackground<Extension>(isSelected: false))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .padding(.horizontal, 7.5)
        .padding(.vertical, 6)
    }
}
