@testable import CustardKit
import Testing

struct ConstantsTest {
    @Test func custardVersion() {
        #expect(CustardVersion.v1_0.rawValue == "1.0")
    }

    @Test func flickDirection() {
        #expect(FlickDirection.left.rawValue == "left")
        #expect(FlickDirection.top.rawValue == "top")
        #expect(FlickDirection.right.rawValue == "right")
        #expect(FlickDirection.bottom.rawValue == "bottom")
    }

    @Test func custardLanguage() {
        #expect(CustardLanguage.el_GR.rawValue == "el_GR")
        #expect(CustardLanguage.ja_JP.rawValue == "ja_JP")
        #expect(CustardLanguage.en_US.rawValue == "en_US")
        #expect(CustardLanguage.none.rawValue == "none")
        #expect(CustardLanguage.undefined.rawValue == "undefined")
    }

    @Test func custardInputStyle() {
        #expect(CustardInputStyle.direct.rawValue == "direct")
        #expect(CustardInputStyle.roman2kana.rawValue == "roman2kana")
    }

    @Test func custardInterfaceStyle() {
        #expect(CustardInterfaceStyle.pcStyle.rawValue == "pc_style")
        #expect(CustardInterfaceStyle.tenkeyStyle.rawValue == "tenkey_style")
    }

}
