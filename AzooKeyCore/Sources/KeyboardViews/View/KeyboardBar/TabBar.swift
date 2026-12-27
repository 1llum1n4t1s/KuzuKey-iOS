//
//  TabNavigationView.swift
//  azooKey
//
//  Created by ensan on 2021/02/21.
//  Copyright © 2021 ensan. All rights reserved.
//

import Foundation
import SwiftUI

/// 何も入力していないときにキーの上へ並べるバー。
/// 数字と記号のタブでは、先に記号の候補を並べる。
struct TabBarView<Extension: ApplicationSpecificKeyboardViewExtension>: View {
    @Environment(\.userActionManager) private var action
    @Environment(Extension.Theme.self) private var theme
    @Environment(VariableStates.self) private var variableStates
    @State private var hidesSymbols = false

    private var barHeight: CGFloat {
        Design.keyboardBarHeight(
            interfaceHeight: variableStates.interfaceSize.height,
            context: variableStates.layoutContext
        )
    }

    private var isNumberOrSymbolTab: Bool {
        variableStates.tabManager.existentialTab().isNumberOrSymbol
    }

    private var undoAction: ActionType? {
        // 設定の項目は取り消しと入れ替わる。開いている間に入れ替えると、閉じるボタンが無くなる
        guard variableStates.tabManager.existentialTab() != .special(.quick_settings),
              let undoAction = variableStates.undoAction,
              undoAction.textChangedCount == variableStates.textChangedCount else {
            return nil
        }
        return undoAction.action
    }

    private var showsSymbols: Bool {
        // ロゴのボタンで開いたときと、取り消しができるときは、機能のボタンを優先する
        isNumberOrSymbolTab && !hidesSymbols && undoAction == nil && variableStates.barState != .tab
    }

    private var items: [TabBarItem] {
        if showsSymbols {
            TabBarItem.symbolItems
        } else {
            TabBarItem.items(
                undoAction: undoAction,
                includesClipboardHistory: variableStates.tabManager.existentialTab() == .special(.clipboard_history_tab)
                    || variableStates.clipboardHistoryManager.config.enabled && SemiStaticStates.shared.hasFullAccess
            )
        }
    }

    /// 枠を狭くしたときは、項目が重ならないように縮める。
    private var iconSize: CGFloat {
        min(barHeight * 0.45, variableStates.interfaceSize.width / CGFloat(items.count + 1) * 0.6)
    }

    @ViewBuilder
    private func label(_ label: TabBarItemLabel) -> some View {
        switch label {
        case let .image(name):
            Image(systemName: name)
                .font(.system(size: iconSize))
                // この記号だけ絵が枠の上に寄っているので、ほかの項目と中心をそろえる
                .offset(y: name == "keyboard.chevron.compact.down" ? barHeight * 0.06 : 0)
        case let .text(text):
            Text(text)
                .font(.system(size: iconSize))
        }
    }

    /// 項目のパネルを今開いているかどうか
    private func isOpen(_ item: TabBarItem) -> Bool {
        guard let destination = item.destination else {
            return false
        }
        // 記号の一覧は、絵文字のパネルの中で切り替える
        if destination == .system(.emoji_tab), variableStates.tabManager.existentialTab() == .special(.symbol_list) {
            return true
        }
        return variableStates.tabManager.isCurrentTab(tab: destination.tab(config: variableStates.tabManager.config))
    }

    private func button(_ item: TabBarItem) -> some View {
        let isOpen = isOpen(item)
        return Button {
            item.actions.first?.feedback(variableStates: variableStates, extension: Extension.self)
            // 貼り付けの取り消しは、直前の文字列を確かめてから消す
            if let pastedText = variableStates.undoAction?.pastedText, let undoAction, item.actions == [undoAction] {
                self.action.undoPaste(pastedText, variableStates: variableStates)
            } else if isOpen {
                // 開いているパネルの項目をもう一度押すと、文字のキーに戻る
                self.action.registerActions([.setTabBar(.off), .moveTab(.system(.last_tab))], variableStates: variableStates)
            } else {
                self.action.registerActions(item.actions, variableStates: variableStates)
            }
        } label: {
            self.label(item.label)
        }
        .buttonStyle(TabBarItemButtonStyle<Extension>(height: barHeight, isSelected: isOpen))
        .accessibilityLabel(Text(item.title))
        .accessibilityAddTraits(isOpen ? .isSelected : [])
        .accessibilityHint(isOpen ? Text("もう一度押すと文字のキーに戻ります") : Text(verbatim: ""))
    }

    private func closeButton(_ title: LocalizedStringKey, action: @escaping () -> Void) -> some View {
        Button {
            KeyboardFeedback<Extension>.tabOrOtherKey()
            action()
        } label: {
            Image(systemName: "xmark.circle.fill")
                .font(.system(size: iconSize))
        }
        .buttonStyle(TabBarItemButtonStyle<Extension>(height: barHeight))
        .accessibilityLabel(Text(title))
    }

    private func buttons(_ items: ArraySlice<TabBarItem>) -> some View {
        ForEach(items.indices, id: \.self) { index in
            self.button(items[index])
        }
    }

    private var showsReturnButton: Bool {
        variableStates.barState == .tab && variableStates.resultModel.displayState != .nothing
    }

    @ViewBuilder
    private var trailingButton: some View {
        if showsSymbols {
            self.closeButton("記号の候補を閉じる") {
                self.hidesSymbols = true
            }
        } else if showsReturnButton {
            self.closeButton("予測候補に戻る") {
                self.action.registerAction(.setTabBar(.off), variableStates: variableStates)
            }
        }
    }

    var body: some View {
        HStack(spacing: 0) {
            let items = items
            if let center = items.firstIndex(where: \.isCentered) {
                // 左右の項目の数が違っても中央がずれないように、左右を同じ幅にする
                let sideCount = max(center, items.count - center - 1 + (showsReturnButton ? 1 : 0))
                HStack(spacing: 0) {
                    self.buttons(items[..<center])
                }
                .frame(maxWidth: .infinity)
                self.button(items[center])
                    .frame(width: max(0, variableStates.interfaceSize.width - 8) / CGFloat(sideCount * 2 + 1))
                HStack(spacing: 0) {
                    self.buttons(items[(center + 1)...])
                    self.trailingButton
                }
                .frame(maxWidth: .infinity)
            } else {
                self.buttons(items[...])
                self.trailingButton
            }
        }
        .padding(.horizontal, 4)
        .frame(height: barHeight)
        .onChange(of: isNumberOrSymbolTab) { (_, _) in
            self.hidesSymbols = false
        }
    }
}

private struct TabBarItemButtonStyle<Extension: ApplicationSpecificKeyboardViewExtension>: ButtonStyle {
    let height: CGFloat
    var isSelected = false
    @Environment(Extension.Theme.self) private var theme

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .lineLimit(1)
            .minimumScaleFactor(0.5)
            .symbolVariant(isSelected ? .fill : .none)
            .foregroundStyle(foregroundColor)
            .frame(maxWidth: .infinity)
            .frame(height: height)
            .background {
                if isSelected {
                    selectedBackground
                        .padding(.vertical, 2)
                        .opacity(configuration.isPressed ? 0.7 : 1)
                } else if configuration.isPressed {
                    RoundedRectangle(cornerRadius: 8)
                        .fill(theme.pushedKeyFillColor.color.opacity(0.5))
                }
            }
            .contentShape(Rectangle())
    }

    private var foregroundColor: Color {
        guard isSelected else {
            return theme.resultTextColor.color
        }
        return theme.keyAccentColor == nil ? theme.textColor.color : theme.keyAccentTextColor
    }

    /// 開いているパネルの項目の地。アクセント色の無い着せ替えでは、キーの色と枠線で示す。
    @ViewBuilder
    private var selectedBackground: some View {
        if let accent = theme.keyAccentColor {
            RoundedRectangle(cornerRadius: 8)
                .fill(accent)
        } else {
            PanelButtonBackground<Extension>(isSelected: true)
        }
    }
}
