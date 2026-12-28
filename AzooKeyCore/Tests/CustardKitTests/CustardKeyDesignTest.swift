@testable import CustardKit
import Testing

struct CustardKeyDesignTest {
    @Test func decode() {
        do {
            let target = """
            {"label":{"text": "虚無"},"color": "special"}
            """
            #expect(CustardKeyDesign.quickDecode(target: target) == .init(label: .text("虚無"), color: .special))
        }
        do {
            let target = """
            {"label":{"text": "義務"},"color": "unimportant"}
            """
            #expect(CustardKeyDesign.quickDecode(target: target) == .init(label: .text("義務"), color: .unimportant))
        }
        do {
            let target = """
            {"label":{"system_image": "kyomukyomupurin"},"color": "selected"}
            """
            #expect(CustardKeyDesign.quickDecode(target: target) == .init(label: .systemImage("kyomukyomupurin"), color: .selected))
        }
    }

    @Test func encode() {
        do {
            let target = CustardKeyDesign(label: .systemImage("uchuhi"), color: .normal)
            #expect(target.quickEncodeDecode() == target)
        }
        do {
            let target = CustardKeyDesign(label: .text("緑和"), color: .special)
            #expect(target.quickEncodeDecode() == target)
        }
    }
}
