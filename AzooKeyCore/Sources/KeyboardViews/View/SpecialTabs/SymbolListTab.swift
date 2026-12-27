import KeyboardThemes
import SwiftUI

/// 記号を分類ごとに選んで入力するタブ。絵文字のパネルの中の一つとして、同じ並べ方で表示する。
@MainActor
struct SymbolListTab<Extension: ApplicationSpecificKeyboardViewExtension>: View {
    @Environment(VariableStates.self) private var variableStates
    @Environment(Extension.Theme.self) private var theme
    @Environment(\.userActionManager) private var action

    @State private var selectedCategory: SymbolListCategory = .common
    /// 入力するたびに並びが変わると押し間違えるので、分類を開いたときの履歴を表示し続ける。
    @State private var recentSymbols: [String] = []

    private var metrics: PaletteMetrics {
        .init(variableStates)
    }

    private var columnCount: Int {
        let scale: CGFloat = Design.usesPhoneLayout(context: variableStates.layoutContext) ? 1 : 1.35
        return selectedCategory.columnCount(gridWidth: metrics.gridWidth / scale)
    }

    private var cellSize: CGSize {
        let scale: CGFloat = Design.usesPhoneLayout(context: variableStates.layoutContext) ? 1 : 1.35
        return .init(width: metrics.gridWidth / CGFloat(columnCount), height: 44 * scale)
    }

    private var symbols: [String] {
        selectedCategory == .recent ? recentSymbols : selectedCategory.symbols
    }

    var body: some View {
        VStack(spacing: 0) {
            symbolList
                .frame(maxHeight: .infinity)
            categoryBar
                .frame(height: metrics.categoryBarHeight)
            footer
                .frame(height: metrics.footerHeight)
        }
        .frame(width: variableStates.interfaceSize.width, height: metrics.keysHeight)
        // 枠の大きさが決まっているので、キーの文字と同じ上限で止める
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .onAppear {
            variableStates.barState = .none
            self.updateRecentSymbols()
            if !recentSymbols.isEmpty {
                self.selectedCategory = .recent
            }
        }
        .onChange(of: selectedCategory) { (_, _) in
            self.updateRecentSymbols()
        }
    }

    private var symbolList: some View {
        ScrollView(.vertical) {
            LazyVGrid(
                columns: Array(repeating: GridItem(.fixed(cellSize.width), spacing: 0), count: columnCount),
                spacing: 0
            ) {
                ForEach(symbols, id: \.self) { symbol in
                    symbolButton(symbol)
                }
            }
            if let next = selectedCategory.next {
                PaletteNextButton<Extension>(title: next.title) {
                    self.selectedCategory = next
                }
            }
        }
        // 分類を変えたときに、一覧の先頭から表示する
        .id(selectedCategory)
    }

    private func symbolButton(_ symbol: String) -> some View {
        Button {
            KeyboardFeedback<Extension>.click()
            variableStates.keyboardInternalSettingManager.update(\.tabCharacterPreference) { value in
                value.setUsed(base: symbol, for: .system(.symbol))
            }
            self.action.registerAction(.input(symbol), variableStates: variableStates)
        } label: {
            Text(symbol)
                .font(.system(size: symbol.count > 2 ? 15 : 21))
                // 履歴の狭いボタンでも、長い文字列を途中で切らない
                .lineLimit(symbol.count > 8 ? 2 : 1)
                .minimumScaleFactor(0.4)
                .foregroundStyle(theme.textColor.color)
                .padding(.horizontal, 2)
                .frame(width: max(0, cellSize.width - 5), height: cellSize.height - 5)
        }
        .buttonStyle(SymbolButtonStyle<Extension>())
        .accessibilityValue(selectedCategory.width(of: symbol).map { Text($0.name) } ?? Text(verbatim: ""))
        .overlay(alignment: .topTrailing) {
            if SymbolListCategory.showsHalfwidthMark(for: symbol) {
                Text(verbatim: CandidateCharacterWidth.half.mark)
                    .font(.system(size: 9))
                    .foregroundStyle(theme.textColor.color.opacity(0.7))
                    .padding(3)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
        }
        .frame(width: cellSize.width, height: cellSize.height)
    }

    private var categoryBar: some View {
        HStack(spacing: 0) {
            ForEach(SymbolListCategory.allCases, id: \.self) { category in
                if category != .recent || !recentSymbols.isEmpty {
                    categoryButton(category)
                }
            }
        }
        .padding(.horizontal, 7.5)
    }

    private func categoryButton(_ category: SymbolListCategory) -> some View {
        let isSelected = category == selectedCategory
        return PaletteCategoryButton<Extension, _>(title: category.title, isSelected: isSelected) {
            self.selectedCategory = category
        } label: {
            Group {
                if let sample = category.sample {
                    Text(verbatim: sample)
                        .minimumScaleFactor(0.4)
                } else {
                    Image(systemName: "clock")
                }
            }
            .font(.system(size: min(17, metrics.gridWidth / CGFloat(SymbolListCategory.allCases.count) * 0.5), weight: isSelected ? .semibold : .regular))
        }
    }

    private var footer: some View {
        HStack(spacing: metrics.footerSpacing) {
            PaletteReturnKey<Extension>()
            PaletteSwitch<Extension>(isSymbol: true)
            Button {
                KeyboardFeedback<Extension>.click()
                self.action.registerAction(.input(" "), variableStates: variableStates)
            } label: {
                Text("空白")
                    .font(.subheadline)
                    .lineLimit(1)
                    .minimumScaleFactor(0.4)
                    .foregroundStyle(theme.textColor.color)
                    .frame(maxWidth: .infinity)
                    .frame(height: metrics.footerButtonHeight)
            }
            .buttonStyle(SymbolButtonStyle<Extension>(hitHeight: metrics.footerHeight))
            PaletteDeleteKey<Extension>()
        }
        .padding(.horizontal, 7.5)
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

    /// 分類のボタンに見せる代表の記号
    var sample: String? {
        switch self {
        case .recent: nil
        case .common: "♪☆"
        case .width: "Ａa"
        case .brackets: "「」"
        case .arrows: "→"
        case .domains: ".com"
        }
    }

    var next: Self? {
        let all = Self.allCases
        return all.firstIndex(of: self).flatMap { all.indices.contains($0 + 1) ? all[$0 + 1] : nil }
    }

    /// 全角と半角の組が横に並ぶように、列は偶数にする。長い文字列の分類は幅を広く取る。
    func columnCount(gridWidth: CGFloat) -> Int {
        let width: CGFloat = self == .domains ? 110 : 42
        let count = Int(gridWidth / width)
        return self == .domains ? max(1, count) : max(2, count / 2 * 2)
    }

    var symbols: [String] {
        switch self {
        case .recent:
            []
        // 全角と半角の両方がある記号は、全角、半角の順に隣り合わせる。段をまたがないように、組は偶数番目から始める
        case .common:
            [
                "、", "､", "。", "｡",
                "？", "?", "！", "!",
                "・", "･", "〜", "~",
                "♪", "→", "♡", "☆",
                "…", "※", "★", "♥",
                "．", ".", "，", ",",
                "＠", "@", "＃", "#",
                "＆", "&", "＊", "*",
                "－", "-", "＿", "_",
                "：", ":", "；", ";",
                "／", "/", "＋", "+",
                "＝", "=", "％", "%",
                "￥", "¥", "「」", "｢｣",
                "（）", "()", "［］", "[]",
                "『』", "〒", "○", "●",
                "◎", "×", "△", "▲",
                "▽", "▼", "□", "■",
                "◇", "◆", "÷", "±",
                "≠", "∞", "℃", "°",
                "♀", "♂",
            ]
        case .width:
            [
                "．", ".", "，", ",",
                "？", "?", "！", "!",
                "＠", "@", "＃", "#",
                "＆", "&", "＊", "*",
                "％", "%", "￥", "¥",
                "＄", "$", "＋", "+",
                "－", "-", "＝", "=",
                "／", "/", "＼", "\\",
                "：", ":", "；", ";",
                "＿", "_", "｜", "|",
                "～", "~", "＾", "^",
                "＂", "\"", "＇", "'",
                "｀", "`", "ー", "ｰ",
                "。", "｡", "、", "､",
                "・", "･", "゛", "ﾞ",
            ]
        case .brackets:
            [
                "「」", "｢｣", "（）", "()",
                "［］", "[]", "｛｝", "{}",
                "＜＞", "<>", "“”", "\"\"",
                "‘’", "''", "『』", "【】",
                "〔〕", "〈〉", "《》", "〝〟",
                "「", "｢", "」", "｣",
                "（", "(", "）", ")",
                "［", "[", "］", "]",
                "｛", "{", "｝", "}",
                "『", "』", "【", "】",
                "〔", "〕", "〈", "〉",
                "《", "》",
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

    /// 読み上げで伝える幅。「全角半角」の分類は、全角と半角の組だけを並べている。
    func width(of symbol: String) -> CandidateCharacterWidth? {
        if Self.showsHalfwidthMark(for: symbol) {
            return .half
        }
        return self == .width ? .full : CandidateCharacterWidth(symbol).flatMap { $0 == .full ? .full : nil }
    }

    /// 全角の記号と見分けられるように、半角の記号には印を付ける。
    static func showsHalfwidthMark(for symbol: String) -> Bool {
        symbol.count <= 2 && symbol.unicodeScalars.allSatisfy { scalar in
            scalar.isASCII || scalar == "¥" || (0xFF61 ... 0xFF9F).contains(scalar.value)
        }
    }
}

private struct SymbolButtonStyle<Extension: ApplicationSpecificKeyboardViewExtension>: ButtonStyle {
    /// 見た目より高くする場合の、押せる範囲の高さ
    var hitHeight: CGFloat?

    @Environment(Extension.Theme.self) private var theme

    func makeBody(configuration: Configuration) -> some View {
        let color = configuration.isPressed ? theme.pushedKeyFillColor : theme.normalKeyFillColor
        configuration.label
            .background {
                RoundedRectangle(cornerRadius: 8)
                    .fill(color.color)
                    .blendMode(color.blendMode)
            }
            .frame(height: hitHeight)
            .contentShape(Rectangle())
    }
}
