import KeyboardThemes
import SwiftUI

@MainActor
struct SymbolListTab<Extension: ApplicationSpecificKeyboardViewExtension, Category: SymbolPaletteCategory>: View {
    @Environment(VariableStates.self) private var variableStates
    @Environment(Extension.Theme.self) private var theme
    @Environment(\.userActionManager) private var action

    @State private var selectedCategory = Category.initial
    @State private var recentSymbols: [String] = []

    private var metrics: PaletteMetrics {
        .init(variableStates)
    }

    private var scale: CGFloat {
        Design.usesPhoneLayout(context: variableStates.layoutContext) ? 1 : 1.35
    }

    private var sections: [SymbolListSection] {
        selectedCategory == .recent ? Category.recentSections(recentSymbols) : selectedCategory.sections
    }

    var body: some View {
        VStack(spacing: 0) {
            symbolList
                .frame(maxHeight: .infinity)
            categoryBar
                .frame(height: metrics.categoryBarHeight)
        }
        .frame(width: variableStates.interfaceSize.width, height: metrics.keysHeight)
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
                PaletteEmptyHistory<Extension>(message: Category.emptyHistoryMessage)
            }
            LazyVStack(spacing: 0) {
                ForEach(sections) { section in
                    self.sectionView(section)
                }
            }
        }
        .id(selectedCategory)
    }

    @ViewBuilder
    private func sectionView(_ section: SymbolListSection) -> some View {
        let columnCount = section.columnCount(gridWidth: metrics.gridWidth / scale)
        let cellSize = CGSize(width: metrics.gridWidth / CGFloat(columnCount), height: 44 * scale)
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
        .accessibilityValue((selectedCategory as? SymbolListCategory)?.width(of: symbol).map { Text($0.name) } ?? Text(verbatim: ""))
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
            PaletteReturnButton<Extension>()
            HStack(spacing: 0) {
                ForEach(Array(Category.allCases), id: \.self) { category in
                    categoryButton(category)
                }
            }
            .background {
                GlassBarBackground<Extension>()
                    .padding(.vertical, 2)
            }
            PaletteDeleteButton<Extension>()
        }
        .padding(.horizontal, Design.panelHorizontalPadding)
    }

    private func categoryButton(_ category: Category) -> some View {
        let isSelected = category == selectedCategory
        return PaletteCategoryButton<Extension, _>(title: category.title, isSelected: isSelected) {
            self.selectedCategory = category
        } label: {
            Group {
                switch category.label {
                case let .text(sample):
                    Text(verbatim: sample)
                        .minimumScaleFactor(0.4)
                        .padding(.horizontal, 3)
                case let .image(name):
                    Image(systemName: name)
                }
            }
            .font(.system(size: min(17, metrics.gridWidth / CGFloat(Category.allCases.count + 2) * 0.6), weight: isSelected ? .semibold : .regular))
        }
    }

    private func updateRecentSymbols() {
        self.recentSymbols = variableStates.keyboardInternalSettingManager.tabCharacterPreference.getRecentlyUsed(for: .system(.symbol), count: .max)
            .filter(Category.isInHistory)
    }
}

struct SymbolListSection: Identifiable {
    let id: Int
    let symbols: [String]
    let isWide: Bool

    func columnCount(gridWidth: CGFloat) -> Int {
        let count = Int(gridWidth / (isWide ? 110 : 42))
        return isWide ? max(1, count) : max(2, count / 2 * 2)
    }

}

protocol SymbolPaletteCategory: CaseIterable, Hashable {
    static var recent: Self { get }
    static var initial: Self { get }
    static var emptyHistoryMessage: LocalizedStringKey { get }
    static var usesWideButtons: Bool { get }
    static func isInHistory(_ symbol: String) -> Bool

    var title: LocalizedStringKey { get }
    var label: TabBarItemLabel { get }
    var sections: [SymbolListSection] { get }
}

extension SymbolPaletteCategory {
    static func recentSections(_ symbols: [String]) -> [SymbolListSection] {
        symbols.isEmpty ? [] : [SymbolListSection(id: 0, symbols: symbols, isWide: usesWideButtons)]
    }
}

enum SymbolListCategory: SymbolPaletteCategory {
    static var initial: Self { .common }
    static var emptyHistoryMessage: LocalizedStringKey { "使った記号がここに並びます" }
    static var usesWideButtons: Bool { false }

    static func isInHistory(_ symbol: String) -> Bool {
        symbol.count <= 2 && !Kaomoji.contains(symbol)
    }

    case recent
    case common
    case width
    case brackets
    case arrows
    case greek
    case math
    case units

    var title: LocalizedStringKey {
        switch self {
        case .recent: "履歴"
        case .common: "常用"
        case .width: "全角半角"
        case .brackets: "カッコ"
        case .arrows: "矢印"
        case .greek: "ギリシャ文字"
        case .math: "数学"
        case .units: "数字と単位"
        }
    }

    var label: TabBarItemLabel {
        switch self {
        case .recent: .image("clock")
        case .common: .text("♪☆")
        case .width: .text("Ａa")
        case .brackets: .text("「」")
        case .arrows: .text("→")
        case .greek: .text("αβ")
        case .math: .text("√∑")
        case .units: .text("①")
        }
    }

    var sections: [SymbolListSection] {
        self == .recent ? [] : [SymbolListSection(id: 0, symbols: symbols, isWide: false)]
    }

    var symbols: [String] {
        switch self {
        case .recent:
            []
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
        }
    }

    func width(of symbol: String) -> CandidateCharacterWidth? {
        if Self.showsHalfwidthMark(for: symbol) {
            return .half
        }
        return self == .width ? .full : CandidateCharacterWidth(symbol).flatMap { $0 == .full ? .full : nil }
    }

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
