import SwiftUI

enum Kaomoji {
    struct Group {
        let category: KaomojiCategory
        let faces: [String]
    }

    private static let faces = Set(groups.flatMap(\.faces))

    static func contains(_ text: String) -> Bool {
        faces.contains(text)
    }

    static var groups: [Group] {
        [
            Group(category: .joy, faces: [
                "(^^)", "(^o^)", "(^_^)", "(*^^*)",
                "(^-^)v", "(´∀｀)", "(・∀・)", "(≧▽≦)",
                "(*´▽｀*)", "(๑>◡<๑)", "( ´ ▽ ｀ )", "(⌒▽⌒)",
                "＼(^o^)／", "ヽ(´▽｀)ノ", "٩(ˊᗜˋ*)و", "(*´꒳｀*)",
                "(´ω｀)", "(⁎˃ᴗ˂⁎)", "( ˘ω˘ )", "(￣▽￣)",
            ]),
            Group(category: .love, faces: [
                "(♡´▽｀♡)", "(*´ω｀*)", "(´ε｀ )", "(〃ω〃)",
                "(*/ω＼*)", "(⁄ ⁄•⁄ω⁄•⁄ ⁄)", "(〃▽〃)", "(*´３｀*)",
                "(づ￣ ³￣)づ", "(っ´▽｀)っ", "(´∩｡• ᵕ •｡∩｀)", "♡(ӦｖӦ｡)",
            ]),
            Group(category: .greeting, faces: [
                "(^^)/", "(^_^)/~", "ヾ(･ω･*)", "(´・ω・)ノ",
                "( ´ ▽ ｀ )ﾉ", "(｀・ω・´)ゞ", "(^人^)", "(-人-)",
                "m(_ _)m", "<(_ _)>", "(*_ _)人", "_(._.)_",
                "(｡•ㅅ•｡)♡", "(｡-ω-)zzz", "(-_-)zzz", "( ˘ω˘ )ｽﾔｧ",
            ]),
            Group(category: .cheer, faces: [
                "(๑•̀ㅂ•́)و✧", "٩( 'ω' )و", "(ง •̀_•́)ง", "ᕦ(ò_óˇ)ᕤ",
                "(•̀ᴗ•́)و", "(`･ω･´)", "(｀・ω・´)", "(*•̀ᴗ•́*)و ̑̑",
                "d(^_^o)", "(๑•̀ω•́๑)", "b(~_^)", "＼( 'ω')／",
            ]),
            Group(category: .sad, faces: [
                "(T_T)", "(ToT)", "(;_;)", "(；ω；)",
                "(´；ω；｀)", "(´；д；`)", "(つд⊂)", "(/ _ ; )",
                "(´・ω・｀)", "(´･_･`)", "｡ﾟ(ﾟ´Д｀ﾟ)ﾟ｡", "(ノД`)･ﾟ･｡",
                "_| ￣|○", "orz", "(´-ω-｀)", "(´Д｀)",
            ]),
            Group(category: .angry, faces: [
                "(｀Д´)", "(#^ω^)", "(*｀へ´*)", "(｀ε´)",
                "(-_-#)", "ヽ(｀Д´)ﾉ", "(╬ Ò﹏Ó)", "(¬_¬)",
                "(・ε・)", "(ーー;)", "(๑˘・з・˘)", "(╯°□°)╯︵ ┻━┻",
            ]),
            Group(category: .surprised, faces: [
                "(゜o゜)", "(ﾟДﾟ)", "Σ(ﾟДﾟ)", "Σ(・□・；)",
                "(°_°)", "(⊙_⊙)", "(°ロ°)", "(・・?)",
                "(？_？)", "(^_^;)", "(^◇^;)", "(；´Д｀)",
                "(; ･`д･´)", "(・_・;)", "(~_~;)", "┐(´д｀)┌",
                "¯\\_(ツ)_/¯", "(´・_・｀)", "(*_*)", "(@_@)",
            ]),
            Group(category: .moving, faces: [
                "(・ω・)", "( ･ω･)", "|ω・)", "|д･)",
                "(¬‿¬)", "( ͡° ͜ʖ ͡°)", "(ﾟ∀ﾟ)", "( ﾟдﾟ)",
                "φ(..)", "φ(･ω･｀)", "(´-`).｡oO", "旦~(´ω｀*)",
                "( ^_^)o旦~", "ε=ε=┌(;･∀･)┘", "≡≡≡ヘ(*･∀･)ﾉ", "└(^o^)┘",
            ]),
            Group(category: .animal, faces: [
                "(=^・^=)", "(=^x^=)", "ฅ^•ﻌ•^ฅ", "ฅ(´ω`ฅ)",
                "U^ｪ^U", "▼・ᴥ・▼", "ʕ•ᴥ•ʔ", "ʕ•̫͡•ʔ",
                "(´(ｪ)｀)", "(・(ｪ)・)", "／(･ × ･)＼", "(・×・)",
                "U・x・U", "(・Θ・)", "＞゜))))彡", "くコ:彡",
            ]),
        ]
    }
}

enum KaomojiCategory: SymbolPaletteCategory {
    static var initial: Self { .joy }
    static var emptyHistoryMessage: LocalizedStringKey { "使った顔文字がここに並びます" }
    static var usesWideButtons: Bool { true }

    static func isInHistory(_ symbol: String) -> Bool {
        Kaomoji.contains(symbol)
    }

    case recent
    case joy
    case love
    case greeting
    case cheer
    case sad
    case angry
    case surprised
    case moving
    case animal

    var title: LocalizedStringKey {
        switch self {
        case .recent: "履歴"
        case .joy: "うれしい・楽しい"
        case .love: "大好き・照れる"
        case .greeting: "あいさつ・お礼・おわび"
        case .cheer: "応援・やる気"
        case .sad: "悲しい・つらい"
        case .angry: "怒る・すねる"
        case .surprised: "驚く・困る"
        case .moving: "見る・動く"
        case .animal: "動物"
        }
    }

    var label: TabBarItemLabel {
        switch self {
        case .recent: .image("clock")
        case .joy: .image("sun.max")
        case .love: .image("heart")
        case .greeting: .image("hand.wave")
        case .cheer: .image("flame")
        case .sad: .image("cloud.rain")
        case .angry: .image("bolt")
        case .surprised: .image("exclamationmark.questionmark")
        case .moving: .image("figure.walk")
        case .animal: .image("pawprint")
        }
    }

    var sections: [SymbolListSection] {
        Kaomoji.groups.filter { $0.category == self }.map {
            SymbolListSection(id: 0, symbols: $0.faces, isWide: true)
        }
    }
}
