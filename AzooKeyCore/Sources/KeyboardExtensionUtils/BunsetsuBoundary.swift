import Foundation

/// 削除キーのフリックで消す、末尾の文節の範囲を決める。
/// 変換した文章の区切りは残っていないので、単語に分けてから、助詞や助動詞を前の単語につなげて文節とみなす。
public enum BunsetsuBoundary {
    /// 1文字のひらがなのほかに、前の単語につなげる語
    private static let functionalWords: Set<String> = [
        "から", "まで", "より", "だけ", "しか", "ばかり", "ほど", "くらい", "ぐらい", "など", "ので", "のに", "のは", "のが", "のを",
        "けど", "けれど", "ても", "でも", "ては", "では", "とは", "には", "にも", "とも", "たら", "なら", "ながら", "って", "かも", "かな", "よね",
        "です", "でし", "でした", "でしょう", "だろう", "だっ", "だった", "ます", "まし", "ました", "ませ", "ません", "ましょう",
        "ない", "なく", "なかっ", "なかった", "たい", "たく", "たかっ", "れる", "られ", "られる", "せる", "させ", "させる", "そう", "よう",
    ]

    /// 末尾の文節の文字数。文節に付いた句読点や空白も含める。改行は1つの文節として扱う。
    public static func trailingCount(in text: String) -> Int {
        guard let last = text.last else {
            return 0
        }
        if last.isNewline {
            return 1
        }
        // 長い文章でも、末尾の行だけを見れば足りる
        let line = String(text.suffix(100).reversed().prefix { !$0.isNewline }.reversed())
        let separatorCount = line.reversed().prefix { $0.isWhitespace || $0.isPunctuation }.count
        let core = String(line.dropLast(separatorCount))
        guard !core.isEmpty else {
            return separatorCount
        }
        let start = String.Index(utf16Offset: self.bunsetsuStart(in: core), in: core)
        return max(1, core[start...].count) + separatorCount
    }

    /// 末尾の文節が始まる、UTF-16での位置
    private static func bunsetsuStart(in text: String) -> Int {
        let string = text as NSString
        let tokens = self.wordRanges(in: text)
        guard let last = tokens.last else {
            return 0
        }
        // 絵文字や記号は単語にならないので、その並びだけを消す
        guard NSMaxRange(last) == string.length else {
            return NSMaxRange(last)
        }
        var index = tokens.count - 1
        func isAdjacent(_ index: Int) -> Bool {
            index > 0 && NSMaxRange(tokens[index - 1]) == tokens[index].location
        }
        while self.isFunctional(string.substring(with: tokens[index])), isAdjacent(index) {
            index -= 1
        }
        // 「二行目」「5時」の「目」「時」のような1文字の語は、前の語と合わせて1つの文節にする
        while isAdjacent(index) {
            let word = string.substring(with: tokens[index])
            let previous = string.substring(with: tokens[index - 1])
            guard word.count == 1, !self.isHiragana(word), Int(word) == nil, !("０" ... "９").contains(word),
                  previous.last.map({ !self.isHiragana(String($0)) }) == true else {
                break
            }
            index -= 1
        }
        if isAdjacent(index), ["お", "ご"].contains(string.substring(with: tokens[index - 1])) {
            index -= 1
        }
        return tokens[index].location
    }

    private static func wordRanges(in text: String) -> [NSRange] {
        let length = (text as NSString).length
        let tokenizer = CFStringTokenizerCreate(
            nil, text as CFString, CFRange(location: 0, length: length), kCFStringTokenizerUnitWord, Locale(identifier: "ja_JP") as CFLocale
        )
        var ranges: [NSRange] = []
        while !CFStringTokenizerAdvanceToNextToken(tokenizer).isEmpty {
            let range = CFStringTokenizerGetCurrentTokenRange(tokenizer)
            ranges.append(NSRange(location: range.location, length: range.length))
        }
        return ranges
    }

    private static func isFunctional(_ word: String) -> Bool {
        self.isHiragana(word) && (word.count == 1 || self.functionalWords.contains(word))
    }

    private static func isHiragana(_ word: String) -> Bool {
        word.unicodeScalars.allSatisfy { ("\u{3041}" ... "\u{309F}").contains($0) }
    }
}
