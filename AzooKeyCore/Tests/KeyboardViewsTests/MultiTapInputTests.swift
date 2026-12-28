import CustardKit
import Foundation
@testable import KeyboardViews
import Testing

struct MultiTapInputTests {
    private let start = Date(timeIntervalSinceReferenceDate: 0)

    private func key(_ text: String, tab: KeyboardTab.ExistentialTab = .flick_hira) throws -> [String] {
        let actions = MultiTapInput.pressActions([.input(text)], tab: tab, flickOnly: false)
        guard case let .multiTapInput(characters)? = actions.first else {
            Issue.record("\(text) は文字を送るキーではない")
            return []
        }
        return characters
    }

    /// 1打ごとに入力が反映されたものとして、表示される文字列を作る
    private func type(_ keys: [[String]], isUppercase: Bool = false, interval: TimeInterval = 0.2) -> String {
        var input = MultiTapInput()
        var text = ""
        for (count, key) in keys.enumerated() {
            let step = input.advance(key, isUppercase: isUppercase, textChangedCount: count, now: start.addingTimeInterval(Double(count) * interval)) { text.hasSuffix($0) }
            switch step {
            case let .insert(new): text += new
            case let .replace(new): text = text.dropLast() + new
            }
            input.didApply(textChangedCount: count + 1)
        }
        return text
    }

    @Test func onlyLetterKeysOfTheTextTabsAreReplaced() {
        for (tab, flickOnly) in [(KeyboardTab.ExistentialTab.flick_hira, true), (.flick_numbersymbols, false), (.qwerty_hira, false)] {
            #expect(MultiTapInput.pressActions([.input("あ")], tab: tab, flickOnly: flickOnly) == [.input("あ")])
        }
        #expect(MultiTapInput.pressActions([.moveCursor(1)], tab: .flick_hira, flickOnly: false) == [.moveCursor(1)])
        #expect(
            MultiTapInput.pressActions([.input("た")], tab: .flick_hira, flickOnly: false) == [.multiTapInput(["た", "ち", "つ", "て", "と", "っ"])]
        )
    }

    /// フリックの文字のキーが、どれも文字を送れること
    @Test func everyLetterKeyOfTheFlickLayoutsHasACycle() throws {
        for (custard, tab) in [(Custard.flickJapanese, KeyboardTab.ExistentialTab.flick_hira), (.flickEnglish, .flick_abc)] {
            var count = 0
            for case let .custom(key) in custard.interface.keys.values {
                guard case let .input(text)? = key.press_actions.first, !key.variations.isEmpty, text != " " else { continue }
                let actions = MultiTapInput.pressActions([.input(text)], tab: tab, flickOnly: false)
                #expect(actions != [.input(text)], Comment(rawValue: text))
                count += 1
            }
            #expect(count >= 10)
        }
        try #expect(key("、") == ["、", "。", "？", "！"])
    }

    @Test func repeatedTapsCycleAndWrapAround() throws {
        let ka = try key("か")
        #expect(type([ka, ka, ka]) == "く")
        #expect(type(Array(repeating: ka, count: 6)) == "か")
        #expect(type([ka, ka, try key("さ"), ka]) == "きさか")
    }

    @Test func slowTapsStartANewCharacter() throws {
        let a = try key("あ")
        #expect(type([a, a], interval: 1.5) == "ああ")
    }

    @Test func uppercaseStartsFromUppercase() throws {
        let a = try key("a", tab: .flick_abc)
        #expect(type([a, a], isUppercase: true) == "B")
        #expect(type([a, a, a, a], isUppercase: true) == "a")
        #expect(type([a, a, a, a]) == "A")
    }

    /// 1回だけのシフトは1打目で外れるので、2打目は小文字の状態で押される
    @Test func cycleKeepsUppercaseAfterShiftTurnsOff() throws {
        let a = try key("a", tab: .flick_abc)
        var input = MultiTapInput()
        #expect(input.advance(a, isUppercase: true, textChangedCount: 0, now: start) { _ in true } == .insert("A"))
        input.didApply(textChangedCount: 1)
        #expect(input.advance(a, isUppercase: false, textChangedCount: 1, now: start) { _ in true } == .replace("B"))
    }

    @Test func onlyKeyOperationsFinishTheCycle() throws {
        let a = try key("あ")
        var input = MultiTapInput()
        func tap() {
            _ = input.advance(a, isUppercase: false, textChangedCount: 0, now: start) { _ in true }
        }
        tap()
        // 検索欄では、1打ごとに検索が走る
        #expect(input.finish(before: [.setSearchQuery("あ", [])], textChangedCount: 0, now: start) == false)
        #expect(input.isActive(textChangedCount: 0, now: start))
        // 「→」は文字を決めるだけで、次はカーソルを動かす
        #expect(input.finish(before: [.moveCursor(1)], textChangedCount: 0, now: start) == true)
        #expect(input.finish(before: [.moveCursor(1)], textChangedCount: 0, now: start) == false)
        tap()
        #expect(input.finish(before: [.delete(1)], textChangedCount: 0, now: start) == false)
        #expect(!input.isActive(textChangedCount: 0, now: start))
    }

    @Test func otherChangesEndTheCycle() throws {
        let a = try key("あ")
        var input = MultiTapInput()
        #expect(input.advance(a, isUppercase: false, textChangedCount: 0, now: start) { _ in true } == .insert("あ"))
        input.didApply(textChangedCount: 1)
        #expect(input.isActive(textChangedCount: 1, now: start))
        // 外部の変更で数が進んだとき
        #expect(!input.isActive(textChangedCount: 2, now: start))
        #expect(input.advance(a, isUppercase: false, textChangedCount: 2, now: start) { _ in true } == .insert("あ"))
        input.didApply(textChangedCount: 3)
        // 直前の文字が確定して残っていないとき
        #expect(input.advance(a, isUppercase: false, textChangedCount: 3, now: start) { _ in false } == .insert("あ"))
        input.didApply(textChangedCount: 4)
        input.reset()
        #expect(!input.isActive(textChangedCount: 4, now: start))
    }
}
