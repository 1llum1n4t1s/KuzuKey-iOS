import Foundation
import KeyboardViews
import SwiftUI

public struct FlickPanelsSetting: KeyboardSettingKey, StoredInUserDefault {
    public static let title: LocalizedStringResource = "フリックで使うパネル"
    public static let explanation: LocalizedStringResource = "左の列のキーで切り替えるパネルを選びます。1つ以上が必要です。"
    public static let defaultValue = Set(FlickPanel.allCases)
    public static let key = "flick_panels"

    @MainActor public static var value: Set<FlickPanel> {
        get {
            let names = SharedStore.userDefaults.object(forKey: key) as? [String]
            let panels = Set((names ?? []).compactMap(FlickPanel.init(rawValue:)))
            return panels.isEmpty ? defaultValue : panels
        }
        set {
            guard !newValue.isEmpty else {
                return
            }
            SharedStore.userDefaults.set(FlickPanel.allCases.filter(newValue.contains).map(\.rawValue), forKey: key)
        }
    }
}
