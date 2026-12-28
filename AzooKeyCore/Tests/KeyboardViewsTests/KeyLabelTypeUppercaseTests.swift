import CustardKit
@testable import KeyboardViews
import Testing

struct KeyLabelTypeUppercaseTests {
    @Test func textUppercasesOnlyWhenSingleInputMatches() {
        #expect(
            KeyLabelType.text("a").uppercasedForEnglishIfInputMatches(pressActions: [.input("a")]) == .text("A")
        )
        #expect(
            KeyLabelType.text("a").uppercasedForEnglishIfInputMatches(pressActions: [.input("b")]) == .text("a")
        )
        #expect(
            KeyLabelType.text("a").uppercasedForEnglishIfInputMatches(
                pressActions: [.input("a"), .moveCursor(1)]
            ) == .text("a")
        )
    }

    @Test func mainAndSubUppercasesOnlyMainLabel() {
        #expect(
            KeyLabelType.symbols(["a", "abc"])
                .uppercasedForEnglishIfInputMatches(pressActions: [.input("a")]) == .symbols(["A", "abc"])
        )
    }

    @Test func mainAndDirectionsUppercasesOnlyLabelsMatchingTheirActions() {
        let label = KeyLabelType.mainAndDirections(
            "a",
            CustardKeyDirectionalLabel(left: "b", top: "↑", right: "c", bottom: "D")
        )
        let flickMap: [FlickDirection: UnifiedVariation] = [
            .left: UnifiedVariation(label: .text("b"), pressActions: [.input("b")]),
            .top: UnifiedVariation(label: .text("↑"), pressActions: [.moveCursor(1)]),
            .right: UnifiedVariation(label: .text("x"), pressActions: [.input("x")]),
            .bottom: UnifiedVariation(label: .text("D"), pressActions: [.input("D")]),
        ]

        #expect(
            label.uppercasedForEnglishIfInputMatches(
                pressActions: [.input("a")],
                flickMap: flickMap
            ) == .mainAndDirections(
                "A",
                CustardKeyDirectionalLabel(left: "B", top: "↑", right: "c", bottom: "D")
            )
        )
    }

    @Test func flickVariationLabelUsesItsOwnInputAction() {
        let variation = UnifiedVariation(label: .text("b"), pressActions: [.input("b")])

        #expect(
            variation.uppercasedForEnglishIfInputMatches().label == .text("B")
        )
    }
}
