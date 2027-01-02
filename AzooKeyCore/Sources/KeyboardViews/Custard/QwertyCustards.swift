import CustardKit

public extension Custard {
    static let qwertyJapanese = DefaultQwertyCustards.japanese
    static let qwertyEnglish = DefaultQwertyCustards.english
    static let qwertyJapaneseWithNumberRow = DefaultQwertyCustards.addingNumberRow(to: .qwertyJapanese)
    static let qwertyEnglishWithNumberRow = DefaultQwertyCustards.addingNumberRow(to: .qwertyEnglish)
    static let qwertyNumbers = DefaultQwertyCustards.numbers
    static let qwertySymbols = DefaultQwertyCustards.symbols
}

private enum DefaultQwertyCustards {
    private static let layout = CustardInterfaceLayout.gridFit(
        .init(rowCount: 10, columnCount: 4)
    )

    private static let firstRowLetters = zip(
        ["q", "w", "e", "r", "t", "y", "u", "i", "o", "p"],
        ["1", "2", "3", "4", "5", "6", "7", "8", "9", "0"]
    )

    private static let numberItems: [(input: String, variations: [String])] = [
        ("1", ["1", "１", "一", "①"]),
        ("2", ["2", "２", "二", "②"]),
        ("3", ["3", "３", "三", "③"]),
        ("4", ["4", "４", "四", "④"]),
        ("5", ["5", "５", "五", "⑤"]),
        ("6", ["6", "６", "六", "⑥"]),
        ("7", ["7", "７", "七", "⑦"]),
        ("8", ["8", "８", "八", "⑧"]),
        ("9", ["9", "９", "九", "⑨"]),
        ("0", ["0", "０", "〇", "⓪"]),
    ]

    /// 今ある段を1段ずつ下げて、一番上に数字の段を足す。
    static func addingNumberRow(to custard: Custard) -> Custard {
        var keys: [CustardKeyPositionSpecifier: CustardInterfaceKey] = [:]
        for case let (.gridFit(position), key) in custard.interface.keys {
            keys[.gridFit(.init(x: position.x, y: position.y + 1, width: position.width, height: position.height))] = key
        }
        addRow(to: &keys, y: 0, startX: 0, items: numberItems)
        // 数字の段と重なるので、文字キーの上フリックの数字は外す
        for (index, (letter, _)) in firstRowLetters.enumerated() {
            keys[position(Double(index), 1)] = letterKey(letter, symbol: nil)
        }
        var custard = custard
        custard.interface.keyLayout = .gridFit(.init(rowCount: 10, columnCount: 5))
        custard.interface.keys = keys
        return custard
    }

    static var japanese: Custard {
        var keys: [CustardKeyPositionSpecifier: CustardInterfaceKey] = [:]
        addLetters(to: &keys, y: 0, startX: 0, letters: firstRowLetters)
        addLetters(to: &keys, y: 1, startX: 0, letters: zip(
            ["a", "s", "d", "f", "g", "h", "j", "k", "l"],
            ["@", "#", "%", "*", "「", "」", "。", "！", "？"]
        ))
        keys[position(9, 1)] = inputKey(
            "ー",
            variations: ["ー", "。", "、", "！", "？", "・"]
        )
        keys[position(0, 2, width: 1.2)] = punctuationKey
        addLetters(to: &keys, y: 2, startX: 1.5, letters: zip(
            ["z", "x", "c", "v", "b", "n", "m"],
            ["/", "：", "〜", "（", "）", "・", "、"]
        ))
        keys[position(8.8, 2, width: 1.2)] = deleteKey
        addBottomRow(to: &keys)
        return custard(
            identifier: "japanese_qwerty",
            displayName: "日本語QWERTY",
            language: .ja_JP,
            inputStyle: .roman2kana,
            keys: keys
        )
    }

    static var english: Custard {
        var keys: [CustardKeyPositionSpecifier: CustardInterfaceKey] = [:]
        addLetters(to: &keys, y: 0, startX: 0, letters: firstRowLetters)
        addLetters(to: &keys, y: 1, startX: 0.5, letters: zip(
            ["a", "s", "d", "f", "g", "h", "j", "k", "l"],
            ["@", "#", "%", "*", "「", "」", ".", "!", "?"]
        ))
        keys[position(0, 2, width: 1.2)] = .system(.qwertyShift)
        addLetters(to: &keys, y: 2, startX: 1.5, letters: zip(
            ["z", "x", "c", "v", "b", "n", "m"],
            ["/", ":", "~", "(", ")", "_", "'"]
        ))
        keys[position(8.8, 2, width: 1.2)] = deleteKey
        addBottomRow(to: &keys)
        return custard(
            identifier: "english_qwerty",
            displayName: "英語QWERTY",
            language: .en_US,
            inputStyle: .direct,
            keys: keys
        )
    }

    static var numbers: Custard {
        var keys: [CustardKeyPositionSpecifier: CustardInterfaceKey] = [:]
        addRow(to: &keys, y: 0, startX: 0, items: numberItems)
        addRow(to: &keys, y: 1, startX: 0, items: [
            ("-", []),
            ("/", ["/", "\\"]),
            (":", [":", "：", ";", "；"]),
            ("@", ["@", "＠"]),
            ("(", []),
            (")", []),
            ("「", ["「", "『", "【", "（", "《"]),
            ("」", ["」", "』", "】", "）", "》"]),
            ("¥", ["¥", "￥", "$", "＄", "€", "₿", "£", "¤"]),
            ("&", ["&", "＆"]),
        ])
        keys[position(0, 2, width: 1.2)] = tabKey(
            label: .text("#+="),
            destination: .qwerty_symbols
        )
        addRow(to: &keys, y: 2, startX: 1.5, items: [
            (".", []),
            (",", []),
            ("。", []),
            ("、", []),
            ("?", ["?", "？"]),
            ("!", ["!", "！"]),
            ("'", ["'", "\"", "`"]),
        ])
        keys[position(8.8, 2, width: 1.2)] = deleteKey
        addBottomRow(to: &keys)
        return custard(
            identifier: "numbers_qwerty",
            displayName: "数字QWERTY",
            language: .none,
            inputStyle: .direct,
            keys: keys
        )
    }

    static var symbols: Custard {
        var keys: [CustardKeyPositionSpecifier: CustardInterfaceKey] = [:]
        addRow(to: &keys, y: 0, startX: 0, items: [
            ("[", ["［"]),
            ("]", ["］"]),
            ("{", ["｛"]),
            ("}", ["｝"]),
            ("#", ["＃"]),
            ("%", ["％"]),
            ("^", ["＾"]),
            ("*", ["＊"]),
            ("+", ["＋", "±"]),
            ("=", ["＝", "≡", "≒", "≠"]),
        ])
        addRow(to: &keys, y: 1, startX: 0, items: [
            ("_", []),
            ("\\", ["/", "\\"]),
            (";", [":", "：", ";", "；"]),
            ("|", ["｜"]),
            ("<", ["＜"]),
            (">", ["＞"]),
            ("\"", ["＂", "“", "”"]),
            ("'", ["`"]),
            ("$", ["＄"]),
            ("€", ["¥", "￥", "$", "＄", "€", "₿", "£", "¤"]),
        ])
        keys[position(0, 2, width: 1.2)] = tabKey(
            label: .systemImage("arrow.uturn.backward"),
            destination: .qwerty_numbers
        )
        addRow(to: &keys, y: 2, startX: 1.5, items: [
            (".", []),
            (",", []),
            ("。", []),
            ("、", []),
            ("?", ["？", "?"]),
            ("!", ["！", "!"]),
            ("・", ["・", "…"]),
        ])
        keys[position(8.8, 2, width: 1.2)] = deleteKey
        addBottomRow(to: &keys)
        return custard(
            identifier: "symbols_qwerty",
            displayName: "記号QWERTY",
            language: .none,
            inputStyle: .direct,
            keys: keys
        )
    }

    private static func custard(
        identifier: String,
        displayName: String,
        language: CustardLanguage,
        inputStyle: CustardInputStyle,
        keys: [CustardKeyPositionSpecifier: CustardInterfaceKey]
    ) -> Custard {
        Custard(
            identifier: identifier,
            language: language,
            input_style: inputStyle,
            metadata: .init(
                custard_version: .v1_2,
                display_name: displayName
            ),
            interface: .init(
                keyStyle: .pcStyle,
                keyLayout: layout,
                keys: keys
            )
        )
    }

    /// 文字と、上フリックで入力する記号の組を横に並べる。
    private static func addLetters(
        to keys: inout [CustardKeyPositionSpecifier: CustardInterfaceKey],
        y: Int,
        startX: Double,
        letters: Zip2Sequence<[String], [String]>
    ) {
        for (index, (letter, symbol)) in letters.enumerated() {
            keys[position(startX + Double(index), y)] = letterKey(letter, symbol: symbol)
        }
    }

    private static func addRow(
        to keys: inout [CustardKeyPositionSpecifier: CustardInterfaceKey],
        y: Int,
        startX: Double,
        items: [(input: String, variations: [String])]
    ) {
        for (index, item) in items.enumerated() {
            keys[position(startX + Double(index), y)] = inputKey(item.input, variations: item.variations)
        }
    }

    private static func addBottomRow(
        to keys: inout [CustardKeyPositionSpecifier: CustardInterfaceKey]
    ) {
        keys[position(0, 3, width: 1.25)] = .system(.layoutSwitch)
        keys[position(1.25, 3)] = .system(.languageSwitch)
        keys[position(2.25, 3)] = .system(.flickStar123Tab)
        keys[position(3.25, 3)] = .system(.inputModeSwitch)
        keys[position(4.25, 3, width: 3.25)] = .system(.qwertySpace)
        keys[position(7.5, 3, width: 2.5)] = .system(.enter)
    }

    private static func letterKey(_ letter: String, symbol: String?) -> CustardInterfaceKey {
        .custom(
            .init(
                design: .init(label: symbol.map { .mainAndDirections(letter, .init(top: $0)) } ?? .text(letter), color: .normal),
                press_actions: [.input(letter)],
                longpress_actions: .none,
                variations: symbol.map { symbol in
                    [
                        .init(
                            type: .flickVariation(.top),
                            key: .init(
                                design: .init(label: .text(symbol)),
                                press_actions: [.input(symbol)],
                                longpress_actions: .none
                            )
                        ),
                    ]
                } ?? [],
                shows_tap_bubble: true
            )
        )
    }

    /// 句読点のキー。画面の左端にあって左フリックの距離が取れないので、左以外の方向に割り当てる。
    private static var punctuationKey: CustardInterfaceKey {
        .custom(
            .init(
                design: .init(label: .text("、。?!"), color: .normal),
                press_actions: [.input("、")],
                longpress_actions: .none,
                variations: [(.top, "。"), (.right, "？"), (.bottom, "！")].map { (direction: FlickDirection, symbol: String) in
                    .init(
                        type: .flickVariation(direction),
                        key: .init(
                            design: .init(label: .text(symbol)),
                            press_actions: [.input(symbol)],
                            longpress_actions: .none
                        )
                    )
                },
                shows_tap_bubble: false
            )
        )
    }

    private static func inputKey(
        _ input: String,
        variations: [String]
    ) -> CustardInterfaceKey {
        .custom(
            .init(
                design: .init(label: .text(input), color: .normal),
                press_actions: [.input(input)],
                longpress_actions: .none,
                variations: variations.map { variation in
                    .init(
                        type: .longpressVariation,
                        key: .init(
                            design: .init(label: .text(variation)),
                            press_actions: [.input(variation)],
                            longpress_actions: .none
                        )
                    )
                },
                shows_tap_bubble: true
            )
        )
    }

    private static func tabKey(
        label: CustardKeyLabelStyle,
        destination: TabData.SystemTab
    ) -> CustardInterfaceKey {
        .custom(
            .init(
                design: .init(label: label, color: .special),
                press_actions: [.moveTab(.system(destination))],
                longpress_actions: .none,
                variations: [],
                shows_tap_bubble: false
            )
        )
    }

    private static var deleteKey: CustardInterfaceKey {
        .custom(
            .init(
                design: .init(
                    label: .systemImage("delete.left"),
                    color: .special
                ),
                press_actions: [.delete(1)],
                longpress_actions: .none,
                variations: [],
                shows_tap_bubble: false
            )
        )
    }

    private static func position(
        _ x: Double,
        _ y: Int,
        width: Double = 1
    ) -> CustardKeyPositionSpecifier {
        .gridFit(
            .init(
                x: x,
                y: Double(y),
                width: width
            )
        )
    }
}
