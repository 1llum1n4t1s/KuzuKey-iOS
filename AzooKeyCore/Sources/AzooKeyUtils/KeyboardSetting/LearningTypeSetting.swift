//
//  LearningTypeSetting.swift
//  LearningTypeSetting
//
//  Created by ensan on 2021/08/11.
//  Copyright © 2021 ensan. All rights reserved.
//

import Foundation
import KanaKanjiConverterModule
import SwiftUI

public extension LearningType {
    var string: LocalizedStringKey {
        switch self {
        case .inputAndOutput: return "学習する"
        case .onlyOutput: return "新しく覚えない"
        case .nothing: return "学習を使わない"
        }
    }

    var id: Int {
        self.rawValue
    }

    var needUpdateMemory: Bool {
        self == .inputAndOutput
    }

    var needUsingMemory: Bool {
        self != .nothing
    }
}

extension LearningType: Savable {
    typealias SaveValue = Int
    var saveValue: Int {
        self.id
    }

    public static func get(_ value: Any) -> LearningType? {
        if let id = value as? Int {
            return Self(rawValue: id)
        }
        return nil
    }
}

public struct LearningTypeSetting: KeyboardSettingKey {
    public static let defaultValue = LearningType.inputAndOutput
    public static let title: LocalizedStringResource = "変換の学習"
    public static let explanation: LocalizedStringResource = "選んだ候補を覚えて、次から出しやすくします。設定を変えても、これまでの学習は消えません。"
    public static let key = "memory_learining_styple_setting"
    @MainActor public static var value: LearningType {
        get {
            if let object = SharedStore.userDefaults.object(forKey: key),
               let value = LearningType.get(object) {
                return value
            }
            return defaultValue
        }
        set {
            SharedStore.userDefaults.set(newValue.saveValue, forKey: key)
        }
    }
}

public extension KeyboardSettingKey where Self == LearningTypeSetting {
    static var learningType: Self { .init() }
}
