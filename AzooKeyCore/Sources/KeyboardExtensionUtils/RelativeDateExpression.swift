import Foundation
import KanaKanjiConverterModule
import SwiftUtils

public enum RelativeDateExpression {
    private static let days = [
        "おととい": -2, "いっさくじつ": -2,
        "きのう": -1, "さくじつ": -1,
        "きょう": 0, "ほんじつ": 0,
        "あした": 1, "あす": 1, "みょうにち": 1,
        "あさって": 2,
    ]
    private static let years = [
        "おととし": -2,
        "きょねん": -1, "さくねん": -1,
        "ことし": 0, "ほんねん": 0,
        "らいねん": 1,
        "さらいねん": 2,
    ]

    public static func texts(for reading: String, now: Date = Date(), timeZone: TimeZone = .current) -> [String] {
        let reading = completingLastN(reading)
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        if let offset = days[reading], let date = calendar.date(byAdding: .day, value: offset, to: now) {
            let parts = calendar.dateComponents([.year, .month, .day], from: date)
            guard let year = parts.year, let month = parts.month, let day = parts.day else {
                return []
            }
            return ["\(year)/\(month)/\(day)", "\(year)年\(month)月\(day)日"]
                + (reiwa(year).map { ["\($0)\(month)月\(day)日"] } ?? [])
        }
        if let offset = years[reading] {
            let year = calendar.component(.year, from: now) + offset
            return ["\(year)年"] + (reiwa(year).map { [$0] } ?? [])
        }
        if reading == "いま" {
            let parts = calendar.dateComponents([.hour, .minute], from: now)
            guard let hour = parts.hour, let minute = parts.minute else {
                return []
            }
            let clock = "\(hour):" + (minute < 10 ? "0" : "") + "\(minute)"
            return [clock, "\(hour)時\(minute)分", "\(hour < 12 ? "午前" : "午後")\(hour % 12)時\(minute)分"]
        }
        return []
    }

    public static func completingLastN(_ reading: String) -> String {
        reading.hasSuffix("n") ? reading.dropLast() + "ん" : reading
    }

    private static func reiwa(_ year: Int) -> String? {
        year >= 2020 ? "令和\(year - 2018)年" : nil
    }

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
                isLearningTarget: false
            )
        }
        var result = candidates
        result.insert(contentsOf: dates, at: min(2, result.endIndex))
        return result
    }
}
