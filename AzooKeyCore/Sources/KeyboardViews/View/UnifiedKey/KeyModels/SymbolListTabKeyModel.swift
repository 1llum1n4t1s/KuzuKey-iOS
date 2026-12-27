import Foundation
import KeyboardThemes
import SwiftUI

/// 記号の一覧を開くキー。
/// キーボードの切り替えキーを自前で置く必要がある端末では、同じ場所を地球儀キーにする。その場合の記号の一覧は、タブバーの絵文字のパネルから開く。
struct SymbolListTabKeyModel<Extension: ApplicationSpecificKeyboardViewExtension>: UnifiedKeyModelProtocol {
    func pressActions(variableStates _: VariableStates) -> [ActionType] {
        SemiStaticStates.shared.needsInputModeSwitchKey ? [] : [.moveTab(.system(.symbol_list_tab))]
    }
    func longPressActions(variableStates _: VariableStates) -> LongpressActionType {
        .none
    }
    func variationSpace(variableStates _: VariableStates) -> UnifiedVariationSpace {
        .none
    }

    func label<ThemeExtension>(width: CGFloat, theme _: ThemeData<ThemeExtension>, states _: VariableStates, color: Color?) -> KeyLabel<Extension> where ThemeExtension: ApplicationSpecificKeyboardViewExtensionLayoutDependentDefaultThemeProvidable {
        KeyLabel(SemiStaticStates.shared.needsInputModeSwitchKey ? .changeKeyboard : .text("記号"), width: width, textColor: color)
    }
    func backgroundStyleWhenUnpressed<ThemeExtension>(states _: VariableStates, theme: ThemeData<ThemeExtension>) -> UnifiedKeyBackgroundStyleValue where ThemeExtension: ApplicationSpecificKeyboardViewExtensionLayoutDependentDefaultThemeProvidable {
        (theme.specialKeyFillColor.color, theme.specialKeyFillColor.blendMode)
    }
    func feedback(variableStates _: VariableStates) {
        KeyboardFeedback<Extension>.tabOrOtherKey()
    }
}
