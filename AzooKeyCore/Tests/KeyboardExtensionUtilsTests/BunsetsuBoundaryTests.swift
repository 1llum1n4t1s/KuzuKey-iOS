import KeyboardExtensionUtils
import XCTest

final class BunsetsuBoundaryTests: XCTestCase {
    private func deleting(_ text: String) -> String {
        String(text.dropLast(BunsetsuBoundary.trailingCount(in: text)))
    }

    func test_deletesOneBunsetsuWithItsParticlesAndPunctuation() {
        for (text, expected) in [
            ("今日は天気がいい", "今日は天気が"),
            ("今日は天気が", "今日は"),
            ("今日は", ""),
            ("東京に行きます。", "東京に"),
            ("学校から", ""),
            ("私の本を", "私の"),
            ("お茶", ""),
            ("2026年12月1日に", "2026年12月"),
            ("hello world", "hello "),
            ("hello ", ""),
        ] {
            XCTAssertEqual(deleting(text), expected, text)
        }
    }

    func test_stopsAtLineBreaksAndSymbols() {
        XCTAssertEqual(deleting("一行目\n二行目"), "一行目\n")
        XCTAssertEqual(deleting("一行目\n"), "一行目")
        XCTAssertEqual(deleting("今日は👨‍👩‍👧"), "今日は")
        XCTAssertEqual(deleting("今日は、"), "")
        XCTAssertEqual(deleting(""), "")
    }

    /// 繰り返すと必ず空になり、途中で止まらないこと
    func test_alwaysMakesProgress() {
        var text = "お茶を3杯、ｶﾞｷﾞ🇯🇵と〜〜\r\n　(笑) e\u{301}!!ー"
        while !text.isEmpty {
            let next = deleting(text)
            XCTAssertLessThan(next.count, text.count)
            text = next
        }
    }
}
