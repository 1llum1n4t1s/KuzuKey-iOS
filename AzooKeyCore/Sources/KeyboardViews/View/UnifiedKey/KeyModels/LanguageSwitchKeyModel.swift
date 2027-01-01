import CustardKit
import Foundation
import KanaKanjiConverterModule
import KeyboardThemes
import SwiftUI

struct LanguageSwitchKeyModel<Extension: ApplicationSpecificKeyboardViewExtension>: UnifiedKeyModelProtocol {
    var textSize: Design.Fonts.LabelFontSizeStrategy = .large
    var becomesKatakanaKey = false

    @MainActor private func isKatakanaKey(variableStates: VariableStates) -> Bool {
        becomesKatakanaKey && variableStates.isComposing && variableStates.tabManager.existentialTab() != .flick_numbersymbols
    }

    @MainActor private func target(variableStates: VariableStates) -> KeyboardLanguage {
        let current = variableStates.tabManager.existentialTab().language ?? variableStates.keyboardLanguage
        return current == .en_US ? .ja_JP : .en_US
    }

    func pressActions(variableStates: VariableStates) -> [ActionType] {
        isKatakanaKey(variableStates: variableStates)
            ? [.completeCharacterForm([.katakana])]
            : [target(variableStates: variableStates).letterTabAction]
    }

    func longPressActions(variableStates _: VariableStates) -> LongpressActionType {
        .none
    }
    func variationSpace(variableStates: VariableStates) -> UnifiedVariationSpace {
        guard isKatakanaKey(variableStates: variableStates) else {
            return .none
        }
        return .fourWay([
            .top: UnifiedVariation(label: .text("ｶﾅ"), pressActions: [.completeCharacterForm([.halfwidthKatakana])]),
        ])
    }
    func isFlickAble(to direction: FlickDirection, variableStates: VariableStates) -> Bool {
        direction == .top && isKatakanaKey(variableStates: variableStates)
    }

    func label<ThemeExtension>(width: CGFloat, theme _: ThemeData<ThemeExtension>, states: VariableStates, color: Color?) -> KeyLabel<Extension> where ThemeExtension: ApplicationSpecificKeyboardViewExtensionLayoutDependentDefaultThemeProvidable {
        KeyLabel(.text(isKatakanaKey(variableStates: states) ? "カナ" : target(variableStates: states).symbol), width: width, textSize: textSize, textColor: color)
    }

    func backgroundStyleWhenUnpressed<ThemeExtension>(states _: VariableStates, theme: ThemeData<ThemeExtension>) -> UnifiedKeyBackgroundStyleValue where ThemeExtension: ApplicationSpecificKeyboardViewExtensionLayoutDependentDefaultThemeProvidable {
        (theme.specialKeyFillColor.color, theme.specialKeyFillColor.blendMode)
    }
    func feedback(variableStates _: VariableStates) {
        KeyboardFeedback<Extension>.tabOrOtherKey()
    }
}
