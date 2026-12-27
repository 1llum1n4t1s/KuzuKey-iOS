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
        switch self {
        case .special(.emoji), .special(.symbol_list), .special(.clipboard_history_tab), .special(.quick_settings): true
        default: false
        }
    }
}

struct TabBarItem {
    let label: TabBarItemLabel
    /// 読み上げに使う名前
    let title: LocalizedStringKey
    let actions: [ActionType]
    /// 項目の数に関わらず、バーの中央に置くかどうか
    var isCentered = false

    /// 押すと開くタブ
    var destination: TabData? {
        for case let .moveTab(tab) in actions {
            return tab
        }
        return nil
    }

    /// 何も入力していないときに、キーの上に並べる項目。
    /// - Parameters:
    ///   - undoAction: 直前の削除を取り消せるときの操作。ほかの項目の位置が動かないように、設定の項目と入れ替える。
    ///   - includesClipboardHistory: クリップボード履歴が有効なときは、履歴を開くボタンを加える。
    static func items(undoAction: ActionType?, includesClipboardHistory: Bool) -> [Self] {
        var items: [Self] = if let undoAction {
            [
                .init(label: .image("arrow.uturn.backward"), title: "取り消す", actions: [undoAction]),
            ]
        } else {
            [
                .init(label: .image("gearshape"), title: "設定", actions: [.setTabBar(.off), .moveTab(.system(.quick_settings_tab))]),
            ]
        }
        // 保存したパスワードを出せるのはiOSの標準のキーボードだけなので、そちらへ切り替える
        items.append(.init(label: .image("key"), title: "パスワードの自動入力", actions: [.switchToNextKeyboard]))
        items.append(.init(label: .image("arrow.left.and.right"), title: "カーソル移動", actions: [.setCursorBar(.on)], isCentered: true))
        items.append(.init(label: .image("face.smiling"), title: "絵文字と記号", actions: [.setTabBar(.off), .moveTab(.system(.emoji_tab))]))
        if includesClipboardHistory {
            items.append(.init(label: .image("doc.badge.clock"), title: "クリップボード履歴", actions: [.setTabBar(.off), .moveTab(.system(.clipboard_history_tab))]))
        }
        items.append(.init(label: .image("keyboard.chevron.compact.down"), title: "キーボードを閉じる", actions: [.dismissKeyboard]))
        return items
    }

    /// 数字と記号のタブで、何も入力していないときに並べる記号。
    static var symbolItems: [Self] {
        ["→", "♪", "♡", "☆", "@", "「」", "&", "*", "#"].map {
            .init(label: .text($0), title: LocalizedStringKey($0), actions: [.input($0)])
        }
    }
}
