import Foundation
import KeyboardExtensionUtils

/// 削除キーを左へ滑らせている間の状態。指を離すまでは、本文を変えない。
struct SlidingDeletion: Equatable {
    /// 消せる範囲。カーソルに近い順に並べる。
    var units: [SlidingDeletionUnit]
    /// 選択している文字列が範囲かどうか。このときは「全部」でも、選択した文字列だけが消える。
    var isSelection = false
    /// 指が進んだ段数
    var steps = 0 {
        didSet {
            self.hasAdvanced = self.hasAdvanced || self.steps > 0
        }
    }
    /// 上へ滑らせて、全部を消そうとしているかどうか
    var deletesAll = false {
        didSet {
            self.hasAdvanced = self.hasAdvanced || self.deletesAll
        }
    }
    /// 上へ折れた溝が重なる、バーの右端の幅
    var trailingInset: CGFloat = 0
    /// 一度でも範囲を選んだかどうか。押し続けただけなら、1文字の削除として扱う。
    private(set) var hasAdvanced = false

    /// 1段進めるのに要る指の動き
    static let stepWidth: CGFloat = 36
    /// この時間より短い操作は、勢いで何段も進まないように1段にとどめる
    static let flickDuration: TimeInterval = 0.2

    static func steps(offset: CGFloat, threshold: CGFloat, elapsed: TimeInterval) -> Int {
        guard offset >= threshold else {
            return 0
        }
        return elapsed < self.flickDuration ? 1 : 1 + Int((offset - threshold) / self.stepWidth)
    }

    /// 指を離すと消える範囲
    var selectedUnits: [SlidingDeletionUnit] {
        Array(self.units.prefix(self.deletesAll ? self.units.count : self.steps))
    }

    /// 指を離すと消える文字列
    var deletedText: String {
        Self.text(self.selectedUnits[...])
    }

    /// 消した後に残る文字列。見えている範囲だけを含む。
    var remainingText: String {
        Self.text(self.units.dropFirst(self.selectedUnits.count))
    }

    private static func text(_ units: ArraySlice<SlidingDeletionUnit>) -> String {
        units.reversed().map(\.displayText).joined()
    }
}
