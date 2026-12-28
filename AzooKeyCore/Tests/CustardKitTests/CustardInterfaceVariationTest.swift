@testable import CustardKit
import Testing

struct CustardInterfaceVariationTest {
    @Test func decode() {
        do {
            let target = """
            {
                "type": "flick_variation",
                "direction": "left",
                "key": {
                    "design": {"label":{"system_image": "instagram"}},
                    "press_actions": [],
                    "longpress_actions": {
                        "start": [],
                        "repeat": []
                    }
                }
            }
            """
            #expect(CustardInterfaceVariation.quickDecode(target: target) == .init(type: .flickVariation(.left), key: .init(design: .init(label: .systemImage("instagram")), press_actions: [], longpress_actions: .none)))
        }
        do {
            let target = """
            {
                "type": "longpress_variation",
                "key": {
                    "design": {"label":{"system_image": "qiita"}},
                    "press_actions": [],
                    "longpress_actions": {
                        "start": [],
                        "repeat": []
                    }
                }
            }
            """
            #expect(CustardInterfaceVariation.quickDecode(target: target) == .init(type: .longpressVariation, key: .init(design: .init(label: .systemImage("qiita")), press_actions: [], longpress_actions: .none)))
        }
    }

    @Test func encode() {
        do {
            let target = CustardInterfaceVariation(type: .flickVariation(.bottom), key: .init(design: .init(label: .text("facebook")), press_actions: [], longpress_actions: .none))
            #expect(target.quickEncodeDecode() == target)
        }
        do {
            let target = CustardInterfaceVariation(type: .longpressVariation, key: .init(design: .init(label: .systemImage("twitter")), press_actions: [], longpress_actions: .none))
            #expect(target.quickEncodeDecode() == target)
        }
    }

}
