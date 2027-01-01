import Foundation
import os
import SwiftUtils

@MainActor public final class SentenceConversionSession {
    typealias Convert = @Sendable (_ reading: String, _ leftContext: String, _ budget: Duration, _ isCancelled: @escaping @Sendable () -> Bool) async -> SentenceConverter.Conversion?

    private struct Running {
        var reading: String
        var isCancelled: OSAllocatedUnfairLock<Bool>
        var task: Task<Void, Never>
    }

    private static let budgets: [Duration] = [.milliseconds(60), .milliseconds(400)]

    private let convert: Convert
    private var leftContext = ""
    private var conversions: [String: SentenceConverter.Conversion] = [:]
    private var running: Running?
    public private(set) var isUnavailable = false
    public var isProvisional: Bool {
        guard let running else {
            return false
        }
        return self.conversions[running.reading] == nil
    }
    public var onUpdate: (() -> Void)?

    init(convert: @escaping Convert) {
        self.convert = convert
    }

    public convenience init(modelURL: URL) {
        let converter = BackgroundSentenceConverter(modelURL: modelURL)
        self.init { await converter.convert(reading: $0, leftContext: $1, budget: $2, isCancelled: $3) }
    }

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
        guard let base = self.conversions.filter({ reading.hasPrefix($0.key) && !$0.value.sentences.isEmpty }).max(by: { $0.key.count < $1.key.count }) else {
            return []
        }
        return [base.value.sentences[0] + String(reading.dropFirst(base.key.count)).toHiragana()]
    }

    public func reset() {
        self.stopRunning()
        self.conversions = [:]
    }

    public func waitUntilFinished() async {
        while let running {
            await running.task.value
        }
    }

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

private actor BackgroundSentenceConverter {
    private let modelURL: URL
    private lazy var converter = SentenceConverter(modelURL: self.modelURL)

    init(modelURL: URL) {
        self.modelURL = modelURL
    }

    func convert(reading: String, leftContext: String, budget: Duration, isCancelled: @Sendable () -> Bool) -> SentenceConverter.Conversion? {
        guard !isCancelled() else {
            return .init(sentences: [], isComplete: false)
        }
        return self.converter?.convert(reading: reading, leftContext: leftContext, budget: budget, isCancelled: isCancelled)
    }
}
