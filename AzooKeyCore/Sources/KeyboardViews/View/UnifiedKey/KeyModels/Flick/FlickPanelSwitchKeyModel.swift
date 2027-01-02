import CustardKit
import Foundation
import KeyboardThemes
import SwiftUI

struct FlickPanelSwitchKeyModel<Extension: ApplicationSpecificKeyboardViewExtension>: UnifiedKeyModelProtocol {
    @MainActor private func currentPanel(variableStates: VariableStates) -> FlickPanel {
        variableStates.tabManager.existentialTab().flickPanel ?? .japanese
    }

    @MainActor private func destinations(variableStates: VariableStates) -> [FlickPanel] {
        currentPanel(variableStates: variableStates).following(in: Extension.SettingProvider.flickPanels)
    }

    @MainActor private func variations(variableStates: VariableStates) -> [FlickDirection: UnifiedVariation] {
        guard let panel = destinations(variableStates: variableStates).dropFirst().first else {
            return [:]
        }
        return [.top: UnifiedVariation(label: .text(panel.label), pressActions: [.moveTab(panel.tab)])]
    }

    func pressActions(variableStates: VariableStates) -> [ActionType] {
        destinations(variableStates: variableStates).first.map { [.moveTab($0.tab)] } ?? []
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
        let current = currentPanel(variableStates: states)
        let text = destinations(variableStates: states).first?.label ?? current.label
        let label = KeyLabel<Extension>(.text(text), width: width, textColor: color)
        guard Extension.SettingProvider.showsFlickPanelLamps else {
            return label
        }
        let lamps: [KeyLamp] = FlickPanel.allCases
            .filter { $0 == current || Extension.SettingProvider.flickPanels.contains($0) }
            .map { KeyLamp(color: $0.lampColor, isLit: $0 == current) }
        return label.lamps(lamps)
    }

    func backgroundStyleWhenUnpressed<ThemeExtension>(states _: VariableStates, theme: ThemeData<ThemeExtension>) -> UnifiedKeyBackgroundStyleValue where ThemeExtension: ApplicationSpecificKeyboardViewExtensionLayoutDependentDefaultThemeProvidable {
        (theme.specialKeyFillColor.color, theme.specialKeyFillColor.blendMode)
    }

    func feedback(variableStates _: VariableStates) {
        KeyboardFeedback<Extension>.tabOrOtherKey()
    }
}

private extension FlickPanel {
    var lampColor: Color {
        switch self {
        case .japanese: Color(red: 0.10, green: 0.78, blue: 0.35)
        case .english: Color(red: 0.08, green: 0.56, blue: 1.00)
        case .numbers: Color(red: 1.00, green: 0.52, blue: 0.04)
        }
    }
}
