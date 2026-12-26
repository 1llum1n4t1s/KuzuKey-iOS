import Foundation
import KanaKanjiConverterModule
import SwiftUtils

/// 登録した単語を、辞書を作るためのタブ区切りの行にする
public enum UserDictionaryLineBuilder {
    public static func lines(for entry: UserDictionaryEntryCore) -> [String] {
        let ruby = removingSeparators(entry.ruby.toKatakana())
        let word = removingSeparators(entry.word)
        // 時刻・ランダム変換では活用しない
        let isVerb = entry.isVerb && !entry.isTemplateMode
        var lines: [String] = []
        if isVerb {
            let conjugations = JapaneseConjugationBuilder.conjugations(
                for: (word: word, ruby: ruby, cid: 772),
                includingStandardForm: true
            )
            lines = conjugations.map {
                line(ruby: $0.ruby, word: $0.word, cid: $0.cid)
            }
        }
        // 1行には1品詞しか書けないので、指定ごとに登録する
        var cids: [Int] = []
        if entry.isPersonName {
            cids.append(CIDData.人名一般.cid)
        }
        if entry.isPlaceName {
            cids.append(CIDData.地名一般.cid)
        }
        // 変換モード: 直接リテラル（<date …> / <random …> など）を埋め込む
        var exportedWord = word
        if entry.isTemplateMode {
            if let literal = entry.formatLiteral, !literal.isEmpty {
                exportedWord = removingSeparators(literal)
            }
            // 同じ書式を重ねると候補が重なりうるので、1件にする
            cids = Array(cids.prefix(1))
        }
        if cids.isEmpty && !isVerb {
            cids = [CIDData.固有名詞.cid]
        }
        lines += cids.map {
            line(ruby: ruby, word: exportedWord, cid: $0)
        }
        return lines
    }

    private static func line(ruby: String, word: String, cid: Int) -> String {
        "\(ruby)\t\(word)\t\(cid)\t\(cid)\t\(501)\t-5.0000"
    }

    /// タブと改行は辞書の区切りと重なり、含む単語が登録されないので、空白にする
    private static func removingSeparators(_ string: String) -> String {
        String(string.map { $0 == "\t" || $0.isNewline ? " " : $0 })
    }
}
