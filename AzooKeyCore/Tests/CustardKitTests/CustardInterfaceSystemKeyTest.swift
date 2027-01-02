@testable import CustardKit
import Testing

struct CustardInterfaceSystemKeyTest {
    @Test func decode() {
        #expect(CustardInterfaceSystemKey.quickDecode(target: #"{"type": "change_keyboard"}"#) == .changeKeyboard)
        #expect(CustardInterfaceSystemKey.quickDecode(target: #"{"type": "qwerty_language_switch"}"#) == .qwertyLanguageSwitch)
        #expect(CustardInterfaceSystemKey.quickDecode(target: #"{"type": "qwerty_shift"}"#) == .qwertyShift)
        #expect(CustardInterfaceSystemKey.quickDecode(target: #"{"type": "qwerty_dynamic_change"}"#) == .qwertyDynamicChange)
        #expect(CustardInterfaceSystemKey.quickDecode(target: #"{"type": "qwerty_space"}"#) == .qwertySpace)
        #expect(CustardInterfaceSystemKey.quickDecode(target: #"{"type": "flick_kogaki"}"#) == .flickKogaki)
        #expect(CustardInterfaceSystemKey.quickDecode(target: #"{"type": "flick_kutoten"}"#) == .flickKutoten)
        #expect(CustardInterfaceSystemKey.quickDecode(target: #"{"type": "flick_hira_tab"}"#) == .flickHiraTab)
        #expect(CustardInterfaceSystemKey.quickDecode(target: #"{"type": "flick_abc_tab"}"# ) == .flickAbcTab)
        #expect(CustardInterfaceSystemKey.quickDecode(target: #"{"type": "flick_star123_tab"}"#) == .flickStar123Tab)
        #expect(CustardInterfaceSystemKey.quickDecode(target: #"{"type": "language_switch"}"#) == .languageSwitch)
        #expect(CustardInterfaceSystemKey.quickDecode(target: #"{"type": "input_mode_switch"}"#) == .inputModeSwitch)
        #expect(CustardInterfaceSystemKey.quickDecode(target: #"{"type": "enter"}"#) == .enter)
        #expect(CustardInterfaceSystemKey.quickDecode(target: #"{"type": "upper_lower"}"#) == .upperLower)
        #expect(CustardInterfaceSystemKey.quickDecode(target: #"{"type": "next_candidate"}"#) == .nextCandidate)
    }

    @Test func encode() {
        #expect(CustardInterfaceSystemKey.changeKeyboard.quickEncodeDecode() == .changeKeyboard)
        #expect(CustardInterfaceSystemKey.qwertyLanguageSwitch.quickEncodeDecode() == .qwertyLanguageSwitch)
        #expect(CustardInterfaceSystemKey.qwertyShift.quickEncodeDecode() == .qwertyShift)
        #expect(CustardInterfaceSystemKey.qwertyDynamicChange.quickEncodeDecode() == .qwertyDynamicChange)
        #expect(CustardInterfaceSystemKey.qwertySpace.quickEncodeDecode() == .qwertySpace)
        #expect(CustardInterfaceSystemKey.flickKogaki.quickEncodeDecode() == .flickKogaki)
        #expect(CustardInterfaceSystemKey.flickKutoten.quickEncodeDecode() == .flickKutoten)
        #expect(CustardInterfaceSystemKey.flickHiraTab.quickEncodeDecode() == .flickHiraTab)
        #expect(CustardInterfaceSystemKey.flickAbcTab.quickEncodeDecode() == .flickAbcTab)
        #expect(CustardInterfaceSystemKey.flickStar123Tab.quickEncodeDecode() == .flickStar123Tab)
        #expect(CustardInterfaceSystemKey.flickCursorMode.quickEncodeDecode() == .flickCursorMode)
        #expect(CustardInterfaceSystemKey.flickPanelSwitch.quickEncodeDecode() == .flickPanelSwitch)
        #expect(CustardInterfaceSystemKey.layoutSwitch.quickEncodeDecode() == .layoutSwitch)
        #expect(CustardInterfaceSystemKey.languageSwitch.quickEncodeDecode() == .languageSwitch)
        #expect(CustardInterfaceSystemKey.inputModeSwitch.quickEncodeDecode() == .inputModeSwitch)
        #expect(CustardInterfaceSystemKey.enter.quickEncodeDecode() == .enter)
        #expect(CustardInterfaceSystemKey.upperLower.quickEncodeDecode() == .upperLower)
        #expect(CustardInterfaceSystemKey.nextCandidate.quickEncodeDecode() == .nextCandidate)
    }
}
