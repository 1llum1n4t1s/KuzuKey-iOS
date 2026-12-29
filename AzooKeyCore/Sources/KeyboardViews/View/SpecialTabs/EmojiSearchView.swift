import enum KanaKanjiConverterModule.ConverterBehaviorSemantics
import KeyboardThemes
import SwiftUI

/// 絵文字のパネルの検索欄の置き方。
/// パネルでも検索中でも同じ場所に置き、キーボード全体の高さは変えない。
@MainActor
struct EmojiSearchLayout {
    /// キーの並びが低いときは、専用の段を作らず、結果と同じ段に並べる。
    let isInline: Bool
    /// 検索欄の段の高さ。段を作らないときは`0`
    let fieldRowHeight: CGFloat

    init(_ variableStates: VariableStates) {
        let keysHeight = PaletteMetrics(variableStates).keysHeight
        self.isInline = keysHeight < 180
        self.fieldRowHeight = isInline ? 0 : min(44, keysHeight * 0.19)
    }
}

/// 検索欄の見た目。パネルに置くボタンと、検索中の入力欄で同じものを使う。
private struct EmojiSearchFieldBackground<Extension: ApplicationSpecificKeyboardViewExtension>: ViewModifier {
    @Environment(Extension.Theme.self) private var theme

    func body(content: Content) -> some View {
        content
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(theme.prominentBackgroundColor, in: RoundedRectangle(cornerRadius: 10))
            .padding(.vertical, 3)
    }
}

/// 絵文字のパネルに置く検索欄。押すと検索を始める。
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
            .foregroundStyle(theme.resultTextColor.color.opacity(0.7))
            // 検索中の入力欄（UISearchTextField）の虫眼鏡と文字に位置を合わせる
            .padding(.horizontal, 12)
            .modifier(EmojiSearchFieldBackground<Extension>())
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("絵文字を検索")
        .accessibilityAddTraits(.isSearchField)
    }
}

/// 検索中に、候補バーの代わりに出す結果と検索欄。検索欄は、パネルと同じ場所に残す。
@MainActor
struct EmojiSearchView<Extension: ApplicationSpecificKeyboardViewExtension>: View {
    let target: [ConverterBehaviorSemantics.ReplacementTarget]

    @Environment(\.userActionManager) private var action
    @Environment(Extension.Theme.self) private var theme
    @Environment(VariableStates.self) private var variableStates
    @State private var searchQuery = ""
    /// 何も入力していないときに並べる、最近使った絵文字。選んだ直後に並びが変わらないよう、開いたときのものを使う。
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
                        // 削除キーを滑らせる溝が検索欄まで伸びるときは、重ねずに隠す
                        .opacity(variableStates.slidingDeletion.map { $0.trailingInset > 0 } == true ? 0 : 1)
                }
            }
        }
        .frame(width: variableStates.interfaceSize.width)
        // 枠の大きさが決まっているので、キーの文字と同じ上限で止める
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
                .offset(y: variableStates.barContentOffset)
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
            // 検索の語を変えたときに、先頭から表示する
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
                .offset(y: variableStates.barContentOffset)
                .frame(minWidth: 46)
                .frame(height: resultHeight)
        }
        .buttonStyle(EmojiButtonStyle<Extension>())
    }

    /// 絵文字のパネルへ戻る。
    private func close() {
        self.action.finishComposition()
        self.action.setTextDocumentProxy(.preference(.main))
        self.variableStates.returnToTabBeforeSearch()
        self.action.registerActions([.moveTab(.system(.emoji_tab)), .setUpsideComponent(nil)], variableStates: variableStates)
    }
}
