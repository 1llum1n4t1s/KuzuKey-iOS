@testable import KeyboardViews
import XCTest

final class CandidateCharacterWidthTests: XCTestCase {
    private struct Candidate: ResultViewItemData {
        let inputable = true
        let text: String
        var label: ResultViewItemLabelStyle { .text(text) }
        #if DEBUG
        func getDebugInformation() -> String { text }
        #endif
    }

    func test_widthOfCandidates() {
        for text in ["w", "we are", "5時", "ｱｲｳ", "¥"] {
            XCTAssertEqual(CandidateCharacterWidth(text), .half, text)
        }
        for text in ["ｗ", "５時", "！", "　"] {
            XCTAssertEqual(CandidateCharacterWidth(text), .full, text)
        }
        // 飾り文字と、両方が混ざった候補には印を付けない
        for text in ["𝐰", "今日", "カナ", "ｗw", ""] {
            XCTAssertNil(CandidateCharacterWidth(text), text)
        }
    }

    @MainActor func test_marksAppearOnlyWhenBothWidthsAreListed() {
        func needsMarks(_ texts: [String]) -> Bool {
            CandidateCharacterWidth.needsMarks(in: texts.enumerated().map { ResultData(id: $0.offset, candidate: Candidate(text: $0.element)) })
        }
        XCTAssertTrue(needsMarks(["w", "www", "ｗ"]))
        XCTAssertFalse(needsMarks(["hello", "help", "𝐰"]))
        XCTAssertFalse(needsMarks(["すごい！", "凄い"]))
        XCTAssertTrue(needsMarks(["ア", "ｱ"]))
        XCTAssertFalse(needsMarks(["ｱ", "あ"]))
        XCTAssertFalse(needsMarks(["ア", "カナ"]))
    }

    /// 全角と半角の両方がある記号が、同じ段で隣り合うこと
    func test_bothWidthsOfASymbolAreAdjacent() {
        for category in [SymbolListCategory.common, .width, .brackets] {
            let symbols = category.symbols
            XCTAssertEqual(Set(symbols).count, symbols.count)
            for (index, symbol) in symbols.enumerated() {
                guard let half = symbol.applyingTransform(.fullwidthToHalfwidth, reverse: false), half != symbol,
                      SymbolListCategory.showsHalfwidthMark(for: half) else { continue }
                XCTAssertTrue(index.isMultiple(of: 2), symbol)
                XCTAssertEqual(symbols[min(index + 1, symbols.count - 1)], half, symbol)
            }
        }
    }

    /// 印が見えなくても、記号の幅を読み上げで区別できること
    @MainActor func test_symbolsTellTheirWidth() {
        XCTAssertEqual(CandidateCharacterWidth.half.mark, "半")
        XCTAssertEqual(CandidateCharacterWidth.full.mark, "全")
        for symbol in SymbolListCategory.width.symbols {
            let isHalf = SymbolListCategory.showsHalfwidthMark(for: symbol)
            XCTAssertEqual(SymbolListCategory.width.width(of: symbol), isHalf ? .half : .full, symbol)
        }
    }
}
