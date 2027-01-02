//
//  TabBarData.swift
//  azooKey
//
//  Created by ensan on 2021/02/21.
//  Copyright © 2021 ensan. All rights reserved.
//

import CustardKit
import Foundation
import SwiftUI

enum TabBarItemLabel {
    case image(String)
    case text(String)
}

extension KeyboardTab.ExistentialTab {
    /// キーの代わりに開くパネルかどうか。タブバーの項目から戻れるように、開いている間はタブバーを隠さない。
    var isTabBarPanel: Bool {
        isSpecial
    }
}

extension TabBarItemKind {
    var label: TabBarItemLabel {
        switch self {
        case .settings: .image("gearshape")
        case .symbol: .text("記号")
        case .emoji: .image("face.smiling")
        case .kaomoji: .text("(^^)")
        case .cursor: .image("arrow.left.and.right")
        case .clipboardHistory: .image("doc.badge.clock")
        case .resize: .image("aspectratio")
        case .dismiss: .image("keyboard.chevron.compact.down")
        }
    }

    var title: LocalizedStringKey {
        switch self {
        case .settings: "設定"
        case .symbol: "記号"
        case .emoji: "絵文字"
        case .kaomoji: "顔文字"
        case .cursor: "カーソル移動"
        case .clipboardHistory: "クリップボード履歴"
        case .resize: "大きさの変更"
        case .dismiss: "キーボードを閉じる"
        }
    }

    var panel: TabData.SystemTab? {
        switch self {
        case .settings: .quick_settings_tab
        case .symbol: .symbol_list_tab
        case .emoji: .emoji_tab
        case .kaomoji: .kaomoji_tab
        case .clipboardHistory: .clipboard_history_tab
        case .cursor, .resize, .dismiss: nil
        }
    }

    func actions(isPanelOpen: Bool) -> [ActionType] {
        if let panel {
            return [.setTabBar(.off), .moveTab(.system(panel))]
        }
        return switch self {
        case .cursor:
            [.setCursorBar(.on)]
        case .resize:
            [.setTabBar(.off)] + (isPanelOpen ? [.moveTab(.system(.last_tab))] : []) + [.enableResizingMode]
        default:
            [.dismissKeyboard]
        }
    }
}

struct TabBarItem {
    let label: TabBarItemLabel
    /// 読み上げに使う名前
    let title: LocalizedStringKey
    let actions: [ActionType]
    /// 押すと開くタブ
    var destination: TabData?

    /// 何も入力していないときに、キーの上に並べる項目。
    static func items(_ kinds: [TabBarItemKind], undoAction: ActionType?, openPanel: TabBarItemKind? = nil, isPanelOpen: Bool) -> [Self] {
        var items = kinds.map {
            Self(label: $0.label, title: $0.title, actions: $0.actions(isPanelOpen: isPanelOpen), destination: $0.panel.map(TabData.system))
        }
        if let undoAction, let index = undoIndex(in: kinds, openPanel: openPanel) {
            items[index] = Self(label: .image("arrow.uturn.backward"), title: "取り消す", actions: [undoAction])
        }
        return items
    }

    static func undoIndex(in kinds: [TabBarItemKind], openPanel: TabBarItemKind?) -> Int? {
        guard let settingsIndex = kinds.firstIndex(of: .settings) else {
            return kinds.firstIndex { $0 != openPanel }
        }
        return openPanel == .settings ? nil : settingsIndex
    }

    /// 数字と記号のタブで、何も入力していないときに並べる記号。
    static var symbolItems: [Self] {
        ["→", "♪", "♡", "☆", "@", "「」", "&", "*", "#"].map {
            .init(label: .text($0), title: LocalizedStringKey($0), actions: ActionType.inputSymbol($0))
        }
    }
}
