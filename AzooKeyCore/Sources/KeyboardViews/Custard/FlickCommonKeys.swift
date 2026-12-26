import CustardKit

extension CustardInterfaceCustomKey {
    /// カーソルを右へ動かすキー。左フリックで左へ動かし、長押しすると動かし続ける。
    static func flickMoveCursor() -> Self {
        .init(
            design: .init(label: .systemImage("arrow.right"), color: .special),
            press_actions: [.moveCursor(1)],
            longpress_actions: .init(repeat: [.moveCursor(1)]),
            variations: [
                .init(
                    type: .flickVariation(.left),
                    key: .init(
                        design: .init(label: .systemImage("arrow.left")),
                        press_actions: [.moveCursor(-1)],
                        longpress_actions: .init(repeat: [.moveCursor(-1)])
                    )
                ),
            ]
        )
    }

    /// 入力中の文字をカタカナで確定するキー。上フリックでは半角にする。
    static func flickKatakana() -> Self {
        .init(
            design: .init(label: .text("カナ"), color: .special),
            press_actions: [.completeCharacterForm([.katakana])],
            longpress_actions: .none,
            variations: [
                .init(
                    type: .flickVariation(.top),
                    key: .init(
                        design: .init(label: .text("ｶﾅ")),
                        press_actions: [.completeCharacterForm([.halfwidthKatakana])],
                        longpress_actions: .none
                    )
                ),
            ]
        )
    }
}
