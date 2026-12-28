import KeyboardExtensionUtils
import Testing

struct BunsetsuBoundaryTests {
    private func deleting(_ text: String) -> String {
        String(text.dropLast(BunsetsuBoundary.trailingCount(in: text)))
    }

    @Test func deletesOneBunsetsuWithItsParticlesAndPunctuation() {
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
            #expect(deleting(text) == expected, Comment(rawValue: text))
        }
    }

    @Test func stopsAtLineBreaksAndSymbols() {
        #expect(deleting("一行目\n二行目") == "一行目\n")
        #expect(deleting("一行目\n") == "一行目")
        #expect(deleting("今日は👨‍👩‍👧") == "今日は")
        #expect(deleting("今日は、") == "")
        #expect(deleting("") == "")
    }

    /// 繰り返すと必ず空になり、途中で止まらないこと
    @Test func alwaysMakesProgress() {
        var text = "お茶を3杯、ｶﾞｷﾞ🇯🇵と〜〜\r\n　(笑) e\u{301}!!ー"
        while !text.isEmpty {
            let next = deleting(text)
            #expect(next.count < text.count)
            text = next
        }
    }
}
