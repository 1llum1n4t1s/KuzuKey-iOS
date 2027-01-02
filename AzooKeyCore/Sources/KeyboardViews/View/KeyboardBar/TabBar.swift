//
//  TabNavigationView.swift
//  azooKey
//
//  Created by ensan on 2021/02/21.
//  Copyright © 2021 ensan. All rights reserved.
//

import CustardKit
import Foundation
import SwiftUI

/// 何も入力していないときにキーの上へ並べるバー。
/// 数字と記号のタブでは、先に記号の候補を並べる。
struct TabBarView<Extension: ApplicationSpecificKeyboardViewExtension>: View {
    @Environment(\.userActionManager) private var action
    @Environment(Extension.Theme.self) private var theme
    @Environment(VariableStates.self) private var variableStates
    @State private var hidesSymbols = false
    @State private var isSlidingCursor = false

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
        guard TabBarItem.undoIndex(in: kinds, openPanel: openPanel) != nil,
              let undoAction = variableStates.undoAction,
              undoAction.textChangedCount == variableStates.textChangedCount else {
            return nil
        }
        return undoAction.action
    }

    private var openPanel: TabBarItemKind? {
        kinds.first { isCurrentTab($0.panel.map(TabData.system)) }
    }

    private var kinds: [TabBarItemKind] {
        variableStates.keyboardInternalSettingManager.tabBarPreference
            .visibleKinds(includesClipboardHistory: variableStates.showsClipboardHistoryInTabBar)
    }

    private var showsSymbols: Bool {
        // 予測候補を閉じたときと、取り消しができるときは、機能のボタンを優先する
        isNumberOrSymbolTab && !hidesSymbols && undoAction == nil && variableStates.barState != .tab
    }

    private var items: [TabBarItem] {
        if showsSymbols {
            TabBarItem.symbolItems
        } else {
            TabBarItem.items(kinds, undoAction: undoAction, openPanel: openPanel, isPanelOpen: variableStates.tabManager.existentialTab().isTabBarPanel)
        }
    }

    /// 枠を狭くしたときは、項目が重ならないように縮める。
    private var iconSize: CGFloat {
        min(barHeight * 0.45, variableStates.interfaceSize.width / CGFloat(items.count + 1) * 0.6)
    }

    private func isCurrentTab(_ tab: TabData?) -> Bool {
        guard let tab else {
            return false
        }
        return variableStates.tabManager.isCurrentTab(tab: tab.tab(config: variableStates.tabManager.config))
    }

    private func startEditing() {
        guard !showsSymbols, variableStates.tabManager.existentialTab() != .special(.tab_bar_editor) else {
            return
        }
        KeyboardFeedback<Extension>.tabOrOtherKey()
        self.action.registerActions([.setTabBar(.off), .moveTab(.system(.tab_bar_editor_tab))], variableStates: variableStates)
    }

    private func button(_ item: TabBarItem) -> some View {
        let isOpen = isCurrentTab(item.destination)
        return Button {
            guard variableStates.tabManager.existentialTab() != .special(.tab_bar_editor) else {
                return
            }
            item.actions.first?.feedback(variableStates: variableStates, extension: Extension.self)
            // 貼り付けの取り消しは、直前の文字列を確かめてから消す
            if let paste = variableStates.undoAction, let pastedText = paste.pastedText, let undoAction, item.actions == [undoAction] {
                self.action.undoPaste(pastedText, contextBeforePaste: paste.contextBeforePaste, variableStates: variableStates)
            } else if let undoAction, item.actions == [undoAction] {
                self.action.undoDeletion(undoAction, variableStates: variableStates)
            } else if isOpen {
                // 開いているパネルの項目をもう一度押すと、文字のキーに戻る
                self.action.registerActions([.setTabBar(.off), .moveTab(.system(.last_tab))], variableStates: variableStates)
            } else {
                self.action.registerActions(item.actions, variableStates: variableStates)
            }
        } label: {
            TabBarItemLabelView(label: item.label, size: iconSize, barHeight: barHeight)
        }
        .buttonStyle(TabBarItemButtonStyle<Extension>(height: barHeight, isSelected: isOpen))
        .simultaneousGesture(LongPressGesture(minimumDuration: 0.5).onEnded { _ in self.startEditing() })
        .accessibilityLabel(Text(item.title))
        .accessibilityAddTraits(isOpen ? .isSelected : [])
        .accessibilityHint(isOpen ? Text("もう一度押すと文字のキーに戻ります") : Text(verbatim: ""))
        .accessibilityActions {
            if !showsSymbols {
                Button("タブバーを編集") { self.startEditing() }
            }
        }
    }

    private func isCursorSlideItem(_ item: TabBarItem) -> Bool {
        Extension.SettingProvider.usesSlideCursorMode && item.actions == [.setCursorBar(.on)]
    }

    private func cursorSlideItem(_ item: TabBarItem) -> some View {
        CursorSlideArea<Extension, _>(isSliding: $isSlidingCursor) {
            KeyboardFeedback<Extension>.tabOrOtherKey()
            self.action.registerActions(item.actions, variableStates: variableStates)
        } content: {
            CursorSlideKnob(size: iconSize)
                .foregroundStyle(theme.resultTextColor.color)
                .frame(maxWidth: .infinity)
                .frame(height: barHeight)
        }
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

    @ViewBuilder
    var body: some View {
        if variableStates.tabManager.existentialTab() == .special(.tab_bar_editor) {
            TabBarEditorBar<Extension>(kinds: kinds, height: barHeight)
        } else {
            bar
        }
    }

    private var bar: some View {
        HStack(spacing: 0) {
            // どの項目も同じ幅にして、等間隔に並べる
            let items = items
            ForEach(items.indices, id: \.self) { index in
                if isCursorSlideItem(items[index]) {
                    self.cursorSlideItem(items[index])
                } else {
                    self.button(items[index])
                }
            }
            self.trailingButton
        }
        .opacity(isSlidingCursor ? 0 : 1)
        .overlay {
            if isSlidingCursor {
                CursorSlideHint(size: barHeight * 0.4)
                    .foregroundStyle(theme.resultTextColor.color)
            }
        }
        .padding(.horizontal, 4)
        .frame(height: barHeight)
        .onChange(of: isNumberOrSymbolTab) { (_, _) in
            self.hidesSymbols = false
        }
    }
}

struct TabBarItemLabelView: View {
    let label: TabBarItemLabel
    let size: CGFloat
    let barHeight: CGFloat

    var body: some View {
        switch label {
        case let .image(name):
            Image(systemName: name)
                .font(.system(size: size))
                // この記号だけ絵が枠の上に寄っているので、ほかの項目と中心をそろえる
                .offset(y: name == "keyboard.chevron.compact.down" ? barHeight * 0.06 : 0)
        case let .text(text):
            Text(text)
                .font(.system(size: size))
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
                // 端の項目の地が、キーボードの角の丸みからはみ出さないように、内側へ寄せて端を丸くする
                Group {
                    if isSelected {
                        selectedBackground
                            .opacity(configuration.isPressed ? 0.7 : 1)
                    } else if configuration.isPressed {
                        RoundedRectangle(cornerRadius: height / 2)
                            .fill(theme.highlightFillColor)
                    }
                }
                .padding(2)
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
            RoundedRectangle(cornerRadius: height / 2)
                .fill(accent)
        } else {
            PanelButtonBackground<Extension>(isSelected: true, cornerRadius: height / 2)
        }
    }
}
