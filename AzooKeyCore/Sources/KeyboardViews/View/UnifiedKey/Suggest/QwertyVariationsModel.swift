import Foundation
import SwiftUI

public struct QwertyVariationsModel {

    public struct VariationElement: Sendable, Equatable {
        var label: KeyLabelType
        var actions: [ActionType]
    }

    let variations: [VariationElement]
    var direction: VariationsViewDirection

    init(_ variations: [VariationElement], direction: VariationsViewDirection = .center) {
        self.variations = variations
        self.direction = direction
    }

    @MainActor func performSelected(selection: Int?, actionManager: some UserActionManager, variableStates: VariableStates) {
        if self.variations.isEmpty {
            return
        }
        guard let selection else {
            return
        }
        actionManager.registerActions(self.variations[selection].actions, variableStates: variableStates)
    }

    func getSelection(dx: CGFloat, tabDesign: TabDependentDesign) -> Int {
        let count = CGFloat(self.variations.count)
        // 候補の間隔。dxはキーの中央を押したものとして扱う。
        let pitch = tabDesign.keyViewWidth + tabDesign.horizontalSpacing
        let start: CGFloat = switch self.direction {
        case .center: -pitch * count / 2
        case .right: -pitch / 2
        case .left: -pitch * (count - 0.5)
        }
        let selection = (dx - start) / pitch
        return min(max(Int(selection), 0), Int(count) - 1)
    }
}
