import Foundation
import KanaKanjiConverterModule

public enum TemplateLiteralStorage {
    public static let dateDeltaRange = -1_000_000_000 ... 1_000_000_000

    public static let doubleRange = -1e300 ... 1e300

    public static func double(from text: String) -> Double? {
        Double(text).flatMap { doubleRange.contains($0) ? $0 : nil }
    }

    public static func sanitizing(_ template: String) -> String {
        sanitizingRandomDouble(clampingDateDelta(template))
    }

    public static func unescapingLegacyRandomStrings(_ template: String) -> String {
        repairingRandomStrings(replacingValue(in: template, ofRandomType: "string", unescaped))
    }

    public static func repairingRandomStrings(_ template: String) -> String {
        replacingValue(in: template, ofRandomType: "string") { value in
            var value = value
            while isEscapedRepeatedly(value) {
                value = unescaped(value)
            }
            return value
        }
    }

    private static func isEscapedRepeatedly(_ value: String) -> Bool {
        let parts = value.components(separatedBy: "\\").dropFirst()
        return !parts.isEmpty && parts.allSatisfy { part in
            part.first == "b" && part.dropFirst().first.map("bsd".contains) ?? false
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
        guard let random = literal as? RandomTemplateLiteral,
              case let .string(strings) = random.value else {
            return literal.export()
        }
        return "<random type=\"\(random.value.type.rawValue)\" value=\"\(escaped(strings.joined(separator: ",")))\">"
    }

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

    private static let tagExpression = "<date format=\".*?\" type=\".*?\" language=\".*?\" delta=\".*?\" deltaunit=\".*?\">|<random type=\".*?\" value=\".*?\">"

    public static func canExpand(_ text: String) -> Bool {
        guard text.contains("<") else {
            return true
        }
        var rest = text[...]
        while let range = rest.range(of: tagExpression, options: .regularExpression) {
            guard isValidTag(rest[range]) else {
                return false
            }
            rest = rest[range.upperBound...]
        }
        return true
    }

    private static func isValidTag(_ tag: Substring) -> Bool {
        let parts = tag.split(separator: " ")
        func value(_ key: String) -> String {
            let value = (parts.first { $0.hasPrefix(key + "=\"") } ?? "").dropFirst(key.count + 2).dropLast()
            return String(value.hasSuffix("\"") ? value.dropLast() : value)
        }
        if tag.hasPrefix("<date ") {
            return DateTemplateLiteral.CalendarType(rawValue: value("type")) != nil
                && DateTemplateLiteral.Language(rawValue: value("language")) != nil
                && !(Int(value("delta")) ?? 0).multipliedReportingOverflow(by: Int(value("deltaunit")) ?? 0).overflow
        }
        let bounds = unescaped(value("value")).split(separator: ",")
        switch RandomTemplateLiteral.ValueType(rawValue: value("type")) {
        case .string:
            return true
        case .int:
            return bounds.count >= 2 && (Int(bounds[0]) ?? 0) <= (Int(bounds[1]) ?? 0)
        case .double:
            guard bounds.count >= 2, let lower = double(from: String(bounds[0])), let upper = double(from: String(bounds[1])) else {
                return false
            }
            return lower <= upper
        case nil:
            return false
        }
    }

    private static let escapeTable = [("\\", "\\b"), ("\0", "\\0"), ("\n", "\\n"), ("\t", "\\t"), (",", "\\c"), (" ", "\\s"), ("\"", "\\d")]

    private static func unescaped(_ string: String) -> String {
        escapeTable.reversed().reduce(string) { $0.replacingOccurrences(of: $1.1, with: $1.0) }
    }

    private static func escaped(_ string: String) -> String {
        escapeTable
            .reduce(string) { $0.replacingOccurrences(of: $1.0, with: $1.1) }
    }
}
