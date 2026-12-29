import KeyboardThemes
import SwiftUI

/// 記号を分類ごとに選んで入力するタブ。絵文字のパネルと同じ並べ方で表示する。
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

    private var scale: CGFloat {
        Design.usesPhoneLayout(context: variableStates.layoutContext) ? 1 : 1.35
    }

    private var sections: [SymbolListSection] {
        selectedCategory == .recent ? SymbolListSection.recent(recentSymbols) : selectedCategory.sections
    }

    var body: some View {
        VStack(spacing: 0) {
            symbolList
                .frame(maxHeight: .infinity)
            categoryBar
                .frame(height: metrics.categoryBarHeight)
        }
        .frame(width: variableStates.interfaceSize.width, height: metrics.keysHeight)
        // 枠の大きさが決まっているので、キーの文字と同じ上限で止める
        .dynamicTypeSize(...Design.maximumDynamicTypeSize)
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
            let sections = self.sections
            if sections.isEmpty {
                PaletteEmptyHistory<Extension>(message: "使った記号がここに並びます")
            }
            LazyVStack(spacing: 0) {
                ForEach(sections) { section in
                    self.sectionView(section)
                }
            }
        }
        // 分類を変えたときに、一覧の先頭から表示する
        .id(selectedCategory)
    }

    @ViewBuilder
    private func sectionView(_ section: SymbolListSection) -> some View {
        let columnCount = section.columnCount(gridWidth: metrics.gridWidth / scale)
        let cellSize = CGSize(width: metrics.gridWidth / CGFloat(columnCount), height: 44 * scale)
        if let title = section.title {
            Text(title)
                .font(.system(size: 13 * scale))
                .foregroundStyle(theme.resultTextColor.color)
                .frame(width: max(0, metrics.gridWidth - 5), alignment: .leading)
                .padding(.top, 8)
                .padding(.bottom, 2)
                .accessibilityAddTraits(.isHeader)
        }
        LazyVGrid(
            columns: Array(repeating: GridItem(.fixed(cellSize.width), spacing: 0), count: columnCount),
            spacing: 0
        ) {
            ForEach(section.symbols, id: \.self) { symbol in
                symbolButton(symbol, cellSize: cellSize)
            }
        }
    }

    private func symbolButton(_ symbol: String, cellSize: CGSize) -> some View {
        Button {
            KeyboardFeedback<Extension>.click()
            variableStates.keyboardInternalSettingManager.update(\.tabCharacterPreference) { value in
                value.setUsed(base: symbol, for: .system(.symbol))
            }
            self.action.registerActions(ActionType.inputSymbol(symbol), variableStates: variableStates)
        } label: {
            Text(symbol)
                .font(.system(size: symbol.count > 2 ? 15 : 21))
                .lineLimit(1)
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
                categoryButton(category)
            }
        }
        .padding(.horizontal, Design.panelHorizontalPadding)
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

    private func updateRecentSymbols() {
        self.recentSymbols = variableStates.keyboardInternalSettingManager.tabCharacterPreference.getRecentlyUsed(for: .system(.symbol), count: 48)
    }
}

/// 一覧の中のまとまり。顔文字やドメインのような長い文字列は、幅の広いボタンで並べる。
struct SymbolListSection: Identifiable {
    let id: Int
    var title: LocalizedStringKey?
    let symbols: [String]
    let isWide: Bool

    /// 全角と半角の組が横に並ぶように、狭いボタンの列は偶数にする。
    func columnCount(gridWidth: CGFloat) -> Int {
        let count = Int(gridWidth / (isWide ? 110 : 42))
        return isWide ? max(1, count) : max(2, count / 2 * 2)
    }

    /// 履歴は、1文字の記号と長い文字列を分けて並べる。
    static func recent(_ symbols: [String]) -> [Self] {
        let isLong: (String) -> Bool = { $0.count > 3 }
        return [
            Self(id: 0, symbols: symbols.filter { !isLong($0) }, isWide: false),
            Self(id: 1, symbols: symbols.filter(isLong), isWide: true),
        ].filter { !$0.symbols.isEmpty }
    }
}

enum SymbolListCategory: CaseIterable {
    case recent
    case common
    case kaomoji
    case width
    case brackets
    case arrows
    case greek
    case math
    case units
    case domains

    var title: LocalizedStringKey {
        switch self {
        case .recent: "履歴"
        case .common: "常用"
        case .kaomoji: "顔文字"
        case .width: "全角半角"
        case .brackets: "カッコ"
        case .arrows: "矢印"
        case .greek: "ギリシャ文字"
        case .math: "数学"
        case .units: "数字と単位"
        case .domains: "ドメイン"
        }
    }

    /// 分類のボタンに見せる代表の記号
    var sample: String? {
        switch self {
        case .recent: nil
        case .common: "♪☆"
        case .kaomoji: "(^^)"
        case .width: "Ａa"
        case .brackets: "「」"
        case .arrows: "→"
        case .greek: "αβ"
        case .math: "√∑"
        case .units: "①"
        case .domains: ".com"
        }
    }

    var sections: [SymbolListSection] {
        switch self {
        case .recent:
            []
        case .kaomoji:
            Kaomoji.groups.enumerated().map { index, group in
                SymbolListSection(id: index, title: group.title, symbols: group.faces, isWide: true)
            }
        default:
            [SymbolListSection(id: 0, symbols: symbols, isWide: self == .domains)]
        }
    }

    var symbols: [String] {
        switch self {
        case .recent:
            []
        case .kaomoji:
            Kaomoji.groups.flatMap(\.faces)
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
                "♀", "♂", "♬", "♩",
                "♭", "♯", "✓", "•",
                "†", "‡", "§", "¶",
                "々", "〆", "‥", "―",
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
        // 大文字、小文字の順に隣り合わせる
        case .greek:
            [
                "Α", "α", "Β", "β", "Γ", "γ", "Δ", "δ",
                "Ε", "ε", "Ζ", "ζ", "Η", "η", "Θ", "θ",
                "Ι", "ι", "Κ", "κ", "Λ", "λ", "Μ", "μ",
                "Ν", "ν", "Ξ", "ξ", "Ο", "ο", "Π", "π",
                "Ρ", "ρ", "Σ", "σ", "Τ", "τ", "Υ", "υ",
                "Φ", "φ", "Χ", "χ", "Ψ", "ψ", "Ω", "ω",
                "ς", "ϕ", "ϑ", "ϵ",
            ]
        case .math:
            [
                "＋", "+", "－", "-", "＝", "=", "％", "%",
                "＜", "<", "＞", ">",
                "±", "∓", "×", "÷", "≠", "≒", "≈", "≡",
                "≦", "≧", "≤", "≥", "≪", "≫", "∝", "∞",
                "√", "∛", "∑", "∏", "∫", "∬", "∮", "∂",
                "∇", "′", "″", "°", "∠", "⊥", "∥", "∽",
                "≅", "⌒", "∴", "∵", "∈", "∋", "∉", "∅",
                "⊂", "⊃", "⊆", "⊇", "⊄", "⊊", "∪", "∩",
                "∧", "∨", "¬", "⇒", "⇔", "∀", "∃", "∄",
                "⊕", "⊖", "⊗", "⊙", "ℕ", "ℤ", "ℚ", "ℝ",
                "ℂ", "ℵ", "ℏ", "ℓ", "⁰", "¹", "²", "³",
                "⁴", "⁵", "⁶", "⁷", "⁸", "⁹", "⁺", "⁻",
                "ⁿ", "ˣ", "₀", "₁", "₂", "₃", "₄", "₅",
                "₆", "₇", "₈", "₉", "₊", "₋", "ₙ", "ₓ",
                "½", "⅓", "⅔", "¼", "¾", "⅕", "⅙", "⅛",
            ]
        case .units:
            [
                "①", "②", "③", "④", "⑤", "⑥", "⑦", "⑧",
                "⑨", "⑩", "⑪", "⑫", "⑬", "⑭", "⑮", "⑯",
                "⑰", "⑱", "⑲", "⑳",
                "Ⅰ", "Ⅱ", "Ⅲ", "Ⅳ", "Ⅴ", "Ⅵ", "Ⅶ", "Ⅷ",
                "Ⅸ", "Ⅹ", "ⅰ", "ⅱ", "ⅲ", "ⅳ", "ⅴ", "ⅵ",
                "ⅶ", "ⅷ", "ⅸ", "ⅹ",
                "℃", "℉", "°", "‰", "㎜", "㎝", "㎞", "㏊",
                "㎡", "㎥", "㎎", "㎏", "㏄", "㎖", "㍑", "㌘",
                "Å", "Ω", "µ", "㎐",
                "€", "£", "¢", "₩", "₹", "₿", "№", "℡",
                "㈱", "㈲", "㊤", "㊦", "㊧", "㊨", "©", "®",
                "™", "℠",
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
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(PanelButtonBackground<Extension>(isPressed: configuration.isPressed))
            .contentShape(Rectangle())
    }
}
