import Foundation
@testable import KeyboardExtensionUtils
import Testing

@MainActor
struct SentenceConversionSessionTests {
    /// 読みごとの結果を、`open`にするまで返さない変換
    private actor Model {
        private var results: [String: [SentenceConverter.Conversion]]
        private var waiting: [CheckedContinuation<Void, Never>] = []
        private var isOpen = false
        private(set) var requests: [String] = []

        init(_ results: [String: [SentenceConverter.Conversion]]) {
            self.results = results
        }

        func convert(_ reading: String) async -> SentenceConverter.Conversion? {
            self.requests.append(reading)
            if !self.isOpen {
                await withCheckedContinuation { self.waiting.append($0) }
            }
            guard var rest = self.results[reading], !rest.isEmpty else {
                return nil
            }
            let result = rest.removeFirst()
            self.results[reading] = rest
            return result
        }

        func open() {
            self.isOpen = true
            self.waiting.forEach { $0.resume() }
            self.waiting = []
        }
    }

    private func session(_ model: Model) -> SentenceConversionSession {
        SentenceConversionSession { reading, _, _, _ in await model.convert(reading) }
    }

    private func complete(_ sentence: String) -> SentenceConverter.Conversion {
        .init(sentences: [sentence], isComplete: true)
    }

    @Test func showsThePreviousSentenceUntilTheNextOneIsReady() async {
        let model = Model(["アツイ": [complete("暑い")], "アツイヒ": [complete("暑い日")]])
        await model.open()
        let session = session(model)
        var updates = 0
        session.onUpdate = { updates += 1 }

        #expect(session.sentences(reading: "アツイ", leftContext: "").isEmpty)
        await session.waitUntilFinished()
        #expect(updates == 1)
        #expect(session.sentences(reading: "アツイヒ", leftContext: "") == ["暑いひ"])
        #expect(session.isProvisional)
        await session.waitUntilFinished()
        #expect(!session.isProvisional)
        #expect(session.sentences(reading: "アツイヒ", leftContext: "") == ["暑い日"])
        // 消して戻ったときは、計算し直さない
        #expect(session.sentences(reading: "アツイ", leftContext: "") == ["暑い"])
        await session.waitUntilFinished()
        #expect(await model.requests == ["アツイ", "アツイヒ"])
        #expect(updates == 2)
    }

    @Test func doesNotReportAConversionThatTheInputHasPassed() async {
        let model = Model(["アツイ": [complete("暑い")], "アツイヒ": [complete("暑い日")]])
        let session = session(model)
        var updates = 0
        session.onUpdate = { updates += 1 }

        _ = session.sentences(reading: "アツイ", leftContext: "")
        _ = session.sentences(reading: "アツイヒ", leftContext: "")
        await model.open()
        await session.waitUntilFinished()
        #expect(updates == 1)
        #expect(session.sentences(reading: "アツイヒ", leftContext: "") == ["暑い日"])

        _ = session.sentences(reading: "ハナ", leftContext: "")
        session.reset()
        await session.waitUntilFinished()
        #expect(updates == 1)
    }

    @Test func refinesAConversionThatRanOutOfTime() async {
        let model = Model(["アツイヒ": [.init(sentences: ["厚い日"], isComplete: false), complete("暑い日")]])
        await model.open()
        let session = session(model)
        var shown: [[String]] = []
        session.onUpdate = { [unowned session] in shown.append(session.sentences(reading: "アツイヒ", leftContext: "")) }

        _ = session.sentences(reading: "アツイヒ", leftContext: "")
        await session.waitUntilFinished()
        #expect(shown == [["厚い日"], ["暑い日"]])
    }

    @Test func keepsTheRestOfTheSentenceAfterCommittingItsBeginning() async {
        let model = Model(["アツイオチャ": [complete("熱いお茶")], "オチャ": [complete("お茶")]])
        await model.open()
        let session = session(model)
        _ = session.sentences(reading: "アツイオチャ", leftContext: "今日は")
        await session.waitUntilFinished()
        #expect(session.sentences(reading: "オチャ", leftContext: "今日は熱い") == ["お茶"])
        await session.waitUntilFinished()
        // 関係のない場所へ移ったら、前の結果を使わない
        #expect(session.sentences(reading: "オチャ", leftContext: "明日は").isEmpty)
    }

    @Test func reportsThatTheModelIsUnavailable() async {
        let model = Model([:])
        await model.open()
        let session = session(model)
        var updates = 0
        session.onUpdate = { updates += 1 }
        _ = session.sentences(reading: "ハナ", leftContext: "")
        await session.waitUntilFinished()
        #expect(session.isUnavailable)
        #expect(updates == 1)
    }
}
