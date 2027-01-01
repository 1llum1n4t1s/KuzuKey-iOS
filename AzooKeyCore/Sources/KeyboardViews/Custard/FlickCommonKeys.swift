import CustardKit

extension CustardInterfaceCustomKey {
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
}
