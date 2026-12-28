@testable import CustardKit
import Foundation
import Testing

struct CustardInterfaceCustomKeyTest {
    @Test func testDecode() {
        do {
            let target = """
            {
                "design": {"label":{"text": "潔白"}, "color": "special"},
                "press_actions": [{
                    "type": "input",
                    "text": "面白",
                }],
                "longpress_actions": {
                    "start": [{
                        "type": "input",
                        "text": "蛋白",
                    }],
                    "repeat": [{
                        "type": "input",
                        "text": "腕白",
                    }]
                },
                "variations": []
            }
            """
            #expect(
                CustardInterfaceCustomKey.quickDecode(target: target) == .init(
                    design: .init(label: .text("潔白"), color: .special),
                    press_actions: [.input("面白")],
                    longpress_actions: .init(start: [.input("蛋白")], repeat: [.input("腕白")]),
                    variations: []
                )
            )
        }
    }

    @Test func decodeIgnoresLegacyLongpressVariationDirection() throws {
        let data = Data(
            """
            {
                "design": {"label":{"text": "A"}, "color": "normal"},
                "press_actions": [{
                    "type": "input",
                    "text": "a"
                }],
                "longpress_actions": {
                    "start": [],
                    "repeat": []
                },
                "variations": [],
                "longpress_variation_direction": "right",
                "shows_tap_bubble": true
            }
            """.utf8
        )
        let decoded = try JSONDecoder().decode(
            CustardInterfaceCustomKey.self,
            from: data
        )

        #expect(
            decoded == .init(
                design: .init(label: .text("A"), color: .normal),
                press_actions: [.input("a")],
                longpress_actions: .none,
                variations: [],
                shows_tap_bubble: true
            )
        )

        let encoded = try JSONEncoder().encode(decoded)
        let object = try #require(
            JSONSerialization.jsonObject(with: encoded) as? [String: Any]
        )
        #expect(object["longpress_variation_direction"] == nil)
    }

    @Test func testEncode() {
        do {
            let target = CustardInterfaceCustomKey.flickSpace()
            #expect(target.quickEncodeDecode() == target)
        }
        do {
            let target = CustardInterfaceCustomKey.flickDelete()
            #expect(target.quickEncodeDecode() == target)
        }
        do {
            let target = CustardInterfaceCustomKey(
                design: .init(label: .text("="), color: .normal),
                press_actions: [.input("=")],
                longpress_actions: .none,
                variations: [],
                shows_tap_bubble: false
            )
            #expect(target.quickEncodeDecode() == target)
        }
    }

    @Test func staticKeys() {
        do {
            let target = CustardInterfaceCustomKey.flickSpace()
            #expect(target.design == .init(label: .text("空白"), color: .special))
            #expect(target.press_actions == [.input(" ")])
            #expect(target.longpress_actions == .init(start: [.toggleCursorBar]))
            #expect(target.variations.count == 3)
        }
        do {
            let target = CustardInterfaceCustomKey.flickDelete()
            #expect(target.design == .init(label: .systemImage("delete.left"), color: .special))
            #expect(target.press_actions == [.delete(1)])
            #expect(target.longpress_actions == .init(repeat: [.delete(1)]))
            #expect(target.variations.count == 1)
        }
    }

    @Test func simpleInputArgument() {
        let target1: CustardInterfaceCustomKey.SimpleInputArgument = "input"
        #expect(target1 == .init(label: "input", input: "input"))

        let target2: CustardInterfaceCustomKey.SimpleInputArgument = .init("inout")
        #expect(target2 == .init(label: "inout", input: "inout"))

        let target3: CustardInterfaceCustomKey.SimpleInputArgument = .init(label: "lion", input: "tiger")
        #expect(target3 == .init(label: "lion", input: "tiger"))

    }

    @Test func testFlickSimpleInputs() {
        do {
            let target = CustardInterfaceCustomKey.flickSimpleInputs(center: "💛", subs: ["💙", "🖤", "🧡"])
            #expect(target.design == .init(label: .text("💛"), color: .normal))
            #expect(target.press_actions == [.input("💛")])
            #expect(target.longpress_actions == .none)
            #expect(target.variations.count == 3)

            #expect(target.variations[0].type == .flickVariation(.left))
            #expect(target.variations[0].key.design == .init(label: .text("💙")))
            #expect(target.variations[0].key.press_actions == [.input("💙")])
            #expect(target.variations[0].key.longpress_actions == .none)

            #expect(target.variations[1].type == .flickVariation(.top))
            #expect(target.variations[1].key.design == .init(label: .text("🖤")))
            #expect(target.variations[1].key.press_actions == [.input("🖤")])
            #expect(target.variations[1].key.longpress_actions == .none)

            #expect(target.variations[2].type == .flickVariation(.right))
            #expect(target.variations[2].key.design == .init(label: .text("🧡")))
            #expect(target.variations[2].key.press_actions == [.input("🧡")])
            #expect(target.variations[2].key.longpress_actions == .none)
        }
        do {
            let target = CustardInterfaceCustomKey.flickSimpleInputs(center: "💛", subs: ["💙", "🖤", "🧡"], centerLabel: "ハート")
            #expect(target.design == .init(label: .text("ハート"), color: .normal))
            #expect(target.press_actions == [.input("💛")])
        }
        do {
            let target = CustardInterfaceCustomKey.flickSimpleInputs(center: .init(label: "やゆよ", input: "や"), top: "ゆ", right: .init(label: "え", input: "𛀁"), bottom: "よ")
            #expect(target.design == .init(label: .text("やゆよ"), color: .normal))
            #expect(target.press_actions == [.input("や")])
            #expect(target.longpress_actions == .none)
            #expect(target.variations.count == 3)

            #expect(target.variations[0].type == .flickVariation(.top))
            #expect(target.variations[0].key.design == .init(label: .text("ゆ")))
            #expect(target.variations[0].key.press_actions == [.input("ゆ")])
            #expect(target.variations[0].key.longpress_actions == .none)

            #expect(target.variations[1].type == .flickVariation(.right))
            #expect(target.variations[1].key.design == .init(label: .text("え")))
            #expect(target.variations[1].key.press_actions == [.input("𛀁")])
            #expect(target.variations[1].key.longpress_actions == .none)

            #expect(target.variations[2].type == .flickVariation(.bottom))
            #expect(target.variations[2].key.design == .init(label: .text("よ")))
            #expect(target.variations[2].key.press_actions == [.input("よ")])
            #expect(target.variations[2].key.longpress_actions == .none)
        }
    }
}
