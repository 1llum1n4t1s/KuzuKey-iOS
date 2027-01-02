import Foundation
import SwiftUIUtils

public enum TabBarItemKind: String, CaseIterable, Sendable {
    case settings
    case symbol
    case emoji
    case kaomoji
    case cursor
    case clipboardHistory = "clipboard_history"
    case resize
    case dismiss
}

public struct TabBarPreference: Sendable, Codable, Equatable, StaticInitialValueAvailable {
    public static let initialValue = Self()
    private static let defaultKinds: [TabBarItemKind] = [.settings, .symbol, .emoji, .kaomoji, .cursor, .clipboardHistory, .dismiss]

    private(set) var kinds = Self.defaultKinds

    private enum CodingKeys: String, CodingKey {
        case kinds
    }

    init() {}

    public init(from decoder: any Decoder) throws {
        let names = try decoder.container(keyedBy: CodingKeys.self).decode([String].self, forKey: .kinds)
        var kinds: [TabBarItemKind] = []
        for kind in names.compactMap(TabBarItemKind.init(rawValue:)) where !kinds.contains(kind) {
            kinds.append(kind)
        }
        if Self.canShow(kinds) {
            self.kinds = kinds
        }
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(kinds.map(\.rawValue), forKey: .kinds)
    }

    private static func canShow(_ kinds: [TabBarItemKind]) -> Bool {
        kinds.contains { $0 != .clipboardHistory }
    }

    func visibleKinds(includesClipboardHistory: Bool) -> [TabBarItemKind] {
        kinds.filter { includesClipboardHistory || $0 != .clipboardHistory }
    }

    func addableKinds(includesClipboardHistory: Bool) -> [TabBarItemKind] {
        TabBarItemKind.allCases.filter { !kinds.contains($0) && (includesClipboardHistory || $0 != .clipboardHistory) }
    }

    func canRemove(_ kind: TabBarItemKind) -> Bool {
        kinds.contains(kind) && Self.canShow(kinds.filter { $0 != kind })
    }

    mutating func add(_ kind: TabBarItemKind) {
        guard !kinds.contains(kind) else {
            return
        }
        kinds.append(kind)
    }

    mutating func remove(_ kind: TabBarItemKind) {
        guard canRemove(kind) else {
            return
        }
        kinds.removeAll { $0 == kind }
    }

    mutating func move(_ kind: TabBarItemKind, to target: TabBarItemKind) {
        guard let source = kinds.firstIndex(of: kind), let destination = kinds.firstIndex(of: target) else {
            return
        }
        kinds.remove(at: source)
        kinds.insert(kind, at: destination)
    }
}
