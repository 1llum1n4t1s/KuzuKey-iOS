import Foundation

public struct MultiTapInput: Sendable {
    static let interval: TimeInterval = 1

    private static let cycles: [String: [String]] = {
        let kana = [
            "あいうえおぁぃぅぇぉ", "かきくけこ", "さしすせそ", "たちつてとっ", "なにぬねの",
            "はひふへほ", "まみむめも", "やゆよゃゅょ", "らりるれろ", "わをんゎー", "、。？！",
        ]
        let letters = ["abc", "def", "ghi", "jkl", "mno", "pqrs", "tuv", "wxyz"].map { $0 + $0.uppercased() }
        let symbols = ["@#/&_", "'\"()", ".,?!"]
        return Dictionary(uniqueKeysWithValues: (kana + letters + symbols).map { (String($0.prefix(1)), $0.map(String.init)) })
    }()

    static func pressActions(_ actions: [ActionType], tab: KeyboardTab.ExistentialTab, flickOnly: Bool) -> [ActionType] {
        guard !flickOnly, tab == .flick_hira || tab == .flick_abc,
              actions.count == 1, case let .input(text, simplyInsert: false) = actions[0],
              let cycle = cycles[text] else {
            return actions
        }
        return [.multiTapInput(cycle)]
    }

    public enum Step: Equatable, Sendable {
        case insert(String)
        case replace(String)
    }

    private struct Pending {
        var key: [String]
        var characters: [String]
        var index: Int
        var date: Date
        var textChangedCount: Int
    }

    private var pending: Pending?

    public init() {}

    public func isActive(textChangedCount: Int, now: Date = Date()) -> Bool {
        guard let pending else { return false }
        return pending.textChangedCount == textChangedCount && (0...Self.interval).contains(now.timeIntervalSince(pending.date))
    }

    public mutating func advance(_ key: [String], isUppercase: Bool, textChangedCount: Int, now: Date = Date(), canReplace: (String) -> Bool) -> Step {
        if var next = pending, next.key == key, isActive(textChangedCount: textChangedCount, now: now) {
            let current = next.characters[next.index]
            if canReplace(current) {
                next.index = (next.index + 1) % next.characters.count
                next.date = now
                self.pending = next
                return .replace(next.characters[next.index])
            }
        }
        let characters = isUppercase ? key.map { $0 == $0.lowercased() ? $0.uppercased() : $0.lowercased() } : key
        self.pending = .init(key: key, characters: characters, index: 0, date: now, textChangedCount: textChangedCount)
        return .insert(characters[0])
    }

    public mutating func didApply(textChangedCount: Int) {
        self.pending?.textChangedCount = textChangedCount
    }

    public mutating func finish(before actions: [ActionType], textChangedCount: Int, now: Date = Date()) -> Bool {
        if actions.count == 1, case .setSearchQuery = actions[0] {
            return false
        }
        let isActive = self.isActive(textChangedCount: textChangedCount, now: now)
        self.reset()
        return isActive && actions == [.moveCursor(1)]
    }

    public mutating func reset() {
        self.pending = nil
    }
}
