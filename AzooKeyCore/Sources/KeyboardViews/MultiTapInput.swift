import Foundation

/// 同じキーを続けて押すと文字を送る入力（ケータイ入力）の状態。
public struct MultiTapInput: Sendable {
    /// 同じキーの続きとみなす間隔
    static let interval: TimeInterval = 1

    /// 押すたびに送る文字の並び。先頭の文字を、キーを1度押したときの文字として引く。
    private static let cycles: [String: [String]] = {
        let kana = [
            "あいうえおぁぃぅぇぉ", "かきくけこ", "さしすせそ", "たちつてとっ", "なにぬねの",
            "はひふへほ", "まみむめも", "やゆよゃゅょ", "らりるれろ", "わをんゎー", "、。？！",
        ]
        let letters = ["abc", "def", "ghi", "jkl", "mno", "pqrs", "tuv", "wxyz"].map { $0 + $0.uppercased() }
        let symbols = ["@#/&_", "'\"()", ".,?!"]
        return Dictionary(uniqueKeysWithValues: (kana + letters + symbols).map { (String($0.prefix(1)), $0.map(String.init)) })
    }()

    /// フリックのキーを離したときの操作。文字を送るキーなら、送る入力に置き換える。
    static func pressActions(_ actions: [ActionType], tab: KeyboardTab.ExistentialTab, flickOnly: Bool) -> [ActionType] {
        // 数字は「11」のように続けて打つので、文字のタブだけで使う
        guard !flickOnly, tab == .flick_hira || tab == .flick_abc,
              actions.count == 1, case let .input(text, simplyInsert: false) = actions[0],
              let cycle = cycles[text] else {
            return actions
        }
        return [.multiTapInput(cycle)]
    }

    public enum Step: Equatable, Sendable {
        /// 新しく入力する文字
        case insert(String)
        /// 直前の1文字と置き換える文字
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

    /// 続けて押せば文字が送られる状態かどうか
    public func isActive(textChangedCount: Int, now: Date = Date()) -> Bool {
        guard let pending else { return false }
        return pending.textChangedCount == textChangedCount && (0...Self.interval).contains(now.timeIntervalSince(pending.date))
    }

    /// キーを1度押したときに行う操作を返す。操作のあとに`didApply`を呼ぶ。
    /// - Parameters:
    ///   - isUppercase: 大文字で入力する状態かどうか。大文字から始めて小文字へ送る。
    ///   - canReplace: 直前の文字が、カーソルの前に未確定のまま残っているかどうか。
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

    /// 自分の入力で変わった分を、外部の変更と区別する
    public mutating func didApply(textChangedCount: Int) {
        self.pending?.textChangedCount = textChangedCount
    }

    /// 文字を送る以外の操作を行う前に呼ぶ。続けて押している途中の状態を終える。
    /// - Returns: 文字を決めるだけで、操作を行わないなら`true`
    public mutating func finish(before actions: [ActionType], textChangedCount: Int, now: Date = Date()) -> Bool {
        // 検索欄の文字が変わるたびに自動で行われるもので、キーの操作ではない
        if actions.count == 1, case .setSearchQuery = actions[0] {
            return false
        }
        let isActive = self.isActive(textChangedCount: textChangedCount, now: now)
        self.reset()
        // 「→」キーは、カーソルを動かさずに文字を決める。同じ行の文字を続けて打てる
        return isActive && actions == [.moveCursor(1)]
    }

    public mutating func reset() {
        self.pending = nil
    }
}
