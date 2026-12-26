//
//  KeyFlickSetting.swift
//  azooKey
//
//  Created by ensan on 2020/10/04.
//  Copyright © 2020 ensan. All rights reserved.
//

import CustardKit
import Foundation

public enum CustomizableFlickKey: String, Sendable {
    case kogana = "kogana"
    case kanaSymbols = "kana_symbols"
    case hiraTab = "hira_tab"
    case abcTab = "abc_tab"
    case symbolsTab = "symbols_tab"

    public var defaultSetting: KeyFlickSetting {
        switch self {
        case .kogana:
            return KeyFlickSetting(
                identifier: self,
                center: FlickCustomKey(label: "ﾞﾟ小", actions: [.replaceDefault(.default)]),
                left: FlickCustomKey(label: "", actions: []),
                top: FlickCustomKey(label: "", actions: []),
                right: FlickCustomKey(label: "", actions: []),
                bottom: FlickCustomKey(label: "", actions: [])
            )
        case .kanaSymbols:
            return KeyFlickSetting(
                identifier: self,
                center: FlickCustomKey(label: "、。?!", actions: [.input("、")]),
                left: FlickCustomKey(label: "。", actions: [.input("。")]),
                top: FlickCustomKey(label: "？", actions: [.input("？")]),
                right: FlickCustomKey(label: "！", actions: [.input("！")]),
                bottom: FlickCustomKey(label: "", actions: [])
            )
        case .hiraTab:
            return KeyFlickSetting(
                identifier: self,
                center: FlickCustomKey(label: "あいう", actions: [.moveTab(.system(.user_japanese))]),
                left: FlickCustomKey(label: "", actions: []),
                top: FlickCustomKey(label: "", actions: []),
                right: FlickCustomKey(label: "", actions: []),
                bottom: FlickCustomKey(label: "", actions: [])
            )
        case .abcTab:
            return KeyFlickSetting(
                identifier: self,
                center: FlickCustomKey(label: "ABC", actions: [.moveTab(.system(.user_english))]),
                left: FlickCustomKey(label: "", actions: []),
                top: FlickCustomKey(label: "", actions: []),
                right: FlickCustomKey(label: "→", actions: [.moveCursor(1)], longpressActions: .init(repeat: [.moveCursor(1)])),
                bottom: FlickCustomKey(label: "", actions: [])
            )
        case .symbolsTab:
            return KeyFlickSetting(
                identifier: self,
                center: FlickCustomKey(label: "123", actions: [.moveTab(.system(.qwerty_numbers))], longpressActions: .init(start: [.moveTab(.system(.symbol_list_tab))])),
                left: FlickCustomKey(label: "", actions: []),
                top: FlickCustomKey(label: "☆123", actions: [.moveTab(.system(.flick_numbersymbols))]),
                right: FlickCustomKey(label: "", actions: []),
                bottom: FlickCustomKey(label: "", actions: [])
            )
        }
    }
}

public enum FlickKeyPosition: String, Codable, Sendable {
    case left = "left"
    case top = "top"
    case right = "right"
    case bottom = "bottom"
    case center = "center"
}

public struct FlickCustomKey: Equatable, Sendable, Hashable {
    public var label: String
    public var actions: [CodableActionData]
    public var longpressActions: CodableLongpressActionData

    public init(label: String, actions: [CodableActionData], longpressActions: CodableLongpressActionData = .none) {
        self.label = label
        self.actions = actions
        self.longpressActions = longpressActions
    }
}

public struct KeyFlickSetting: Equatable, Sendable, Hashable {
    public var left: FlickCustomKey
    public var top: FlickCustomKey
    public var right: FlickCustomKey
    public var bottom: FlickCustomKey
    public var center: FlickCustomKey

    public let identifier: CustomizableFlickKey

    public init(identifier: CustomizableFlickKey, center: FlickCustomKey, left: FlickCustomKey, top: FlickCustomKey, right: FlickCustomKey, bottom: FlickCustomKey) {
        self.identifier = identifier
        self.center = center
        self.left = left
        self.top = top
        self.right = right
        self.bottom = bottom
    }
}

extension KeyFlickSetting {
    public typealias SettingData = (labelType: KeyLabelType, actions: [ActionType], longpressActions: LongpressActionType, flick: [FlickDirection: FlickedKeyModel])

    public func compiled() -> SettingData {
        let targets: [(path: KeyPath<KeyFlickSetting, FlickCustomKey>, direction: FlickDirection)] = [(\.left, .left), (\.top, .top), (\.right, .right), (\.bottom, .bottom)]
        let dict: [FlickDirection: FlickedKeyModel] = targets.reduce(into: [:]) {dict, target in
            let item = self[keyPath: target.path]
            if item.label.isEmpty {
                return
            }
            let model = FlickedKeyModel(
                labelType: .text(item.label),
                pressActions: item.actions.map {$0.actionType},
                longPressActions: item.longpressActions.longpressActionType
            )
            dict[target.direction] = model
        }
        return (.text(self.center.label), self.center.actions.map {$0.actionType}, self.center.longpressActions.longpressActionType, dict)
    }
}
