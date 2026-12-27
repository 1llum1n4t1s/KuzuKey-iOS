import CustardKit
import Foundation
import KeyboardThemes
import SwiftUI

struct FlickKanaSymbolsKeyModel<Extension: ApplicationSpecificKeyboardViewExtension>: UnifiedKeyModelProtocol {
    func pressActions(variableStates: VariableStates) -> [ActionType] {
        MultiTapInput.pressActions(
            CustomizableFlickKey.kanaSymbols.defaultSetting.compiled().actions,
            tab: variableStates.tabManager.existentialTab(),
            flickOnly: Extension.SettingProvider.flickOnly
        )
    }
    func longPressActions(variableStates _: VariableStates) -> LongpressActionType {
        CustomizableFlickKey.kanaSymbols.defaultSetting.compiled().longpressActions
    }
    func variationSpace(variableStates _: VariableStates) -> UnifiedVariationSpace {
        let data = CustomizableFlickKey.kanaSymbols.defaultSetting.compiled()
        let map = data.flick.mapValues { UnifiedVariation(label: $0.labelType, pressActions: $0.pressActions, longPressActions: $0.longPressActions) }
        return .fourWay(map)
    }
    func isFlickAble(to direction: FlickDirection, variableStates _: VariableStates) -> Bool {
        let data = CustomizableFlickKey.kanaSymbols.defaultSetting.compiled()
        return data.flick.keys.contains(direction)
    }

    func label<ThemeExtension>(width: CGFloat, theme _: ThemeData<ThemeExtension>, states: VariableStates, color _: Color?) -> KeyLabel<Extension> where ThemeExtension: ApplicationSpecificKeyboardViewExtensionLayoutDependentDefaultThemeProvidable {
        let labelType = CustomizableFlickKey.kanaSymbols.defaultSetting.compiled().labelType
        return if Extension.SettingProvider.showsFlickGuide, case let .fourWay(flickMap) = variationSpace(variableStates: states) {
            KeyLabel(labelType.withFlickGuide(flickMap), width: width)
        } else {
            KeyLabel(labelType, width: width)
        }
    }
    func backgroundStyleWhenUnpressed<ThemeExtension>(states _: VariableStates, theme: ThemeData<ThemeExtension>) -> UnifiedKeyBackgroundStyleValue where ThemeExtension: ApplicationSpecificKeyboardViewExtensionLayoutDependentDefaultThemeProvidable {
        (theme.normalKeyFillColor.color, theme.normalKeyFillColor.blendMode)
    }
    func feedback(variableStates _: VariableStates) {
        KeyboardFeedback<Extension>.click()
    }
}
