//
//  OneHandedModeSetting.swift
//  azooKey
//
//  Created by ensan on 2021/03/12.
//  Copyright © 2021 ensan. All rights reserved.
//

import Foundation
import SwiftUI
import SwiftUIUtils

public struct OneHandedModeSetting: Sendable, Codable, StaticInitialValueAvailable {
    public static let initialValue = Self()

    // v3.1+: レイアウトに依存せず、向きごとに保持
    private(set) var vertical = OneHandedModeSettingItem()
    private(set) var horizontal = OneHandedModeSettingItem()
    private(set) var verticalHeight = OneHandedModeHeightSettingItem()
    private(set) var horizontalHeight = OneHandedModeHeightSettingItem()

    private func keyPath(orientation: KeyboardOrientation) -> WritableKeyPath<Self, OneHandedModeSettingItem> {
        switch orientation {
        case .vertical: return \.vertical
        case .horizontal: return \.horizontal
        }
    }

    public func item(orientation: KeyboardOrientation) -> OneHandedModeSettingItem {
        self[keyPath: keyPath(orientation: orientation)]
    }

    public func heightItem(orientation: KeyboardOrientation) -> OneHandedModeHeightSettingItem {
        switch orientation {
        case .vertical:
            self.verticalHeight
        case .horizontal:
            self.horizontalHeight
        }
    }

    /// 表示する幅と、画面の中央からの横のずれ。幅いっぱいのときは、保存した幅ではなく今の幅に合わせる。
    func frame(orientation: KeyboardOrientation, containerWidth: CGFloat) -> (width: CGFloat, x: CGFloat) {
        let item = item(orientation: orientation)
        // 1.0.0は、決める前の幅も保存した。高さと同じく、決めたものだけを使う
        guard item.isFullWidth != true, heightItem(orientation: orientation).userHasOverwrittenKeyboardHeightSetting else {
            return (containerWidth, 0)
        }
        // 安全のため、画面の幅を超える値を許可しない
        let width = min(item.width, containerWidth)
        let limit = (containerWidth - width) / 2
        return (width, max(-limit, min(item.position.x, limit)))
    }

    public func bottomOffset(orientation: KeyboardOrientation) -> CGFloat {
        let item = heightItem(orientation: orientation)
        // 1.0.0は、決める前の余白も保存した。高さと同じく、決めたものだけを使う
        return item.userHasOverwrittenKeyboardHeightSetting ? max(0, item.bottomOffset ?? 0) : 0
    }

    mutating func update(orientation: KeyboardOrientation, process: (inout OneHandedModeSettingItem) -> Void) {
        process(&self[keyPath: keyPath(orientation: orientation)])
    }

    /// 既定の高さと幅いっぱいは値ではなく印で保存する。値を保存すると、既定の高さや画面の幅が変わっても反映されない。
    mutating func set(
        orientation: KeyboardOrientation,
        size: CGSize,
        position: CGPoint,
        bottomOffset: CGFloat,
        isDefaultHeight: Bool = false,
        isFullWidth: Bool = false
    ) {
        self[keyPath: keyPath(orientation: orientation)].isLastOnehandedMode = true
        self[keyPath: keyPath(orientation: orientation)].hasUsed = true
        self[keyPath: keyPath(orientation: orientation)].isFullWidth = isFullWidth
        self[keyPath: keyPath(orientation: orientation)].width = size.width
        self[keyPath: keyPath(orientation: orientation)].position = CGPoint(x: position.x, y: 0)
        let height = OneHandedModeHeightSettingItem(
            height: isDefaultHeight ? nil : size.height,
            bottomOffset: max(0, bottomOffset),
            userHasOverwrittenKeyboardHeightSetting: true,
            isNeverDefaultHeight: true
        )
        switch orientation {
        case .vertical:
            self.verticalHeight = height
        case .horizontal:
            self.horizontalHeight = height
        }
    }

    /// 全幅に戻す。残すと、次に大きさを変えるときに前の幅と余白から始まる。高さは全幅でも使うので残す。
    mutating func resetToFullWidth(orientation: KeyboardOrientation) {
        self[keyPath: keyPath(orientation: orientation)].isLastOnehandedMode = false
        self[keyPath: keyPath(orientation: orientation)].isFullWidth = true
        self[keyPath: keyPath(orientation: orientation)].position = .zero
        switch orientation {
        case .vertical:
            self.verticalHeight.bottomOffset = 0
        case .horizontal:
            self.horizontalHeight.bottomOffset = 0
        }
    }
}

// MARK: - Backward compatible decoding (merge per-layout -> per-orientation)
extension OneHandedModeSetting {
    private enum CodingKeys: String, CodingKey {
        case vertical
        case horizontal
        case verticalHeight
        case horizontalHeight
        // legacy keys (<= v2.5)
        case flick_vertical
        case flick_horizontal
        case qwerty_vertical
        case qwerty_horizontal
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)

        // New keys exist → decode straightforwardly
        if container.contains(.vertical) || container.contains(.horizontal) {
            self.vertical = try container.decodeIfPresent(OneHandedModeSettingItem.self, forKey: .vertical) ?? .init()
            self.horizontal = try container.decodeIfPresent(OneHandedModeSettingItem.self, forKey: .horizontal) ?? .init()
            self.verticalHeight = try container.decodeIfPresent(OneHandedModeHeightSettingItem.self, forKey: .verticalHeight) ?? .init()
            self.horizontalHeight = try container.decodeIfPresent(OneHandedModeHeightSettingItem.self, forKey: .horizontalHeight) ?? .init()
            return
        }

        // Legacy decoding: merge per-layout items into per-orientation
        let flickV = try container.decodeIfPresent(OneHandedModeSettingItem.self, forKey: .flick_vertical) ?? .init()
        let flickH = try container.decodeIfPresent(OneHandedModeSettingItem.self, forKey: .flick_horizontal) ?? .init()
        let qwertyV = try container.decodeIfPresent(OneHandedModeSettingItem.self, forKey: .qwerty_vertical) ?? .init()
        let qwertyH = try container.decodeIfPresent(OneHandedModeSettingItem.self, forKey: .qwerty_horizontal) ?? .init()

        // Prefer entries that were actually used; fall back to the other layout
        self.vertical = qwertyV.hasUsed ? qwertyV : flickV
        self.horizontal = qwertyH.hasUsed ? qwertyH : flickH

        self.verticalHeight = try container.decodeIfPresent(OneHandedModeHeightSettingItem.self, forKey: .verticalHeight) ?? .init()
        self.horizontalHeight = try container.decodeIfPresent(OneHandedModeHeightSettingItem.self, forKey: .horizontalHeight) ?? .init()
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(self.vertical, forKey: .vertical)
        try container.encode(self.horizontal, forKey: .horizontal)
        try container.encode(self.verticalHeight, forKey: .verticalHeight)
        try container.encode(self.horizontalHeight, forKey: .horizontalHeight)
    }
}

public struct OneHandedModeSettingItem: Sendable, Codable {
    // 最後の状態がOneHandedModeだったかどうか
    var isLastOnehandedMode: Bool = false
    // 使われたことがあるか
    var hasUsed: Bool = false
    // データ
    var width: CGFloat = .zero
    var position: CGPoint = .zero
    /// 幅いっぱいか。`width`の代わりに、表示するときの画面の幅を使う。
    var isFullWidth: Bool?
}

/// v2.5で導入。
public struct OneHandedModeHeightSettingItem: Sendable, Codable {
    var height: CGFloat?
    /// キー領域とキーボード下端の間に確保する余白。nilは旧バージョンの保存値を表す。
    var bottomOffset: CGFloat?
    /// 片手モードの高さスケール設定（v2.4.2まで存在）に対して片手モード上の高さ設定を優先させるか判定するための値。
    public var userHasOverwrittenKeyboardHeightSetting: Bool = false
    /// 高さが必ず利用者の決めたものか。nilは、既定の高さも保存した1.0.0の値を表す。
    var isNeverDefaultHeight: Bool?
}
