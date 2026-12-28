@testable import CustardKit
import Testing

struct CustardVariationKeyDesignTest {
    @Test func decode() {
        do {
            let target = """
            {"label":{"text": "七月十九日は永遠に"}}
            """
            #expect(CustardVariationKeyDesign.quickDecode(target: target) == .init(label: .text("七月十九日は永遠に")))
        }
        do {
            let target = """
            {"label":{"system_image": "piko_taro"}}
            """
            #expect(CustardVariationKeyDesign.quickDecode(target: target) == .init(label: .systemImage("piko_taro")))
        }
    }

    @Test func encode() {
        do {
            let target = CustardVariationKeyDesign(label: .systemImage("hichhich"))
            #expect(target.quickEncodeDecode() == target)
        }
        do {
            let target = CustardVariationKeyDesign(label: .text("椎乃味醂"))
            #expect(target.quickEncodeDecode() == target)
        }
    }
}
