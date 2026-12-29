@testable import KeyboardViews
import Testing

struct CandidateCharacterWidthTests {
    private struct Candidate: ResultViewItemData {
        let inputable = true
        let text: String
        var label: ResultViewItemLabelStyle { .text(text) }
        #if DEBUG
        func getDebugInformation() -> String { text }
        #endif
    }

    @Test func widthOfCandidates() {
        for text in ["w", "we are", "5時", "ｱｲｳ", "¥"] {
            #expect(CandidateCharacterWidth(text) == .half, Comment(rawValue: text))
        }
        for text in ["ｗ", "５時", "！", "　"] {
            #expect(CandidateCharacterWidth(text) == .full, Comment(rawValue: text))
        }
        for text in ["𝐰", "今日", "カナ", "ｗw", ""] {
            #expect(CandidateCharacterWidth(text) == nil, Comment(rawValue: text))
        }
    }

    @MainActor @Test func marksAppearOnlyWhenBothWidthsAreListed() {
        func needsMarks(_ texts: [String]) -> Bool {
            CandidateCharacterWidth.needsMarks(in: texts.enumerated().map { ResultData(id: $0.offset, candidate: Candidate(text: $0.element)) })
        }
        #expect(needsMarks(["w", "www", "ｗ"]))
        #expect(!needsMarks(["hello", "help", "𝐰"]))
        #expect(!needsMarks(["すごい！", "凄い"]))
        #expect(needsMarks(["ア", "ｱ"]))
        #expect(!needsMarks(["ｱ", "あ"]))
        #expect(!needsMarks(["ア", "カナ"]))
    }

    /// 全角と半角の両方がある記号が、同じ段で隣り合うこと
    @Test func bothWidthsOfASymbolAreAdjacent() {
        for category in [SymbolListCategory.common, .width, .brackets] {
            let symbols = category.symbols
            #expect(Set(symbols).count == symbols.count)
            for (index, symbol) in symbols.enumerated() {
                guard let half = symbol.applyingTransform(.fullwidthToHalfwidth, reverse: false), half != symbol,
                      SymbolListCategory.showsHalfwidthMark(for: half) else { continue }
                #expect(index.isMultiple(of: 2), Comment(rawValue: symbol))
                #expect(symbols[min(index + 1, symbols.count - 1)] == half, Comment(rawValue: symbol))
            }
        }
    }

    /// カッコの組を選ぶと、カーソルが間に入ること
    @Test func bracketPairsMoveTheCursorInside() {
        // 顔文字の入れ方は、TabManagerTests で確かめる
        for symbol in Set(SymbolListCategory.allCases.filter { $0 != .kaomoji }.flatMap(\.symbols)) {
            let isPair = symbol.count == 2 && SymbolListCategory.brackets.symbols.contains(symbol)
            let expected: [ActionType] = isPair ? [.input(symbol, simplyInsert: true), .moveCursor(-1)] : [.input(symbol)]
            #expect(ActionType.inputSymbol(symbol) == expected, Comment(rawValue: symbol))
        }
    }

    /// 印が見えなくても、記号の幅を読み上げで区別できること
    @MainActor @Test func symbolsTellTheirWidth() {
        #expect(CandidateCharacterWidth.half.mark == "半")
        #expect(CandidateCharacterWidth.full.mark == "全")
        for symbol in SymbolListCategory.width.symbols {
            let isHalf = SymbolListCategory.showsHalfwidthMark(for: symbol)
            #expect(SymbolListCategory.width.width(of: symbol) == (isHalf ? .half : .full), Comment(rawValue: symbol))
        }
    }
}
