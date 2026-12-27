import Foundation
import KanaKanjiConverterModule
import SwiftUtils

/// 「きょう」「ことし」などの読みから、その日付や年の候補を作る。
public enum RelativeDateExpression {
    private static let days = [
        "おととい": -2, "いっさくじつ": -2,
        "きのう": -1, "さくじつ": -1,
        "きょう": 0, "ほんじつ": 0,
        "あした": 1, "あす": 1, "みょうにち": 1,
        "あさって": 2, "みょうごにち": 2,
    ]
    private static let years = [
        "おととし": -2, "いっさくねん": -2,
        "きょねん": -1, "さくねん": -1,
        "ことし": 0, "ほんねん": 0,
        "らいねん": 1,
        "さらいねん": 2,
    ]

    /// 読みに合う日付や年。西暦、和暦の順。
    public static func texts(for reading: String, now: Date = Date(), timeZone: TimeZone = .current) -> [String] {
        let reading = completingLastN(reading)
        // 端末の暦の設定が和暦や仏暦でも、西暦で数える
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        if let offset = days[reading], let date = calendar.date(byAdding: .day, value: offset, to: now) {
            let parts = calendar.dateComponents([.year, .month, .day], from: date)
            guard let year = parts.year, let month = parts.month, let day = parts.day else {
                return []
            }
            let isReiwa = (year, month) >= (2019, 5)
            return ["\(year)/\(month)/\(day)", "\(year)年\(month)月\(day)日"]
                + (isReiwa ? ["\(reiwa(year))\(month)月\(day)日"] : [])
        }
        if let offset = years[reading] {
            let year = calendar.component(.year, from: now) + offset
            return ["\(year)年"] + (year >= 2019 ? [reiwa(year)] : [])
        }
        return []
    }

    /// ローマ字入力では、最後の「ん」が決まる前は「n」のまま残る
    private static func completingLastN(_ reading: String) -> String {
        reading.hasSuffix("n") ? reading.dropLast() + "ん" : reading
    }

    private static func reiwa(_ year: Int) -> String {
        year == 2019 ? "令和元年" : "令和\(year - 2018)年"
    }

    /// 普段の変換を妨げないように、日付の候補を先頭の3つの後に入れる。
    public static func inserting(into candidates: [Candidate], inputData: ComposingText, now: Date = Date()) -> [Candidate] {
        let reading = completingLastN(inputData.convertTarget)
        let existing = Set(candidates.map(\.text))
        let dates = texts(for: reading, now: now).filter { !existing.contains($0) }.map { text in
            Candidate(
                text: text,
                value: -15,
                composingCount: .inputCount(inputData.input.count),
                lastMid: MIDData.一般.mid,
                data: [DicdataElement(word: text, ruby: reading.toKatakana(), cid: CIDData.固有名詞.cid, mid: MIDData.一般.mid, value: -15)],
                // 覚えると、次の日に古い日付が出てしまう
                isLearningTarget: false
            )
        }
        var result = candidates
        result.insert(contentsOf: dates, at: min(3, result.endIndex))
        return result
    }
}
