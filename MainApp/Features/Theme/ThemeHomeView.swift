//
//  ThemeTab.swift
//  MainApp
//
//  Created by ensan on 2021/02/04.
//  Copyright © 2021 ensan. All rights reserved.
//

import AzooKeyUtils
import KeyboardViews
import SwiftUI
import SwiftUIUtils
import SwiftUtils

private struct ThemeRowLayout: Layout {
    var spacing: CGFloat = 0

    private func itemWidths(totalWidth: CGFloat, count: Int) -> [CGFloat] {
        guard count > 0 else {
            return []
        }
        let contentWidth = max(0, totalWidth - spacing * CGFloat(count - 1))
        if count == 2 {
            return [contentWidth * 2 / 3, contentWidth / 3]
        }
        return Array(
            repeating: contentWidth / CGFloat(count),
            count: count
        )
    }

    func sizeThatFits(
        proposal: ProposedViewSize,
        subviews: Subviews,
        cache: inout ()
    ) -> CGSize {
        guard !subviews.isEmpty else {
            return .zero
        }
        let totalSpacing = spacing * CGFloat(subviews.count - 1)
        let idealWidths = subviews.map {
            $0.sizeThatFits(.unspecified).width
        }
        let fallbackContentWidth: CGFloat
        if idealWidths.count == 2 {
            fallbackContentWidth = max(
                idealWidths[0] * 3 / 2,
                idealWidths[1] * 3
            )
        } else {
            fallbackContentWidth = idealWidths.reduce(0, +)
        }
        let width = proposal.width ?? fallbackContentWidth + totalSpacing
        let widths = itemWidths(
            totalWidth: width,
            count: subviews.count
        )
        let height = zip(subviews, widths).map { subview, width in
            subview.sizeThatFits(
                ProposedViewSize(width: width, height: proposal.height)
            ).height
        }.max() ?? 0
        return CGSize(width: width, height: height)
    }

    func placeSubviews(
        in bounds: CGRect,
        proposal: ProposedViewSize,
        subviews: Subviews,
        cache: inout ()
    ) {
        guard !subviews.isEmpty else {
            return
        }
        let widths = itemWidths(
            totalWidth: bounds.width,
            count: subviews.count
        )
        var x = bounds.minX
        for (index, subview) in subviews.enumerated() {
            let itemWidth = widths[index]
            let itemProposal = ProposedViewSize(
                width: itemWidth,
                height: bounds.height
            )
            let itemHeight = subview.sizeThatFits(itemProposal).height
            subview.place(
                at: CGPoint(
                    x: x,
                    y: bounds.midY
                ),
                anchor: .leading,
                proposal: ProposedViewSize(
                    width: itemWidth,
                    height: itemHeight
                )
            )
            x += itemWidth + spacing
        }
    }
}

@MainActor
struct ThemeHomeView: View {
    enum Path: Hashable {
        case edit(index: Int?)
    }

    @Namespace private var namespace
    @Environment(KeyboardConfigurationState.self) private var keyboardConfiguration
    @State private var manager = ThemeIndexManager.load()

    @State private var path: [Path] = []
    @State private var isSaveErrorPresented = false
    /// 削除するかを確かめている着せ替えの番号
    @State private var deletionTarget: Int?
    @State private var listWidth: CGFloat = 400
    @Environment(\.displayScale) private var displayScale

    private func theme(at index: Int) -> AzooKeyTheme? {
        do {
            // 見本は行の幅の2/3で表示するので、背景画像はその大きさで読む
            return try manager.theme(at: index, maxPictureSize: Int((listWidth * displayScale * 2 / 3).rounded(.up)))
        } catch {
            debug(error)
            return nil
        }
    }

    @MainActor
    private func circle(width: CGFloat, systemName: String, color: Color) -> some View {
        Circle()
            .fill(color)
            .frame(width: width, height: width)
            .overlay {
                Image(systemName: systemName)
                    .font(Font.system(size: width / 2).weight(.bold))
                    .foregroundStyle(.white)
            }
    }

    private var tab: KeyboardTab.ExistentialTab {
        switch keyboardConfiguration.japaneseLayout {
        case .flick:
            return .flick_hira
        case .qwerty:
            return .qwerty_hira
        }
    }

    private func updateManager(_ update: (inout ThemeIndexManager) throws -> Void) {
        do {
            try update(&manager)
        } catch {
            debug(error)
            isSaveErrorPresented = true
        }
    }

    /// 読み上げで着せ替えを区別する名前。名前の無いものは番号で呼ぶ
    private func themeName(at index: Int) -> Text {
        if let title = manager.themeTitle(at: index) {
            Text(title)
        } else {
            Text("着せ替え\(index)")
        }
    }

    private func selectionMark(systemName: String, label: Text) -> some View {
        circle(width: 80, systemName: systemName, color: .blue)
            .accessibilityElement()
            .accessibilityLabel(label)
            .accessibilityAddTraits(.isSelected)
    }

    private var isConfirmingDeletion: Binding<Bool> {
        Binding(get: { deletionTarget != nil }, set: { if !$0 { deletionTarget = nil } })
    }

    /// 読み込めない着せ替えも一覧に残し、消せるようにする
    private func unreadableThemeRow(at index: Int) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Label {
                Text("\(themeName(at: index))を読み込めませんでした")
            } icon: {
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundStyle(.orange)
            }
            Button(role: .destructive) {
                deletionTarget = index
            } label: {
                Text("削除する")
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.borderless)
            .accessibilityLabel(Text("\(themeName(at: index))を削除"))
        }
        // 区切り線の左端を、着せ替えの行とそろえる
        .alignmentGuide(.listRowSeparatorLeading) { $0[.leading] }
    }

    @MainActor @ViewBuilder
    private var listSection: some View {
        let tab = tab
        ForEach(manager.indices, id: \.self) { index in
            if let theme = theme(at: index) {
                ThemeRowLayout(spacing: 8) {
                    ZStack {
                        KeyboardPreview(
                            theme: theme,
                            sizing: .fitToExtension,
                            defaultTab: tab
                        )
                        .accessibilityElement(children: .contain)
                        .accessibilityIdentifier("theme-keyboard-preview")
                        .disabled(true)
                        .overlay {
                            if manager.selectedIndex == index || manager.selectedIndexInDarkMode == index {
                                Color.black.opacity(0.3)
                            }
                        }
                        .background {
                            Rectangle()
                                .foregroundStyle(.systemGray4)
                        }
                        .onTapGesture {
                            if manager.selectedIndex != index && manager.selectedIndexInDarkMode != index {
                                updateManager { try $0.select(at: index) }
                            }
                        }
                        .overlay(alignment: .bottom) {
                            if let title = manager.themeTitle(at: index) {
                                Label(title, systemImage: "photo")
                                    .labelStyle(LiquidLabelStyle())
                                    .labelStyle(.titleOnly)
                                    // 縮めた見本の上に載せるので、大きくすると選択中の印に重なる
                                    .dynamicTypeSize(...DynamicTypeSize.large)
                            }
                        }
                        if manager.selectedIndex == manager.selectedIndexInDarkMode,
                           manager.selectedIndex == index {
                            selectionMark(systemName: "checkmark", label: themeName(at: index))
                                .matchedGeometryEffect(id: "selected_theme_checkmark", in: namespace)
                        } else if manager.selectedIndex == index {
                            selectionMark(systemName: "sun.max.fill", label: Text("\(themeName(at: index))をライトモードで使用中"))
                                .matchedGeometryEffect(id: "selected_theme_light", in: namespace)
                        } else if manager.selectedIndexInDarkMode == index {
                            selectionMark(systemName: "moon.fill", label: Text("\(themeName(at: index))をダークモードで使用中"))
                                .matchedGeometryEffect(id: "selected_theme_dark", in: namespace)
                        }
                    }
                    VStack {
                        if manager.selectedIndex == manager.selectedIndexInDarkMode {
                            if manager.selectedIndex != index {
                                Button("選択", systemImage: "checkmark") {
                                    updateManager { try $0.select(at: index) }
                                }
                                .accessibilityLabel(Text("\(themeName(at: index))を選択"))
                            }
                        } else {
                            if manager.selectedIndex != index {
                                Button("ライトモード", systemImage: "sun.max.fill") {
                                    updateManager { try $0.selectForLightMode(at: index) }
                                }
                                .accessibilityLabel(Text("\(themeName(at: index))をライトモードで使用"))
                            }
                            if manager.selectedIndexInDarkMode != index {
                                Button("ダークモード", systemImage: "moon.fill") {
                                    updateManager { try $0.selectForDarkMode(at: index) }
                                }
                                .accessibilityLabel(Text("\(themeName(at: index))をダークモードで使用"))
                            }
                        }
                        if index > 0 {
                            Button("編集", systemImage: "slider.horizontal.3") {
                                self.path.append(.edit(index: index))
                            }
                            .accessibilityLabel(Text("\(themeName(at: index))を編集"))
                        }
                    }
                    .labelStyle(.iconOnly)
                    .buttonStyle(LargeButtonStyle(backgroundColor: .systemGray5))
                }
                .contextMenu {
                    if self.manager.selectedIndex == self.manager.selectedIndexInDarkMode {
                        Button("ライトモードで使用", systemImage: "sun.max.fill") {
                            updateManager { try $0.selectForLightMode(at: index) }
                        }
                        Button("ダークモードで使用", systemImage: "moon.fill") {
                            updateManager { try $0.selectForDarkMode(at: index) }
                        }
                    }
                    if index > 0 {
                        Button("編集する", systemImage: "slider.horizontal.3") {
                            self.path.append(.edit(index: index))
                        }
                        Button("削除する", systemImage: "trash", role: .destructive) {
                            deletionTarget = index
                        }
                    }
                }
            } else {
                unreadableThemeRow(at: index)
            }
        }
        .animation(.easeIn(duration: 0.15), value: manager.selectedIndex)
        .animation(.easeIn(duration: 0.15), value: manager.selectedIndexInDarkMode)
    }

    var body: some View {
        NavigationStack(path: $path) {
            Form {
                Section(header: Text("作る")) {
                    Button("着せ替えを作成") {
                        path.append(.edit(index: nil))
                    }
                }
                if LiquidGlass.isSupported {
                    Section(header: Text("効果")) {
                        BoolSettingView(.liquidGlass)
                    }
                }
                Section {
                    listSection
                } header: {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("選ぶ")
                        HiddenKeyboardChangesNote()
                            .font(.footnote.weight(.regular))
                            .textCase(nil)
                    }
                }
            }
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width in
                if width > 0 { listWidth = width }
            }
            .navigationTitle(Text("着せ替え"))
            .navigationBarTitleDisplayMode(.large)
            .onReloadSettings {
                manager = ThemeIndexManager.load()
                keyboardConfiguration.reloadLayouts()
            }
            .alert("着せ替えの変更を保存できませんでした", isPresented: $isSaveErrorPresented) {
                Button("OK", role: .cancel) {}
            } message: {
                Text("端末の空き容量を確認して、もう一度お試しください。")
            }
            .alert("この着せ替えを削除しますか？", isPresented: isConfirmingDeletion, presenting: deletionTarget) { index in
                Button("キャンセル", role: .cancel) {}
                Button("削除する", role: .destructive) {
                    updateManager { try $0.remove(index: index) }
                }
            } message: { _ in
                Text("この操作は取り消せません。")
            }
            .navigationDestination(for: Path.self) { destination in
                switch destination {
                case let .edit(index: index):
                    ThemeEditView(index: index, manager: $manager)
                }
            }
        }
    }
}
