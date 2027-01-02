import KanaKanjiConverterModule

enum TypoVariants {
    private static let flickKeys: [[[Character?]]] = [
        [["あ", "い", "う", "え", "お"], ["か", "き", "く", "け", "こ"], ["さ", "し", "す", "せ", "そ"]],
        [["た", "ち", "つ", "て", "と"], ["な", "に", "ぬ", "ね", "の"], ["は", "ひ", "ふ", "へ", "ほ"]],
        [["ま", "み", "む", "め", "も"], ["や", nil, "ゆ", nil, "よ"], ["ら", "り", "る", "れ", "ろ"]],
        [[nil, nil, nil, nil, nil], ["わ", "を", "ん", "ー", nil], [nil, nil, nil, nil, nil]],
    ]

    private static let modifiedForms: [Character: [Character]] = [
        "あ": ["ぁ"], "い": ["ぃ"], "う": ["ぅ", "ゔ"], "え": ["ぇ"], "お": ["ぉ"],
        "か": ["が"], "き": ["ぎ"], "く": ["ぐ"], "け": ["げ"], "こ": ["ご"],
        "さ": ["ざ"], "し": ["じ"], "す": ["ず"], "せ": ["ぜ"], "そ": ["ぞ"],
        "た": ["だ"], "ち": ["ぢ"], "つ": ["っ", "づ"], "て": ["で"], "と": ["ど"],
        "は": ["ば", "ぱ"], "ひ": ["び", "ぴ"], "ふ": ["ぶ", "ぷ"], "へ": ["べ", "ぺ"], "ほ": ["ぼ", "ぽ"],
        "や": ["ゃ"], "ゆ": ["ゅ"], "よ": ["ょ"],
    ]

    private static let qwertyNeighbors: [Character: String] = [
        "q": "wa", "w": "qeas", "e": "wrsd", "r": "etdf", "t": "ryfg", "y": "tugh", "u": "yihj", "i": "uojk", "o": "ipkl", "p": "ol",
        "a": "qwsz", "s": "awedxz", "d": "serfcx", "f": "drtgvc", "g": "ftyhbv", "h": "gyujnb", "j": "huikmn", "k": "jiolm", "l": "kop",
        "z": "asx", "x": "zsdc", "c": "xdfv", "v": "cfgb", "b": "vghn", "n": "bhjm", "m": "njk", "-": "p",
    ]

    private static let flickSubstitutes = makeFlickSubstitutes()

    static func substitutes(for element: ComposingText.InputElement) -> [ComposingText.InputElement] {
        guard case let .character(character) = element.piece else {
            return []
        }
        let substitutes: [Character] = switch element.inputStyle {
        case .direct: self.flickSubstitutes[character] ?? []
        case .roman2kana: self.qwertyNeighbors[character].map(Array.init) ?? []
        case .mapped: []
        }
        return substitutes.map { .init(piece: .character($0), inputStyle: element.inputStyle) }
    }

    private static func makeFlickSubstitutes() -> [Character: [Character]] {
        var result: [Character: [Character]] = [:]
        for (row, keys) in self.flickKeys.enumerated() {
            for (column, key) in keys.enumerated() {
                for (direction, kana) in key.enumerated() {
                    guard let kana else {
                        continue
                    }
                    let neighbors = [(row - 1, column), (row + 1, column), (row, column - 1), (row, column + 1)].compactMap { row, column -> Character? in
                        guard self.flickKeys.indices.contains(row), keys.indices.contains(column) else {
                            return nil
                        }
                        return self.flickKeys[row][column][direction]
                    }
                    let intended = neighbors + key.compactMap { $0 }.filter { $0 != kana }
                    let forms = self.modifiedForms[kana] ?? []
                    result[kana] = forms.isEmpty ? intended.flatMap { [$0] + (self.modifiedForms[$0]?.prefix(1) ?? []) } : intended
                    for (index, form) in forms.enumerated() {
                        result[form] = intended.compactMap { base in
                            guard let forms = self.modifiedForms[base], forms.indices.contains(index) else {
                                return nil
                            }
                            return forms[index]
                        }
                    }
                }
            }
        }
        return result
    }
}
