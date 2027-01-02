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

    var label: String {
        switch self {
        case .japanese: "あいう"
        case .english: "ABC"
        case .numbers: "123"
        }
    }

    var tab: TabData {
        switch self {
        case .japanese: .system(.user_japanese)
        case .english: .system(.user_english)
        case .numbers: .system(.flick_numbersymbols)
        }
    }

    func following(in panels: Set<FlickPanel>) -> [FlickPanel] {
        let all = Self.allCases
        let index = all.firstIndex(of: self) ?? 0
        return (all[(index + 1)...] + all[..<index]).filter(panels.contains)
    }

    func custard(switchingBetween panels: Set<FlickPanel>, needsInputModeSwitchKey: Bool) -> Custard {
        var custard = self.custard
        var interface = custard.interface
        for y in [0.0, 1, 2, 3] {
            interface.keys[.gridFit(.init(x: 0, y: y))] = nil
        }
        func place(_ key: CustardInterfaceKey, y: Double, height: Double = 1) {
            interface.keys[.gridFit(.init(x: 0, y: y, width: 1, height: height))] = key
        }
        let others = self.following(in: panels)
        place(.system(.flickCursorMode), y: 0, height: others.isEmpty ? 3 : 1)
        if !others.isEmpty {
            place(.system(.flickPanelSwitch), y: 1, height: 2)
        }
        if needsInputModeSwitchKey {
            interface.keys[.gridFit(.init(x: 0, y: 3, width: 0.4))] = .system(.inputModeSwitch)
            interface.keys[.gridFit(.init(x: 0.4, y: 3, width: 0.6))] = .system(.layoutSwitch)
        } else {
            place(.system(.layoutSwitch), y: 3)
        }
        custard.interface = interface
        return custard
    }
}
