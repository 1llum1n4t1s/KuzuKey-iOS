import Foundation

// `@Test` を付け忘れたテストを見つける。付け忘れると、実行されないままビルドもテストも成功する。
//
// テストの型（`@Test` があるか、名前が Tests で終わる型）の直下にある、`private` でなく値を返さない関数を、テストの書き方とみなす。
// 補助の関数は `private` にする。字下げで入れ子を見分ける。
//
// 使い方: swift Tools/check-test-attributes.swift <フォルダー>...

struct Line {
    var number: Int
    var indent: Int
    var text: Substring
}

func isAttributed(_ index: Int, in lines: [Line]) -> Bool {
    let indent = lines[index].indent
    var attribute = lines[index].text.contains("@Test")
    for line in lines[..<index].reversed() where !attribute {
        if line.indent > indent || line.text.hasPrefix(")") || line.text.hasPrefix("]") || line.text.hasPrefix("//") {
            continue
        }
        guard line.indent == indent, line.text.hasPrefix("@") else {
            break
        }
        attribute = line.text.contains("@Test")
    }
    return attribute
}

func missingAttributes(in source: String) -> [Line] {
    let lines = source.split(separator: "\n", omittingEmptySubsequences: false).enumerated().compactMap { offset, line -> Line? in
        let text = line.drop { $0 == " " }
        return text.allSatisfy(\.isWhitespace) ? nil : Line(number: offset + 1, indent: line.count - text.count, text: text)
    }
    var parents: [Line] = []
    var functions: [(type: Int, index: Int)] = []
    var testTypes: Set<Int> = []
    for (index, line) in lines.enumerated() {
        while let parent = parents.last, parent.indent >= line.indent {
            parents.removeLast()
        }
        if let type = parents.last, let match = type.text.firstMatch(of: #/\b(?:struct|class|actor|enum|extension)\s+([\w.]+)/#) {
            if match.1.hasSuffix("Tests") || line.text.hasPrefix("@Test") {
                testTypes.insert(type.number)
            }
            if line.text.contains(#/\bfunc\s/#), !line.text.hasPrefix("//") {
                functions.append((type.number, index))
            }
        }
        if line.text.hasSuffix("{") || line.text.contains(#/^(?:[@\w]+\s+)*(?:struct|class|actor|enum|extension)\s/#) {
            parents.append(line)
        }
    }
    return functions.compactMap { type, index in
        let line = lines[index]
        guard testTypes.contains(type), !line.text.contains(#/\b(?:private|fileprivate)\b|->/#), !isAttributed(index, in: lines) else {
            return nil
        }
        return line
    }
}

var hasFailure = false
var testCount = 0
for folder in CommandLine.arguments.dropFirst() {
    guard let files = FileManager.default.enumerator(atPath: folder) else {
        fatalError("フォルダーを読めません: \(folder)")
    }
    for case let path as String in files where path.hasSuffix(".swift") {
        let source = try String(contentsOfFile: "\(folder)/\(path)", encoding: .utf8)
        testCount += source.matches(of: #/@Test\b/#).count
        for line in missingAttributes(in: source) {
            print("\(folder)/\(path):\(line.number): error: @Test がありません: \(line.text)")
            hasFailure = true
        }
    }
}
if testCount == 0 {
    print("error: テストが見つかりません")
}
exit(hasFailure || testCount == 0 ? 1 : 0)
