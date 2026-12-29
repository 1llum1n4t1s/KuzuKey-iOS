import Foundation

/// 削除キーを左へ滑らせたときに、1段ごとに消す範囲。
public struct SlidingDeletionUnit: Equatable, Sendable {
    /// 画面に見せる文字列。ライブ変換をしているときは、変換した表記になる。
    public var displayText: String
    /// 実際に消す文字列。入力中は読み。
    public var source: String

    public init(displayText: String, source: String) {
        self.displayText = displayText
        self.source = source
    }

    /// 末尾から文節ごとに分ける。カーソルに近い順に並べる。
    /// - Parameters:
    ///   - limit: 一度に消せる文字数。本文の変更の通知は1文字ずつ記録と照らし合わせるので、記録に収まる数で区切る。
    public static func units(in text: String, limit: Int = 200) -> [Self] {
        var units: [Self] = []
        var rest = text
        var total = 0
        while !rest.isEmpty {
            let count = BunsetsuBoundary.trailingCount(in: rest)
            total += count
            // 1つ目が長すぎるときも、消せるようにする
            guard count > 0, total <= limit || units.isEmpty else {
                break
            }
            let unit = String(rest.suffix(count))
            units.append(.init(displayText: unit, source: unit))
            rest.removeLast(count)
        }
        return units
    }
}
