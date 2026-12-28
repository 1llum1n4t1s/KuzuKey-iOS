@testable import CustardKit
import Testing

struct CodableLongpressActionTest {
    @Test func decodeLongpressAction() {
        let target = """
            {
                "start": [{
                    "type": "input",
                    "text": "ブルーホール"
                }],
                "repeat": [{
                    "type": "input",
                    "text": "青"
                }]
            }
            """
        let decoded = CodableLongpressActionData.quickDecode(target: target)
        // `duration: .normal`は省略可能
        #expect(decoded == .init(duration: .normal, start: [.input("ブルーホール")], repeat: [.input("青")]))
    }

    @Test func decodeLongpressActionWithDurationSpec() {
        let target = """
            {
                "duration": "light",
                "start": [{
                    "type": "input",
                    "text": "藍色空間"
                }],
                "repeat": [{
                    "type": "input",
                    "text": "自然選択"
                }]
            }
            """
        let decoded = CodableLongpressActionData.quickDecode(target: target)
        // `duration: .normal`は省略可能
        #expect(decoded == .init(duration: .light, start: [.input("藍色空間")], repeat: [.input("自然選択")]))
    }

    @Test func encodeLongpressAction() {
        let target = CodableLongpressActionData(start: [.complete, .dismissKeyboard, .moveCursor(-1)], repeat: [.moveCursor(-1)])
        #expect(target.quickEncodeDecode() == target)
    }

    @Test func staticValue() {
        let target = CodableLongpressActionData.none
        #expect(target == CodableLongpressActionData(start: [], repeat: []))
    }

}
