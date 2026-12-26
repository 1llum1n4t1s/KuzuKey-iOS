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
        guard let undoAction = variableStates.undoAction,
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
                includesClipboardHistory: variableStates.clipboardHistoryManager.config.enabled && SemiStaticStates.shared.hasFullAccess
            )
        }
    }

    @ViewBuilder
    private func label(_ label: TabBarItemLabel) -> some View {
        switch label {
        case let .image(name):
            Image(systemName: name)
                .font(.system(size: barHeight * 0.45))
                // この記号だけ絵が枠の上に寄っているので、ほかの項目と中心をそろえる
                .offset(y: name == "keyboard.chevron.compact.down" ? barHeight * 0.06 : 0)
        case let .text(text):
            Text(text)
                .font(.system(size: barHeight * 0.45))
        }
    }

    private func button(_ item: TabBarItem) -> some View {
        Button {
            item.actions.first?.feedback(variableStates: variableStates, extension: Extension.self)
            // 貼り付けの取り消しは、直前の文字列を確かめてから消す
            if let pastedText = variableStates.undoAction?.pastedText, let undoAction, item.actions == [undoAction] {
                self.action.undoPaste(pastedText, variableStates: variableStates)
            } else {
                self.action.registerActions(item.actions, variableStates: variableStates)
            }
        } label: {
            self.label(item.label)
        }
        .buttonStyle(TabBarItemButtonStyle<Extension>(height: barHeight))
        .accessibilityLabel(Text(item.title))
    }

    private func closeButton(_ title: LocalizedStringKey, action: @escaping () -> Void) -> some View {
        Button {
            KeyboardFeedback<Extension>.tabOrOtherKey()
            action()
        } label: {
            Image(systemName: "xmark.circle.fill")
                .font(.system(size: barHeight * 0.45))
        }
        .buttonStyle(TabBarItemButtonStyle<Extension>(height: barHeight))
        .accessibilityLabel(Text(title))
    }

    var body: some View {
        HStack(spacing: 0) {
            ForEach(items.indices, id: \.self) { index in
                self.button(items[index])
            }
            if showsSymbols {
                self.closeButton("記号の候補を閉じる") {
                    self.hidesSymbols = true
                }
            } else if variableStates.barState == .tab, variableStates.resultModel.displayState != .nothing {
                self.closeButton("予測候補に戻る") {
                    self.action.registerAction(.setTabBar(.off), variableStates: variableStates)
                }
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
    @Environment(Extension.Theme.self) private var theme

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .lineLimit(1)
            .minimumScaleFactor(0.5)
            .foregroundStyle(theme.resultTextColor.color)
            .frame(maxWidth: .infinity)
            .frame(height: height)
            .background(
                configuration.isPressed ? theme.pushedKeyFillColor.color.opacity(0.5) : .clear,
                in: RoundedRectangle(cornerRadius: 8)
            )
            .contentShape(Rectangle())
    }
}
