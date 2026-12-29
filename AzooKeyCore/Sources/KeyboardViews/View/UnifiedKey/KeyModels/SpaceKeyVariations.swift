import CustardKit
import Foundation

/// 空白キーのフリック。フリック入力とローマ字入力で同じ割り当てにする。
/// 変換中は押すと次候補になるので、半角の空白も右へのフリックで入れられるようにする。
enum SpaceKeyVariations {
    /// - Parameter movesCursor: 候補を選んでいないときに、左へのフリックでカーソルを動かすかどうか。
    ///   ローマ字入力の横長のキーでは、親指が左へ流れただけで空白が入らなくなるので使わない。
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
