import CustardKit
import Foundation
import KanaKanjiConverterModule
import KeyboardThemes
import SwiftUI

// Tab switch key for flick layout with selected-tab highlight when its target matches current tab.
struct FlickTabKeyModel<Extension: ApplicationSpecificKeyboardViewExtension>: UnifiedKeyModelProtocol {
    enum ColorRole {
        case normal
        case special
        case selected
        case unimportant
    }

    private let labelType: KeyLabelType
    private let centerPress: [ActionType]
    private let centerLongpress: LongpressActionType
    private let flickMap: [FlickDirection: UnifiedVariation]
    private let showsBubbleFlag: Bool
    private let colorRole: ColorRole
    private let textSize: Design.Fonts.LabelFontSizeStrategy
    /// 数字や記号のタブでは、直前の言語の文字のキーへ戻るキーにする。
    private let returnsToLetters: Bool

    init(labelType: KeyLabelType,
         pressActions: [ActionType],
         longPressActions: LongpressActionType,
         flick: [FlickDirection: UnifiedVariation],
         showsTapBubble: Bool,
         colorRole: ColorRole = .special,
         textSize: Design.Fonts.LabelFontSizeStrategy = .large,
         returnsToLetters: Bool = false) {
        self.returnsToLetters = returnsToLetters
        self.textSize = textSize
        self.labelType = labelType
        self.centerPress = pressActions
        self.centerLongpress = longPressActions
        self.flickMap = flick
        self.showsBubbleFlag = showsTapBubble
        self.colorRole = colorRole
    }

    /// 今のタブで、このキーから戻る先の言語。戻るキーでないときは`nil`。
    @MainActor private func returnLanguage(states: VariableStates) -> KeyboardLanguage? {
        returnsToLetters && states.tabManager.existentialTab().isNumberOrSymbol ? states.keyboardLanguage : nil
    }

    func pressActions(variableStates: VariableStates) -> [ActionType] {
        returnLanguage(states: variableStates).map { [$0.letterTabAction] } ?? centerPress
    }
    func longPressActions(variableStates _: VariableStates) -> LongpressActionType { centerLongpress }
    func variationSpace(variableStates _: VariableStates) -> UnifiedVariationSpace { .fourWay(flickMap) }
    @MainActor func showsTapBubble(variableStates _: VariableStates) -> Bool { showsBubbleFlag }

    func isFlickAble(to direction: FlickDirection, variableStates _: VariableStates) -> Bool { flickMap.keys.contains(direction) }
    func flickSensitivity(to direction: FlickDirection) -> CGFloat { 25 / Extension.SettingProvider.flickSensitivity }

    func label<ThemeExtension>(width: CGFloat, theme: ThemeData<ThemeExtension>, states: VariableStates, color: Color?) -> KeyLabel<Extension> where ThemeExtension: ApplicationSpecificKeyboardViewExtensionLayoutDependentDefaultThemeProvidable {
        KeyLabel(returnLanguage(states: states).map { .text($0.symbol) } ?? labelType, width: width, textSize: textSize, textColor: isMoveTabTargetSelected(states: states) == true ? theme.keyAccentLabelColor ?? color : color)
    }

    @MainActor
    func backgroundStyleWhenUnpressed<ThemeExtension>(states: VariableStates, theme: ThemeData<ThemeExtension>) -> UnifiedKeyBackgroundStyleValue where ThemeExtension: ApplicationSpecificKeyboardViewExtensionLayoutDependentDefaultThemeProvidable {
        // 文字色で示せないテーマでは、選択中であることを背景で示す
        if theme.keyAccentColor == nil, isMoveTabTargetSelected(states: states) == true {
            return (theme.pushedKeyFillColor.color, theme.pushedKeyFillColor.blendMode)
        }
        return switch colorRole {
        case .normal: (theme.normalKeyFillColor.color, theme.normalKeyFillColor.blendMode)
        case .special: (theme.specialKeyFillColor.color, theme.specialKeyFillColor.blendMode)
        case .selected: (theme.pushedKeyFillColor.color, theme.pushedKeyFillColor.blendMode)
        case .unimportant: (Color(white: 0, opacity: 0.001), .normal)
        }
    }

    @MainActor
    private func isMoveTabTargetSelected(states: VariableStates) -> Bool? {
        guard let action = centerPress.first else { return nil }
        switch action {
        case let .moveTab(tabData):
            guard returnLanguage(states: states) == nil else { return false }
            return states.tabManager.isCurrentTab(tab: tabData.tab(config: states.tabManager.config))
        default:
            return nil
        }
    }

    func feedback(variableStates: VariableStates) {
        centerPress.first?.feedback(variableStates: variableStates, extension: Extension.self)
    }
}
