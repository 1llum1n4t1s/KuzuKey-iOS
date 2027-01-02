import CustardKit
import Foundation
import KeyboardThemes
import SwiftUI

struct FlickCursorModeKeyModel<Extension: ApplicationSpecificKeyboardViewExtension>: UnifiedKeyModelProtocol {
    private enum Role {
        case katakana
        case width
        case restore
        case restoreWidth
        case cursor
    }

    @MainActor private func role(variableStates: VariableStates) -> Role {
        guard let panel = variableStates.tabManager.existentialTab().flickPanel else {
            return .cursor
        }
        if variableStates.canRestoreComposition {
            return panel == .japanese ? .restore : .restoreWidth
        }
        guard variableStates.isComposing else {
            return .cursor
        }
        return panel == .japanese ? .katakana : .width
    }

    @MainActor private func variations(variableStates: VariableStates) -> [FlickDirection: UnifiedVariation] {
        var variations: [FlickDirection: UnifiedVariation] = [
            .left: UnifiedVariation(label: .image("arrow.left"), pressActions: [.moveCursor(-1)], longPressActions: .init(repeat: [.moveCursor(-1)])),
            .right: UnifiedVariation(label: .image("arrow.right"), pressActions: [.moveCursor(1)], longPressActions: .init(repeat: [.moveCursor(1)])),
        ]
        if role(variableStates: variableStates) == .katakana {
            variations[.top] = UnifiedVariation(label: .text("ｶﾅ"), pressActions: [.completeCharacterForm([.halfwidthKatakana])])
        }
        return variations
    }

    func pressActions(variableStates: VariableStates) -> [ActionType] {
        switch role(variableStates: variableStates) {
        case .katakana: [.completeCharacterForm([.katakana])]
        case .width: [.completeCharacterForm([.switchedWidth])]
        case .restore, .restoreWidth: [.restoreComposition]
        case .cursor: [.setCursorBar(.toggle)]
        }
    }

    func longPressActions(variableStates _: VariableStates) -> LongpressActionType {
        .none
    }

    func variationSpace(variableStates: VariableStates) -> UnifiedVariationSpace {
        .fourWay(variations(variableStates: variableStates))
    }

    func isFlickAble(to direction: FlickDirection, variableStates: VariableStates) -> Bool {
        variations(variableStates: variableStates)[direction] != nil
    }

    func label<ThemeExtension>(width: CGFloat, theme _: ThemeData<ThemeExtension>, states: VariableStates, color: Color?) -> KeyLabel<Extension> where ThemeExtension: ApplicationSpecificKeyboardViewExtensionLayoutDependentDefaultThemeProvidable {
        let label: KeyLabelType = switch role(variableStates: states) {
        case .katakana: .text("カナ")
        case .width, .restoreWidth: .text("半角/全角")
        case .restore: .text("戻す")
        case .cursor: .image("arrowtriangle.left.and.line.vertical.and.arrowtriangle.right")
        }
        return KeyLabel(label, width: width, textColor: color)
    }

    func backgroundStyleWhenUnpressed<ThemeExtension>(states _: VariableStates, theme: ThemeData<ThemeExtension>) -> UnifiedKeyBackgroundStyleValue where ThemeExtension: ApplicationSpecificKeyboardViewExtensionLayoutDependentDefaultThemeProvidable {
        (theme.specialKeyFillColor.color, theme.specialKeyFillColor.blendMode)
    }

    func feedback(variableStates _: VariableStates) {
        KeyboardFeedback<Extension>.tabOrOtherKey()
    }
}
