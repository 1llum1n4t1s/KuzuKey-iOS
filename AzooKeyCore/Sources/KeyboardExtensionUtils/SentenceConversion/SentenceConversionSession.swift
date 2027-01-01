import Foundation
import os
import SwiftUtils

/// 文の変換を、キーの入力を止めずに裏で行う。
///
/// 計算が終わるまでは、前の文に新しく打った仮名を足したものを返す。続きを打つと、前の計算は切り上げる。
@MainActor public final class SentenceConversionSession {
    /// モデルを使えないときは nil を返す
    typealias Convert = @Sendable (_ reading: String, _ leftContext: String, _ budget: Duration, _ isCancelled: @escaping @Sendable () -> Bool) async -> SentenceConverter.Conversion?

    private struct Running {
        var reading: String
        var isCancelled: OSAllocatedUnfairLock<Bool>
        var task: Task<Void, Never>
    }

    /// 1回目ですぐに出し、調べ残した差し替えがあれば、2回目で出し直す
    private static let budgets: [Duration] = [.milliseconds(60), .milliseconds(400)]

    private let convert: Convert
    private var leftContext = ""
    /// 読みごとの、左側の文章が同じ間の結果
    private var conversions: [String: SentenceConverter.Conversion] = [:]
    private var running: Running?
    public private(set) var isUnavailable = false
    /// 今の読みの結果がまだ無く、仮の文を返しているかどうか
    public var isProvisional: Bool {
        guard let running else {
            return false
        }
        return self.conversions[running.reading] == nil
    }
    /// 裏の計算で結果が変わったときと、モデルを使えないと分かったときに呼ぶ
    public var onUpdate: (() -> Void)?

    init(convert: @escaping Convert) {
        self.convert = convert
    }

    public convenience init(modelURL: URL) {
        let converter = BackgroundSentenceConverter(modelURL: modelURL)
        self.init { await converter.convert(reading: $0, leftContext: $1, budget: $2, isCancelled: $3) }
    }

    /// 今ある結果を返し、足りなければ裏で計算を始める
    /// - Parameters:
    ///   - reading: カタカナの読み
    public func sentences(reading: String, leftContext: String) -> [String] {
        if leftContext != self.leftContext {
            self.changeContext(to: leftContext, reading: reading)
        }
        let known = self.conversions[reading]
        if known?.isComplete != true, self.running?.reading != reading, !self.isUnavailable {
            self.start(reading: reading)
        } else if let running, running.reading != reading {
            self.stopRunning()
        }
        if let known, known.isComplete || !known.sentences.isEmpty {
            return known.sentences
        }
        // 前の文に、新しく打った仮名を足す
        guard let base = self.conversions.filter({ reading.hasPrefix($0.key) && !$0.value.sentences.isEmpty }).max(by: { $0.key.count < $1.key.count }) else {
            return []
        }
        return [base.value.sentences[0] + String(reading.dropFirst(base.key.count)).toHiragana()]
    }

    /// 入力が終わったときに、計算を止めて結果を捨てる
    public func reset() {
        self.stopRunning()
        self.conversions = [:]
    }

    /// 裏の計算が終わるまで待つ
    public func waitUntilFinished() async {
        while let running {
            await running.task.value
        }
    }

    /// 前の文節を確定すると、その分だけ左側の文章が伸びて読みが縮む。残りの部分は、計算が終わるまでの表示に使う
    private func changeContext(to leftContext: String, reading: String) {
        var carried: String?
        if leftContext.hasPrefix(self.leftContext) {
            let committed = leftContext.dropFirst(self.leftContext.count)
            carried = self.conversions.first { $0.key.hasSuffix(reading) && $0.value.sentences.first?.hasPrefix(committed) == true }
                .map { String($0.value.sentences[0].dropFirst(committed.count)) }
        }
        self.reset()
        self.leftContext = leftContext
        if let carried, !carried.isEmpty {
            self.conversions[reading] = .init(sentences: [carried], isComplete: false)
        }
    }

    private func stopRunning() {
        self.running?.isCancelled.withLock { $0 = true }
        self.running = nil
    }

    private func start(reading: String) {
        self.stopRunning()
        let isCancelled = OSAllocatedUnfairLock(initialState: false)
        let task = Task(priority: .userInitiated) { [weak self, convert, leftContext] in
            for budget in Self.budgets {
                let conversion = await convert(reading, leftContext, budget) { isCancelled.withLock { $0 } }
                let isStopped = isCancelled.withLock { $0 }
                self?.finish(conversion, reading: reading, leftContext: leftContext, isStopped: isStopped)
                if isStopped || conversion?.isComplete != false {
                    break
                }
            }
            if !isCancelled.withLock({ $0 }) {
                self?.running = nil
            }
        }
        self.running = Running(reading: reading, isCancelled: isCancelled, task: task)
    }

    private func finish(_ conversion: SentenceConverter.Conversion?, reading: String, leftContext: String, isStopped: Bool) {
        guard let conversion else {
            self.isUnavailable = true
            if !isStopped {
                self.onUpdate?()
            }
            return
        }
        guard leftContext == self.leftContext, conversion.isComplete || !conversion.sentences.isEmpty else {
            return
        }
        if isStopped {
            // 入力が先に進んでいても、次の結果が出るまでの表示に使える
            if self.running != nil, self.conversions[reading]?.isComplete != true {
                self.conversions[reading] = conversion
            }
            return
        }
        let previous = self.conversions.updateValue(conversion, forKey: reading)
        if previous?.sentences != conversion.sentences {
            self.onUpdate?()
        }
    }
}

/// 変換器を1つのスレッドからだけ使う。モデルの読み込みも裏で行う
private actor BackgroundSentenceConverter {
    private let modelURL: URL
    private lazy var converter = SentenceConverter(modelURL: self.modelURL)

    init(modelURL: URL) {
        self.modelURL = modelURL
    }

    func convert(reading: String, leftContext: String, budget: Duration, isCancelled: @Sendable () -> Bool) -> SentenceConverter.Conversion? {
        // 順番を待つ間に続きを打ったら、計算しない
        guard !isCancelled() else {
            return .init(sentences: [], isComplete: false)
        }
        return self.converter?.convert(reading: reading, leftContext: leftContext, budget: budget, isCancelled: isCancelled)
    }
}
