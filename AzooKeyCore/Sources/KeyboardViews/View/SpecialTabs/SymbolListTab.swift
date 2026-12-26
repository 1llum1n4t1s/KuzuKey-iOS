import KeyboardThemes
import SwiftUI

/// 記号を分類ごとに選んで入力するタブ。
@MainActor
struct SymbolListTab<Extension: ApplicationSpecificKeyboardViewExtension>: View {
    @EnvironmentObject private var variableStates: VariableStates
    @Environment(Extension.Theme.self) private var theme
    @Environment(\.userActionManager) private var action

    @State private var selectedCategory: SymbolListCategory = .common
    /// 入力するたびに並びが変わると押し間違えるので、分類を開いたときの履歴を表示し続ける。
    @State private var recentSymbols: [String] = []

    private let columnCount = 4
    private let visibleRowCount: CGFloat = 4

    private var keysHeight: CGFloat {
        TabDependentDesign(
            width: 1,
            height: 1,
            interfaceSize: variableStates.interfaceSize,
            layoutContext: variableStates.layoutContext
        ).keysHeight
    }

    private var footerHeight: CGFloat {
        keysHeight * 0.2
    }

    private var listHeight: CGFloat {
        keysHeight - footerHeight
    }

    private var keySize: CGSize {
        .init(
            width: (variableStates.interfaceSize.width - 9) / CGFloat(columnCount),
            height: listHeight / visibleRowCount
        )
    }

    private var symbols: [String] {
        selectedCategory == .recent ? recentSymbols : selectedCategory.symbols
    }

    var body: some View {
        VStack(spacing: 0) {
            symbolList
                .frame(height: listHeight)
            footer
                .frame(height: footerHeight)
        }
        .frame(width: variableStates.interfaceSize.width)
        // 枠の大きさが決まっているので、キーの文字と同じ上限で止める
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .onAppear {
            self.updateRecentSymbols()
        }
        .onChange(of: selectedCategory) { (_, _) in
            self.updateRecentSymbols()
        }
    }

    private var symbolList: some View {
        ScrollView(.vertical) {
            LazyVGrid(
                columns: Array(repeating: GridItem(.fixed(keySize.width), spacing: 0), count: columnCount),
                spacing: 0
            ) {
                ForEach(symbols, id: \.self) { symbol in
                    SimpleKeyView<Extension>(
                        model: SymbolKeyModel<Extension>(symbol: symbol),
                        width: keySize.width - 6,
                        height: keySize.height - 7
                    )
                    .overlay(alignment: .topTrailing) {
                        if SymbolListCategory.showsHalfwidthMark(for: symbol) {
                            Text("半")
                                .font(.caption2)
                                .foregroundStyle(theme.textColor.color.opacity(0.7))
                                .padding(4)
                                .allowsHitTesting(false)
                                .accessibilityHidden(true)
                        }
                    }
                    // 標準のキーボードと同じすき間（横6pt、縦7pt）にする
                    .padding(.horizontal, 3)
                    .padding(.vertical, 3.5)
                }
            }
        }
        // 分類を変えたときに、一覧の先頭から表示する
        .id(selectedCategory)
        .overlay {
            if symbols.isEmpty {
                Text("使った記号がここに並びます")
                    .foregroundStyle(theme.resultTextColor.color)
            }
        }
    }

    private var footer: some View {
        HStack(spacing: 6) {
            Button("戻る", systemImage: "chevron.left") {
                KeyboardFeedback<Extension>.tabOrOtherKey()
                self.action.registerAction(.moveTab(.system(.last_tab)), variableStates: variableStates)
            }
            .labelStyle(.iconOnly)
            .foregroundStyle(theme.keyAccentColor == nil ? theme.textColor.color : theme.keyAccentTextColor)
            .frame(width: 48, height: footerHeight - 6)
            .background(theme.keyAccentColor ?? theme.specialKeyFillColor.color, in: RoundedRectangle(cornerRadius: 8))
            .contentShape(Rectangle())
            .buttonStyle(.plain)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 0) {
                    ForEach(SymbolListCategory.allCases, id: \.self) { category in
                        categoryButton(category)
                    }
                }
            }

            SimpleKeyView<Extension>(
                model: SimpleKeyModel<Extension>(
                    keyLabelType: .image("delete.left"),
                    unpressedKeyColorType: .special,
                    pressActions: [.delete(1)],
                    longPressActions: .init(repeat: [.delete(1)])
                ),
                width: 48,
                height: footerHeight - 6
            )
        }
        .padding(.horizontal, 7.5)
    }

    private func categoryButton(_ category: SymbolListCategory) -> some View {
        let isSelected = category == selectedCategory
        return Button {
            KeyboardFeedback<Extension>.tabOrOtherKey()
            self.selectedCategory = category
        } label: {
            Group {
                if category == .recent {
                    Image(systemName: "clock")
                } else {
                    Text(category.title)
                }
            }
            .font(.subheadline.weight(isSelected ? .bold : .regular))
            .foregroundStyle(theme.resultTextColor.color)
            .padding(.horizontal, 12)
            .frame(minWidth: 44)
            .frame(height: footerHeight - 6)
            .background(
                isSelected ? theme.pushedKeyFillColor.color.opacity(0.5) : .clear,
                in: RoundedRectangle(cornerRadius: 8)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(category.title))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func updateRecentSymbols() {
        self.recentSymbols = variableStates.keyboardInternalSettingManager.tabCharacterPreference.getRecentlyUsed(for: .system(.symbol), count: 48)
    }
}

enum SymbolListCategory: CaseIterable {
    case recent
    case common
    case width
    case brackets
    case arrows
    case domains

    var title: LocalizedStringKey {
        switch self {
        case .recent: "履歴"
        case .common: "常用"
        case .width: "全角半角"
        case .brackets: "カッコ"
        case .arrows: "矢印"
        case .domains: "ドメイン"
        }
    }

    var symbols: [String] {
        switch self {
        case .recent:
            []
        case .common:
            [
                ".", ",", "?", "!",
                "♪", "→", "♡", "☆",
                "@", "#", "&", "*",
                "…", "-", ":", ";",
                "[]", "()", "_", "/",
                "。", "、", "？", "！",
                "・", "〜", "「」", "『』",
                "★", "♥", "※", "〒",
                "○", "●", "◎", "×",
                "△", "▲", "▽", "▼",
                "□", "■", "◇", "◆",
                "+", "=", "%", "¥",
                "÷", "±", "≠", "∞",
                "℃", "°", "♀", "♂",
            ]
        case .width:
            [
                ".", "．", ",", "，",
                "?", "？", "!", "！",
                "@", "＠", "#", "＃",
                "&", "＆", "*", "＊",
                "%", "％", "¥", "￥",
                "$", "＄", "+", "＋",
                "-", "－", "=", "＝",
                "/", "／", "\\", "＼",
                ":", "：", ";", "；",
                "_", "＿", "|", "｜",
                "~", "～", "^", "＾",
                "\"", "＂", "'", "＇",
                "`", "｀", "ｰ", "ー",
                "｡", "。", "､", "、",
                "･", "・", "ﾞ", "゛",
            ]
        case .brackets:
            [
                "「」", "『』", "（）", "()",
                "【】", "［］", "[]", "〔〕",
                "｛｝", "{}", "〈〉", "《》",
                "＜＞", "<>", "｢｣", "“”",
                "‘’", "\"\"", "''", "〝〟",
                "「", "」", "『", "』",
                "（", "）", "(", ")",
                "【", "】", "［", "］",
                "〔", "〕", "｛", "｝",
                "〈", "〉", "《", "》",
            ]
        case .arrows:
            [
                "→", "←", "↑", "↓",
                "↗", "↘", "↙", "↖",
                "⇒", "⇐", "⇑", "⇓",
                "⇔", "↔", "↕", "⇄",
                "↩", "↪", "↻", "↺",
                "➡", "⬅", "⬆", "⬇",
            ]
        case .domains:
            [
                ".com", ".jp", ".co.jp", ".ne.jp",
                ".net", ".org", ".or.jp", ".ac.jp",
                "www.", "https://", "http://", "@",
                "@gmail.com", "@icloud.com", "@outlook.jp", "@yahoo.co.jp",
                "@docomo.ne.jp", "@au.com", "@ezweb.ne.jp", "@softbank.ne.jp",
            ]
        }
    }

    /// 全角の記号と見分けられるように、半角の記号には印を付ける。
    static func showsHalfwidthMark(for symbol: String) -> Bool {
        symbol.count <= 2 && symbol.unicodeScalars.allSatisfy { scalar in
            scalar.isASCII || scalar == "¥" || (0xFF61 ... 0xFF9F).contains(scalar.value)
        }
    }
}

private struct SymbolKeyModel<Extension: ApplicationSpecificKeyboardViewExtension>: SimpleKeyModelProtocol {
    let symbol: String
    let unpressedKeyColorType: SimpleUnpressedKeyColorType = .normal

    func label(width: CGFloat, states _: VariableStates) -> KeyLabel<Extension> {
        KeyLabel(.text(symbol), width: width)
    }
    func pressActions(variableStates _: VariableStates) -> [ActionType] {
        [.input(symbol)]
    }
    func longPressActions(variableStates _: VariableStates) -> LongpressActionType {
        .none
    }
    func additionalOnPress(variableStates: VariableStates) {
        variableStates.keyboardInternalSettingManager.update(\.tabCharacterPreference) { value in
            value.setUsed(base: symbol, for: .system(.symbol))
        }
    }
    func feedback(variableStates _: VariableStates) {
        KeyboardFeedback<Extension>.click()
    }
}
