import CustardKit

public enum FlickPanel: String, CaseIterable, Sendable {
    case japanese
    case english
    case numbers

    private var custard: Custard {
        switch self {
        case .japanese: .flickJapanese
        case .english: .flickEnglish
        case .numbers: .flickNumberSymbols
        }
    }

    func custard(needsInputModeSwitchKey: Bool) -> Custard {
        var custard = self.custard
        var interface = custard.interface
        for y in [0.0, 1, 2, 3] {
            interface.keys[.gridFit(.init(x: 0, y: y))] = nil
        }
        func place(_ key: CustardInterfaceKey, y: Double, height: Double = 1) {
            interface.keys[.gridFit(.init(x: 0, y: y, width: 1, height: height))] = key
        }
        place(.system(.flickEmojiTab), y: 0)
        place(.system(.flickStar123Tab), y: 1)
        if needsInputModeSwitchKey {
            place(.system(.flickPanelSwitch), y: 2)
            place(.system(.inputModeSwitch), y: 3)
        } else {
            place(.system(.flickPanelSwitch), y: 2, height: 2)
        }
        custard.interface = interface
        return custard
    }
}
