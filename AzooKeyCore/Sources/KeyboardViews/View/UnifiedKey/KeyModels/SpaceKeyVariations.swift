import CustardKit
import Foundation

enum SpaceKeyVariations {
    @MainActor static func map(variableStates: VariableStates, movesCursor: Bool) -> [FlickDirection: UnifiedVariation] {
        var map: [FlickDirection: UnifiedVariation] = [
            .top: UnifiedVariation(label: .text("全角"), pressActions: [.input("　")]),
            .right: UnifiedVariation(label: .text("半角"), pressActions: [.input(" ")]),
            .bottom: UnifiedVariation(label: .text("Tab"), pressActions: [.input("\t")]),
        ]
        if variableStates.resultModel.selection != nil {
            map[.left] = UnifiedVariation(label: .text("前候補"), pressActions: [.selectCandidate(.offset(-1))], longPressActions: .init(repeat: [.selectCandidate(.offset(-1))]))
        } else if movesCursor {
            map[.left] = UnifiedVariation(label: .text("←"), pressActions: [.moveCursor(-1)], longPressActions: .init(repeat: [.moveCursor(-1)]))
        }
        return map
    }
}
