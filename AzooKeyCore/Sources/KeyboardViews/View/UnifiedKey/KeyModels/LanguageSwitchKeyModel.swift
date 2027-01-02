import CustardKit
import Foundation
import KanaKanjiConverterModule
import KeyboardThemes
import SwiftUI

struct LanguageSwitchKeyModel<Extension: ApplicationSpecificKeyboardViewExtension>: UnifiedKeyModelProtocol {
    var textSize: Design.Fonts.LabelFontSizeStrategy = .large

    @MainActor private func target(variableStates: VariableStates) -> KeyboardLanguage {
        let tab = variableStates.tabManager.existentialTab()
        if tab.isNumberOrSymbol {
            return variableStates.keyboardLanguage
        }
        let current = tab.language ?? variableStates.keyboardLanguage
        return current == .en_US ? .ja_JP : .en_US
    }

    func pressActions(variableStates: VariableStates) -> [ActionType] {
        [target(variableStates: variableStates).letterTabAction]
    }

    func longPressActions(variableStates _: VariableStates) -> LongpressActionType {
        .none
    }
    func variationSpace(variableStates _: VariableStates) -> UnifiedVariationSpace {
        .none
    }
    func isFlickAble(to _: FlickDirection, variableStates _: VariableStates) -> Bool {
        false
    }

    func label<ThemeExtension>(width: CGFloat, theme _: ThemeData<ThemeExtension>, states: VariableStates, color: Color?) -> KeyLabel<Extension> where ThemeExtension: ApplicationSpecificKeyboardViewExtensionLayoutDependentDefaultThemeProvidable {
        KeyLabel(.text(target(variableStates: states).symbol), width: width, textSize: textSize, textColor: color)
    }

    func backgroundStyleWhenUnpressed<ThemeExtension>(states _: VariableStates, theme: ThemeData<ThemeExtension>) -> UnifiedKeyBackgroundStyleValue where ThemeExtension: ApplicationSpecificKeyboardViewExtensionLayoutDependentDefaultThemeProvidable {
        (theme.specialKeyFillColor.color, theme.specialKeyFillColor.blendMode)
    }
    func feedback(variableStates _: VariableStates) {
        KeyboardFeedback<Extension>.tabOrOtherKey()
    }
}
