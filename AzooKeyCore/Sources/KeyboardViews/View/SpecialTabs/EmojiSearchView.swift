import enum KanaKanjiConverterModule.ConverterBehaviorSemantics
import KeyboardThemes
import SwiftUI

@MainActor
struct EmojiSearchLayout {
    let isInline: Bool
    let fieldRowHeight: CGFloat

    init(_ variableStates: VariableStates) {
        let keysHeight = PaletteMetrics(variableStates).keysHeight
        self.isInline = keysHeight < 180
        self.fieldRowHeight = isInline ? 0 : min(44, keysHeight * 0.19)
    }
}

private struct EmojiSearchFieldBackground<Extension: ApplicationSpecificKeyboardViewExtension>: ViewModifier {
    @Environment(Extension.Theme.self) private var theme
    @Environment(\.usesLiquidGlass) private var usesLiquidGlass

    func body(content: Content) -> some View {
        content
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background {
                if #available(iOS 26, macOS 26, *), usesLiquidGlass {
                    GlassBarBackground<Extension>()
                } else {
                    RoundedRectangle(cornerRadius: 10)
                        .fill(theme.prominentBackgroundColor)
                }
            }
            .padding(.vertical, 3)
    }
}

@MainActor
struct EmojiSearchFieldButton<Extension: ApplicationSpecificKeyboardViewExtension>: View {
    let action: () -> Void

    @Environment(Extension.Theme.self) private var theme

    var body: some View {
        Button {
            KeyboardFeedback<Extension>.tabOrOtherKey()
            action()
        } label: {
            HStack(spacing: 9) {
                Image(systemName: "magnifyingglass")
                Text("絵文字を検索")
                    .lineLimit(1)
                Spacer(minLength: 0)
            }
            .font(.system(size: 15))
            .foregroundStyle(theme.placeholderTextColor)
            .padding(.horizontal, 12)
            .modifier(EmojiSearchFieldBackground<Extension>())
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("絵文字を検索")
        .accessibilityAddTraits(.isSearchField)
    }
}

@MainActor
struct EmojiSearchView<Extension: ApplicationSpecificKeyboardViewExtension>: View {
    let target: [ConverterBehaviorSemantics.ReplacementTarget]

    @Environment(\.userActionManager) private var action
    @Environment(Extension.Theme.self) private var theme
    @Environment(VariableStates.self) private var variableStates
    @State private var searchQuery = ""
    @State private var recentEmojis: [(base: String, emoji: String)] = []

    private var layout: EmojiSearchLayout {
        .init(variableStates)
    }

    private var resultHeight: CGFloat {
        Design.keyboardBarAreaHeight(
            interfaceHeight: variableStates.interfaceSize.height,
            context: variableStates.layoutContext
        )
    }

    var body: some View {
        Group {
            if layout.isInline {
                HStack(spacing: 8) {
                    fieldRow
                        .frame(width: variableStates.interfaceSize.width * 0.45)
                    results
                        .modifier(SlidingDeletionPreviewModifier<Extension>(height: resultHeight))
                }
                .frame(height: resultHeight)
            } else {
                VStack(spacing: 0) {
                    results
                        .frame(height: resultHeight)
                        .modifier(SlidingDeletionPreviewModifier<Extension>(height: resultHeight))
                    fieldRow
                        .frame(height: layout.fieldRowHeight)
                        .opacity(variableStates.slidingDeletion.map { $0.trailingInset > 0 } == true ? 0 : 1)
                }
            }
        }
        .frame(width: variableStates.interfaceSize.width)
        .dynamicTypeSize(...Design.maximumDynamicTypeSize)
        .onAppear {
            self.action.setTextDocumentProxy(.preference(.ikTextField))
            let preference = variableStates.keyboardInternalSettingManager.tabCharacterPreference
            let replacements = preference.getPreferences(for: .system(.emoji))
            self.recentEmojis = preference.getRecentlyUsed(for: .system(.emoji), count: 20).map {
                (base: $0, emoji: replacements[$0, default: $0])
            }
        }
        .onDisappear {
            self.variableStates.resultModel.setSearchResults([])
        }
    }

    private var fieldRow: some View {
        HStack(spacing: 0) {
            InKeyboardSearchBar<Extension>(
                text: $searchQuery,
                configuration: .init(placeholder: String(localized: "絵文字を検索"), clearButtonMode: .always, theme: theme),
                initiallyFocused: true
            )
            .modifier(EmojiSearchFieldBackground<Extension>())
            .onChange(of: searchQuery) { (_, _) in
                self.action.registerAction(.setSearchQuery(searchQuery, target), variableStates: variableStates)
            }
            Button {
                KeyboardFeedback<Extension>.tabOrOtherKey()
                self.close()
            } label: {
                Text("閉じる")
                    .font(.system(size: 15))
                    .foregroundStyle(theme.resultTextColor.color)
                    .fixedSize()
                    .padding(.horizontal, 10)
                    .frame(minWidth: 44, maxHeight: .infinity)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("検索を閉じる")
        }
        .padding(.leading, Design.panelHorizontalPadding)
    }

    @ViewBuilder
    private var results: some View {
        let candidates = variableStates.resultModel.searchResults
        if !searchQuery.isEmpty, candidates.isEmpty {
            Text("絵文字が見つかりません")
                .font(.subheadline)
                .foregroundStyle(theme.resultTextColor.color)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: 0) {
                    if searchQuery.isEmpty {
                        ForEach(recentEmojis, id: \.base) { item in
                            emojiButton(item.emoji, base: item.base)
                        }
                    } else {
                        ForEach(candidates, id: \.id) { data in
                            if case let .text(value) = data.candidate.label {
                                emojiButton(value, base: value)
                                    .contextMenu {
                                        ResultContextMenuView(candidate: data.candidate, displayResetLearningButton: false)
                                    }
                            }
                        }
                    }
                }
                .padding(.horizontal, Design.panelHorizontalPadding)
            }
            .id(searchQuery)
        }
    }

    private func emojiButton(_ emoji: String, base: String) -> some View {
        Button {
            KeyboardFeedback<Extension>.click()
            if target == [.emoji] {
                variableStates.keyboardInternalSettingManager.update(\.tabCharacterPreference) {
                    $0.setUsed(base: base, for: .system(.emoji))
                }
            }
            self.action.registerAction(.insertMainDisplay(emoji), variableStates: variableStates)
        } label: {
            Text(emoji)
                .font(.system(size: min(34, resultHeight * 0.62)))
                .fixedSize()
                .frame(minWidth: 46)
                .frame(height: resultHeight)
        }
        .buttonStyle(EmojiButtonStyle<Extension>())
    }

    private func close() {
        self.action.finishComposition()
        self.action.setTextDocumentProxy(.preference(.main))
        self.variableStates.returnToTabBeforeSearch()
        self.action.registerActions([.moveTab(.system(.emoji_tab)), .setUpsideComponent(nil)], variableStates: variableStates)
    }
}
