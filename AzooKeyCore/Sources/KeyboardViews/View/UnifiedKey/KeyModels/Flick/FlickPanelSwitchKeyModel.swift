import CustardKit
import Foundation
import KeyboardThemes
import SwiftUI

struct FlickPanelSwitchKeyModel<Extension: ApplicationSpecificKeyboardViewExtension>: UnifiedKeyModelProtocol {
    private let languageSwitch = LanguageSwitchKeyModel<Extension>()

    private enum Conversion {
        case katakana
        case width
        case restore

        var label: String {
            switch self {
            case .katakana: "カナ"
            case .width: "半角/全角"
            case .restore: "戻す"
            }
        }

        var actions: [ActionType] {
            switch self {
            case .katakana: [.completeCharacterForm([.katakana])]
            case .width: [.completeCharacterForm([.switchedWidth])]
            case .restore: [.restoreComposition]
            }
        }
    }

    @MainActor private func conversion(variableStates: VariableStates) -> Conversion? {
        if variableStates.canRestoreComposition {
            return .restore
        }
        guard variableStates.isComposing else {
            return nil
        }
        return isJapanesePanel(variableStates) ? .katakana : .width
    }

    @MainActor private func isJapanesePanel(_ variableStates: VariableStates) -> Bool {
        variableStates.tabManager.existentialTab().flickPanel == .japanese
    }

    @MainActor private func pressConversion(variableStates: VariableStates) -> Conversion? {
        isJapanesePanel(variableStates) ? conversion(variableStates: variableStates) : nil
    }

    @MainActor private func variations(variableStates: VariableStates) -> [FlickDirection: UnifiedVariation] {
        guard let conversion = conversion(variableStates: variableStates) else {
            return [:]
        }
        guard isJapanesePanel(variableStates) else {
            return [.top: UnifiedVariation(label: .text(conversion.label), pressActions: conversion.actions)]
        }
        var variations: [FlickDirection: UnifiedVariation] = [
            .right: UnifiedVariation(label: .text("ABC"), pressActions: languageSwitch.pressActions(variableStates: variableStates)),
        ]
        if conversion == .katakana {
            variations[.top] = UnifiedVariation(label: .text("ｶﾅ"), pressActions: [.completeCharacterForm([.halfwidthKatakana])])
        }
        return variations
    }

    func pressActions(variableStates: VariableStates) -> [ActionType] {
        pressConversion(variableStates: variableStates)?.actions ?? languageSwitch.pressActions(variableStates: variableStates)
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

    func label<ThemeExtension>(width: CGFloat, theme: ThemeData<ThemeExtension>, states: VariableStates, color: Color?) -> KeyLabel<Extension> where ThemeExtension: ApplicationSpecificKeyboardViewExtensionLayoutDependentDefaultThemeProvidable {
        if let conversion = pressConversion(variableStates: states) {
            KeyLabel<Extension>(.text(conversion.label), width: width, textColor: color)
        } else {
            languageSwitch.label(width: width, theme: theme, states: states, color: color)
        }
    }

    func backgroundStyleWhenUnpressed<ThemeExtension>(states _: VariableStates, theme: ThemeData<ThemeExtension>) -> UnifiedKeyBackgroundStyleValue where ThemeExtension: ApplicationSpecificKeyboardViewExtensionLayoutDependentDefaultThemeProvidable {
        (theme.specialKeyFillColor.color, theme.specialKeyFillColor.blendMode)
    }

    func feedback(variableStates _: VariableStates) {
        KeyboardFeedback<Extension>.tabOrOtherKey()
    }
}
