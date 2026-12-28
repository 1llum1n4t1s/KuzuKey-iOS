@testable import CustardKit
import Testing

struct CustardKeyLabelStyleTest {
    @Test func decode() {
        do {
            let target = """
            {"text": "HaTa"}
            """
            #expect(CustardKeyLabelStyle.quickDecode(target: target) == .text("HaTa"))
        }
        do {
            let target = """
            {"system_image": "aris_to_teles"}
            """
            #expect(CustardKeyLabelStyle.quickDecode(target: target) == .systemImage("aris_to_teles"))
        }
        do {
            let target = """
            {"systemimage": "aris_to_teles"}
            """
            #expect(CustardKeyLabelStyle.quickDecode(target: target) == nil)
        }
        do {
            let target = """
            {"main_and_sub": "1"}
            """
            #expect(CustardKeyLabelStyle.quickDecode(target: target) == nil)
        }
        do {
            let target = """
            {"type": "text", "text": "turing"}
            """
            #expect(CustardKeyLabelStyle.quickDecode(target: target) == .text("turing"))
        }
        do {
            let target = """
            {"type": "system_image", "system_image": "que"}
            """
            #expect(CustardKeyLabelStyle.quickDecode(target: target) == .systemImage("que"))
        }
        do {
            let target = """
            {"type": "main_and_sub", "main": "1", "sub": "☆♡◇"}
            """
            #expect(CustardKeyLabelStyle.quickDecode(target: target) == .mainAndSub("1", "☆♡◇"))
        }
        do {
            let target = """
            {"type": "main_and_directions", "main": "1", "directions": {"left": "2", "top": "3"}}
            """
            #expect(CustardKeyLabelStyle.quickDecode(target: target) == .mainAndDirections("1", .init(left: "2", top: "3")))
        }
    }

    @Test func encode() {
        do {
            let target = CustardKeyLabelStyle.text("omiya")
            #expect(target.quickEncodeDecode() == target)
        }
        do {
            let target = CustardKeyLabelStyle.systemImage("kitanitatuya")
            #expect(target.quickEncodeDecode() == target)
        }
        do {
            let target = CustardKeyLabelStyle.mainAndSub("金", "money")
            #expect(target.quickEncodeDecode() == target)
        }
    }
}
