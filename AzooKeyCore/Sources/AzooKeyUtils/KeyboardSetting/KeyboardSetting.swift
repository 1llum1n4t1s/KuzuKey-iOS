//
//  KeyboardSetting.swift
//  KeyboardSetting
//
//  Created by ensan on 2021/08/10.
//  Copyright © 2021 ensan. All rights reserved.
//

import Foundation
import SwiftUI

protocol Savable {
    associatedtype SaveValue
    var saveValue: SaveValue {get}
    static func get(_ value: Any) -> Self?
}

@propertyWrapper
public struct KeyboardSetting<T: KeyboardSettingKey> {
    public init(_ key: T) {}
    @MainActor public var wrappedValue: T.Value {
        get {
            T.value
        }
        set {
            T.value = newValue
        }
    }
}

/// 生の`SettingKey`の値を`@State`で宣言した場合、更新の反映ができない。
/// `SettingUpdater`で包むことで、設定の更新を行いつつUIの更新も行われるようにできる。
@MainActor public struct SettingUpdater<Wrapped: KeyboardSettingKey> {
    private var currentValue: Wrapped.Value

    public var value: Wrapped.Value {
        get {
            currentValue
        }
        set {
            currentValue = newValue
            Wrapped.value = newValue
        }
    }

    public init() {
        self.currentValue = Wrapped.value
    }

    /// 保存されている値を読み直す。書き戻すと、キーボード側で変えた値が古いものとして捨てられるので、読むだけにする。
    public mutating func reload() {
        self.currentValue = Wrapped.value
    }
}

public protocol KeyboardSettingKey {
    associatedtype Value: Sendable
    static var defaultValue: Value { get }
    @MainActor static var title: LocalizedStringResource { get }
    @MainActor static var explanation: LocalizedStringResource { get }
    @MainActor static var value: Value { get set }
    static var requireFullAccess: Bool { get }
}

public protocol StoredInUserDefault {
    associatedtype Value
    static var key: String { get }
}

public extension KeyboardSettingKey {
    static var requireFullAccess: Bool {
        false
    }
}
