import KanaKanjiConverterModule
@testable import KeyboardExtensionUtils
import Testing

@MainActor
struct TypoCorrectorTests {
    private func elements(_ text: String, style: InputStyle) -> [ComposingText.InputElement] {
        var composingText = ComposingText()
        composingText.insertAtCursorPosition(text, inputStyle: style)
        return composingText.input
    }

    private func substitutes(_ text: String, style: InputStyle) throws -> Set<Character> {
        let element = try #require(elements(text, style: style).first)
        return Set(TypoVariants.substitutes(for: element).compactMap {
            if case let .character(character) = $0.piece { character } else { nil }
        })
    }

    private func candidate(_ text: String, ruby: String, value: PValue, metadata: DicdataElementMetadata = []) -> Candidate {
        var element = DicdataElement(word: text, ruby: ruby, cid: CIDData.一般名詞.cid, mid: MIDData.一般.mid, value: value)
        element.metadata = metadata
        return Candidate(text: text, value: value, composingCount: .inputCount(ruby.count), lastMid: MIDData.一般.mid, data: [element])
    }

    private func convert(_ reading: String) -> Candidate? {
        reading == "にゅうりょく"
            ? candidate("入力", ruby: "ニュウリョク", value: -10)
            : candidate("不明", ruby: reading.toKatakana(), value: -40)
    }

    @Test func substitutesAreNeighboringKeysAndOtherDirections() throws {
        let hi = try substitutes("ひ", style: .direct)
        #expect(hi.isSuperset(of: ["り", "に", "し", "は", "ふ"]))
        #expect(hi.isDisjoint(with: ["ひ", "き", "い"]))
        try #expect(substitutes("o", style: .roman2kana).isSuperset(of: ["i", "p"]))
        try #expect(substitutes("。", style: .direct).isEmpty)
    }

    @Test func neighboringFlickIsCorrected() async {
        let input = elements("にゅうひょく", style: .direct)
        let correction = await TypoCorrector(convert: convert).correction(of: input, shown: convert("にゅうひょく"))
        #expect(correction?.reading == "にゅうりょく")
        #expect(correction?.candidate.text == "入力")
    }

    @Test func naturalAndLearnedWordsAreLeftAlone() async {
        let corrector = TypoCorrector(convert: convert)
        #expect(await corrector.correction(of: elements("にゅうりょく", style: .direct), shown: nil) == nil)
        for metadata in [DicdataElementMetadata.isLearned, .isFromUserDictionary] {
            let shown = candidate("乳ひょく", ruby: "ニュウヒョク", value: -40, metadata: metadata)
            #expect(await corrector.correction(of: elements("にゅうひょく", style: .direct), shown: shown) == nil)
        }
    }
}
