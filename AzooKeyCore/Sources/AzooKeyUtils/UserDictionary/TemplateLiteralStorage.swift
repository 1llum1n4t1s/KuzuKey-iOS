import Foundation
import KanaKanjiConverterModule

/// 時刻・ランダム変換の書式を保存する形にする処理
public enum TemplateLiteralStorage {
    /// 日時のズレの範囲。日の単位でも秒への換算が桁あふれしない大きさにする
    public static let dateDeltaRange = -1_000_000_000 ... 1_000_000_000

    /// 小数の範囲。乱数を作るとき、両端の差が無限大になると停止する
    public static let doubleRange = -1e300 ... 1e300

    /// 入力された小数。範囲外や数でない値は`nil`
    public static func double(from text: String) -> Double? {
        Double(text).flatMap { doubleRange.contains($0) ? $0 : nil }
    }

    /// 保存済みの書式を、変換器が停止しない値に直す
    public static func sanitizing(_ template: String) -> String {
        sanitizingRandomDouble(clampingDateDelta(template))
    }

    /// 以前の版が2回エスケープして保存した文字列の書式を、1回分だけ戻す
    public static func unescapingLegacyRandomStrings(_ template: String) -> String {
        replacingValue(in: template, ofRandomType: "string") { value in
            escapeTable.reversed().reduce(value) { $0.replacingOccurrences(of: $1.1, with: $1.0) }
        }
    }

    private static func sanitizingRandomDouble(_ template: String) -> String {
        replacingValue(in: template, ofRandomType: "double") { value in
            let bounds = value.replacingOccurrences(of: "\\c", with: ",").components(separatedBy: ",").map { Double($0) ?? .nan }
            if bounds.count == 2, bounds.allSatisfy(doubleRange.contains), bounds[0] <= bounds[1] {
                return value
            }
            let valid = (bounds + [0, 0]).prefix(2)
                .map { $0.isNaN ? 0 : min(max($0, doubleRange.lowerBound), doubleRange.upperBound) }
                .sorted()
            return "\(valid[0])\\c\(valid[1])"
        }
    }

    private static func replacingValue(in template: String, ofRandomType type: String, _ transform: (String) -> String) -> String {
        guard let start = template.range(of: "<random type=\"\(type)\" value=\""),
              let end = template[start.upperBound...].firstIndex(of: "\"") else {
            return template
        }
        return template.replacingCharacters(in: start.upperBound ..< end, with: transform(String(template[start.upperBound ..< end])))
    }

    public static func export(_ literal: any TemplateLiteralProtocol) -> String {
        // 変換器の`export()`は文字列の値を2回エスケープするが、読込みは1回しか戻さないので、ここでは1回だけにする
        guard let random = literal as? RandomTemplateLiteral,
              case let .string(strings) = random.value else {
            return literal.export()
        }
        return "<random type=\"\(random.value.type.rawValue)\" value=\"\(escaped(strings.joined(separator: ",")))\">"
    }

    /// 保存済みの日時の書式のズレが範囲外なら、範囲に収める。変換器はズレの換算で桁あふれすると停止する
    public static func clampingDateDelta(_ template: String) -> String {
        guard template.hasPrefix("<date "),
              let attribute = template.range(of: " delta=\""),
              let end = template[attribute.upperBound...].firstIndex(of: "\""),
              let delta = Int(template[attribute.upperBound ..< end]),
              !dateDeltaRange.contains(delta) else {
            return template
        }
        let clamped = min(max(delta, dateDeltaRange.lowerBound), dateDeltaRange.upperBound)
        return template.replacingCharacters(in: attribute.upperBound ..< end, with: "\(clamped)")
    }

    /// 変換器の`templateDataSpecificEscaped()`と同じ置換。外から呼べないので持つ
    private static let escapeTable = [("\\", "\\b"), ("\0", "\\0"), ("\n", "\\n"), ("\t", "\\t"), (",", "\\c"), (" ", "\\s"), ("\"", "\\d")]

    private static func escaped(_ string: String) -> String {
        escapeTable
            .reduce(string) { $0.replacingOccurrences(of: $1.0, with: $1.1) }
    }
}
