//
//  ClipboardHistoryTab.swift
//  azooKey
//
//  Created by ensan on 2023/02/26.
//  Copyright © 2023 ensan. All rights reserved.
//

import SwiftUI
import SwiftUtils

@Observable
private final class ClipboardHistory {
    private(set) var pinnedItems: [ClipboardHistoryItem] = []
    private(set) var notPinnedItems: [ClipboardHistoryItem] = []

    @MainActor func updatePinnedItems(manager: inout ClipboardHistoryManager, _ process: (inout [ClipboardHistoryItem]) -> Void) {
        var copied = self.pinnedItems
        process(&copied)
        manager.replaceItems(copied + self.notPinnedItems)
    }

    @MainActor func updateNotPinnedItems(manager: inout ClipboardHistoryManager, _ process: (inout [ClipboardHistoryItem]) -> Void) {
        var copied = self.notPinnedItems
        process(&copied)
        manager.replaceItems(self.pinnedItems + copied)
    }

    @MainActor func updateBothItems(manager: inout ClipboardHistoryManager, _ process: (inout [ClipboardHistoryItem], inout [ClipboardHistoryItem]) -> Void) {
        var pinnedItems = self.pinnedItems
        var notPinnedItems = self.notPinnedItems
        process(&pinnedItems, &notPinnedItems)
        manager.replaceItems(pinnedItems + notPinnedItems)
    }

    func reload(manager: ClipboardHistoryManager) {
        self.pinnedItems = []
        self.notPinnedItems = []
        for item in manager.items {
            if item.pinnedDate != nil {
                self.pinnedItems.append(item)
            } else {
                self.notPinnedItems.append(item)
            }
        }
        self.pinnedItems.sort(by: >)
        self.notPinnedItems.sort(by: >)
        debug("reload", manager.items)
    }
}

@MainActor
struct ClipboardHistoryTab<Extension: ApplicationSpecificKeyboardViewExtension>: View {
    @Environment(VariableStates.self) private var variableStates
    @State private var target = ClipboardHistory()
    @Environment(Extension.Theme.self) private var theme
    @Environment(\.userActionManager) private var action

    init() {}

    /// 続きがあると分かるように、縦向きでは次のカードの端が見える幅にする。
    private var cardWidth: CGFloat {
        min(220, max(130, variableStates.interfaceSize.width * 0.42))
    }

    private func cardView(_ item: ClipboardHistoryItem) -> some View {
        ClipboardCard<Extension>(
            item: item,
            width: cardWidth,
            onTap: { handleTileInput(item) },
            onTogglePin: { togglePin(item) },
            onDelete: { deleteItem(item) }
        )
    }

    private func handleTileInput(_ item: ClipboardHistoryItem) {
        switch item.content {
        case .text(let string):
            action.registerAction(.input(string), variableStates: variableStates)
            variableStates.undoAction = .init(pastedText: string, textChangedCount: variableStates.textChangedCount)
            KeyboardFeedback<Extension>.click()
        }
    }

    private func deleteItem(_ item: ClipboardHistoryItem) {
        self.target.updateBothItems(manager: &variableStates.clipboardHistoryManager) { (pinned, notPinned) in
            pinned.removeAll { $0 == item }
            notPinned.removeAll { $0 == item }
        }
    }

    @ViewBuilder
    private var historyList: some View {
        if self.target.pinnedItems.isEmpty && self.target.notPinnedItems.isEmpty {
            PaletteEmptyHistory<Extension>(message: variableStates.clipboardHistoryManager.collapsed ? "履歴を読み込めませんでした" : "テキストをコピーするとここに追加されます")
                .dynamicTypeSize(...Design.maximumDynamicTypeSize)
                .frame(maxHeight: .infinity)
        } else {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 14) {
                    if !self.target.pinnedItems.isEmpty {
                        ClipboardSection(title: "ピン留め", items: self.target.pinnedItems, cardView: cardView) {
                            Button("すべてのピン留めを外す", systemImage: "pin.slash", role: .destructive) {
                                self.target.updatePinnedItems(manager: &variableStates.clipboardHistoryManager) {
                                    $0.mutatingForEach {
                                        $0.pinnedDate = nil
                                    }
                                }
                            }
                            Button("すべて削除", systemImage: "trash", role: .destructive) {
                                self.target.updatePinnedItems(manager: &variableStates.clipboardHistoryManager) {
                                    $0.removeAll()
                                }
                            }
                        }
                    }
                    if !self.target.notPinnedItems.isEmpty {
                        ClipboardSection(title: "履歴", items: self.target.notPinnedItems, cardView: cardView) {
                            Button("すべて削除", systemImage: "trash", role: .destructive) {
                                self.target.updateNotPinnedItems(manager: &variableStates.clipboardHistoryManager) {
                                    $0.removeAll()
                                }
                            }
                        }
                    }
                }
                .padding(.horizontal, Design.panelHorizontalPadding)
            }
        }
    }

    private func enterKey(_ design: TabDependentDesign) -> some View {
        SimpleKeyView<Extension>(model: SimpleEnterKeyModel<Extension>(), tabDesign: design)
    }
    private func deleteKey(_ design: TabDependentDesign) -> some View {
        SimpleKeyView<Extension>(model: SimpleKeyModel<Extension>(keyLabelType: .image("delete.left"), unpressedKeyColorType: .special, pressActions: [.delete(1)]), tabDesign: design)
    }

    var body: some View {
        Group {
            switch variableStates.keyboardOrientation {
            case .vertical:
                VStack {
                    historyList
                    HStack {
                        let design = TabDependentDesign(
                            width: 2,
                            height: 7,
                            interfaceSize: variableStates.interfaceSize,
                            layoutContext: variableStates.layoutContext
                        )
                        enterKey(design)
                        deleteKey(design)
                    }
                }
            case .horizontal:
                HStack {
                    historyList
                    VStack {
                        let design = TabDependentDesign(
                            width: 8,
                            height: 2,
                            interfaceSize: variableStates.interfaceSize,
                            layoutContext: variableStates.layoutContext
                        )
                        deleteKey(design)
                        enterKey(design)
                    }
                }
            }
        }
        .font(Design.fonts.resultViewFont(theme: theme, userSizePrefrerence: Extension.SettingProvider.resultViewFontSize))
        .foregroundStyle(theme.resultTextColor.color)
        .onAppear {
            self.target.reload(manager: variableStates.clipboardHistoryManager)
        }
        .onChange(of: variableStates.clipboardHistoryManager.items) { (_, _) in
            self.target.reload(manager: variableStates.clipboardHistoryManager)
        }
    }

    private func togglePin(_ item: ClipboardHistoryItem) {
        self.target.updateBothItems(manager: &variableStates.clipboardHistoryManager) { (pinned, notPinned) in
            pinned.removeAll { $0 == item }
            notPinned.removeAll { $0 == item }
            var item = item
            if item.pinnedDate == nil {
                item.pinnedDate = .now
                pinned.append(item)
                pinned.sort(by: >)
            } else {
                item.pinnedDate = nil
                notPinned.append(item)
                notPinned.sort(by: >)
            }
        }
    }
}

/// 履歴の1件。上下に隙間が空かないように、高さは一覧いっぱいに広げる。
private struct ClipboardCard<Extension: ApplicationSpecificKeyboardViewExtension>: View {
    let item: ClipboardHistoryItem
    let width: CGFloat
    let onTap: () -> Void
    let onTogglePin: () -> Void
    let onDelete: () -> Void

    @Environment(Extension.Theme.self) private var theme

    private var isPinned: Bool {
        item.pinnedDate != nil
    }

    /// 前後の空白や改行は見せない。長い文章は、見える分だけを渡す。
    private var preview: String {
        switch item.content {
        case .text(let string):
            String(string.drop(while: \.isWhitespace).prefix(500)).trimmingCharacters(in: .whitespacesAndNewlines)
        }
    }

    /// 見せる文字がないコピーも、何かが分かるようにする
    private var previewText: Text {
        let preview = preview
        return preview.isEmpty ? Text("空白や改行だけ").foregroundStyle(.secondary) : Text(preview)
    }

    var body: some View {
        VStack(spacing: 0) {
            Button(action: onTap) {
                previewText
                    .keyboardFont(Extension.SettingProvider.keyboardFont.textFont(size: 15, weight: theme.textFont))
                    .multilineTextAlignment(.leading)
                    .padding(.horizontal, 10)
                    .padding(.top, 8)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                    .contentShape(Rectangle())
            }
            HStack(spacing: 0) {
                Spacer(minLength: 0)
                Menu {
                    itemActions
                } label: {
                    Label("詳細", systemImage: "ellipsis")
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                Button(action: onTogglePin) {
                    Label(isPinned ? "ピン留めを外す" : "ピン留めする", systemImage: isPinned ? "pin.fill" : "pin")
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
            }
        }
        .frame(width: width)
        .labelStyle(.iconOnly)
        .font(.system(size: 15))
        .buttonStyle(.plain)
        .foregroundStyle(theme.textColor.color)
        .background(PanelButtonBackground<Extension>())
        .contextMenu {
            itemActions
        }
    }

    @ViewBuilder
    private var itemActions: some View {
        Button(isPinned ? "ピン留めを外す" : "ピン留めする", systemImage: isPinned ? "pin.slash" : "pin", action: onTogglePin)
        Button("削除", systemImage: "trash", role: .destructive, action: onDelete)
    }
}

private struct ClipboardSection<CardView: View, MenuItems: View>: View {
    let title: LocalizedStringKey
    let items: [ClipboardHistoryItem]
    let cardView: (ClipboardHistoryItem) -> CardView
    @ViewBuilder let menuItems: () -> MenuItems

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 0) {
                Text(title)
                Menu {
                    menuItems()
                } label: {
                    Label("詳細", systemImage: "ellipsis")
                        .labelStyle(.iconOnly)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                // 押せる範囲だけを広げ、見出しの段は高くしない。下へ広げた分は、カードより手前に置かないと貼り付けになる。
                .padding(.vertical, -10)
            }
            .zIndex(1)
            .font(.system(size: 13, weight: .medium))
            .foregroundStyle(.secondary)
            .padding(.leading, 4)

            LazyHStack(spacing: 8) {
                ForEach(items, id: \.self) { item in
                    cardView(item)
                }
            }
        }
    }
}
