//
//  MemoryResetCondition.swift
//  azooKey
//
//  Created by ensan on 2020/11/24.
//  Copyright © 2020 ensan. All rights reserved.
//

import Foundation

public enum MemoryResetCondition: Int, Savable {
    public typealias SaveValue = String
    case none = 0
    case need = 1

    public var saveValue: SaveValue {
        switch self {
        case .none:
            return "none"
        case .need:
            return "need\(Date().hashValue)"
        }
    }

    public static func get(_ value: Any) -> MemoryResetCondition? {
        if let value = value as? SaveValue {
            if value.hasPrefix("none") {
                return MemoryResetCondition.none
            } else if value.hasPrefix("need") {
                return .need
            }
        }
        return nil
    }

    public static func identifier(_ value: Any) -> String? {
        if let value = value as? SaveValue {
            if value.hasPrefix("none") {
                return nil
            } else if value.hasPrefix("need") {
                return String(value.dropFirst(4))
            }
        }
        return nil
    }

    private static let key = "memory_reset_setting"

    @MainActor public static func set(value: Self) {
        SharedStore.userDefaults.set(value.saveValue, forKey: key)
    }

    /// まだ実行していない消去の要求の識別子。実行したら`markFinished`で記録する。
    @MainActor public static func pendingResetIdentifier() -> String? {
        guard let object = SharedStore.userDefaults.object(forKey: key),
              let identifier = identifier(object),
              UserDefaults.standard.string(forKey: "finished_reset") != identifier else {
            return nil
        }
        return identifier
    }

    @MainActor public static func markFinished(_ identifier: String) {
        UserDefaults.standard.set(identifier, forKey: "finished_reset")
    }
}
