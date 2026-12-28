@testable import CustardKit
import Testing

struct TabDataTest {
    @Test func systemTab() {
        #expect(TabData.SystemTab.flick_english.rawValue == "flick_english")
        #expect(TabData.SystemTab.qwerty_japanese.rawValue == "qwerty_japanese")
        #expect(TabData.SystemTab.last_tab.rawValue == "last_tab")
    }

}
