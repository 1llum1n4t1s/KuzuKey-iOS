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
