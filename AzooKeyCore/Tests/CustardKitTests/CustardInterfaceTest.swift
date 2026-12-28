@testable import CustardKit
import Foundation
import Testing

struct CustardInterfaceTest {
    @Test func decode() {
        do {
            let target = """
            {
            "key_layout": {
                "type": "grid_fit",
                "row_count": 3,
                "column_count": 2,
            },
            "key_style": "tenkey_style",
            "keys": [{
                "specifier_type": "grid_fit",
                "specifier": {
                    "x": 1,
                    "y": 0,
                    "width": 1,
                    "height": 1
                },
                "key_type": "custom",
                "key": {
                    "design": {"label":{"text": "超弩級"}, "color": "normal"},
                    "press_actions": [],
                    "longpress_actions": {
                        "start": [],
                        "repeat": []
                    },
                    "variations": []
                }
            }]}
            """
            #expect(
                CustardInterface.quickDecode(target: target) == .init(
                    keyStyle: .tenkeyStyle,
                    keyLayout: .gridFit(.init(rowCount: 3, columnCount: 2)),
                    keys: [
                        .gridFit(.init(x: 1, y: 0)): .custom(.init(design: .init(label: .text("超弩級"), color: .normal), press_actions: [], longpress_actions: .none, variations: []))
                    ]
                )
            )
        }
        do {
            let target = """
            {
            "key_layout": {
                "type": "grid_fit",
                "row_count": 10,
                "column_count": 4
            },
            "key_style": "pc_style",
            "keys": [{
                "specifier_type": "grid_fit",
                "specifier": {
                    "x": 1.5,
                    "y": 2,
                    "width": 1.4,
                    "height": 1
                },
                "key_type": "system",
                "key": {
                    "type": "qwerty_shift"
                }
            }]}
            """
            #expect(
                CustardInterface.quickDecode(target: target) == .init(
                    keyStyle: .pcStyle,
                    keyLayout: .gridFit(
                        .init(rowCount: 10, columnCount: 4)
                    ),
                    keys: [
                        .gridFit(
                            .init(x: 1.5, y: 2, width: 1.4)
                        ): .system(.qwertyShift),
                    ]
                )
            )
        }
        do {
            let target = """
            {"key_layout": {
                "type": "grid_scroll",
                "direction": "horizontal",
                "row_count": 7.5,
                "column_count": 3.3,
            },
            "key_style": "pc_style",
            "keys": [{
                "specifier_type": "grid_scroll",
                "specifier": {
                    "index": 1,
                },
                "key_type": "system",
                "key": {
                    "type": "change_keyboard",
                }
            }]}
            """
            #expect(
                CustardInterface.quickDecode(target: target) == .init(
                    keyStyle: .pcStyle,
                    keyLayout: .gridScroll(.init(direction: .horizontal, rowCount: 7.5, columnCount: 3.3)),
                    keys: [
                        .gridScroll(1): .system(.changeKeyboard)
                    ]
                )
            )
        }

    }

    @Test func testEncode() {
        do {
            let target = CustardInterface(
                keyStyle: .pcStyle,
                keyLayout: .gridScroll(
                    .init(
                        direction: .vertical,
                        rowCount: 3,
                        columnCount: 8
                    )
                ),
                keys: [
                    .gridScroll(0): .custom(.flickDelete()),
                    .gridScroll(1): .custom(.flickSpace()),
                ]
            )
            #expect(target.quickEncodeDecode() == target)
        }
        do {
            let target = CustardInterface(
                keyStyle: .pcStyle,
                keyLayout: .gridFit(
                    .init(rowCount: 10, columnCount: 4)
                ),
                keys: [
                    .gridFit(
                        .init(x: 2.8, y: 3, width: 4.4)
                    ): .custom(.flickSpace()),
                ]
            )
            #expect(target.quickEncodeDecode() == target)
        }
    }

    @Test func qwertySystemKeysRequirePCStyleGridFit() throws {
        let qwertyKeys: [CustardInterfaceSystemKey] = [
            .qwertyLanguageSwitch,
            .qwertyShift,
            .qwertyDynamicChange,
            .qwertySpace,
        ]

        for key in qwertyKeys {
            let valid = CustardInterface(
                keyStyle: .pcStyle,
                keyLayout: .gridFit(
                    .init(rowCount: 10, columnCount: 4)
                ),
                keys: [
                    .gridFit(.init(x: 0, y: 0)): .system(key),
                ]
            )
            #expect(throws: Never.self) { try valid.validate() }

            let invalidScroll = CustardInterface(
                keyStyle: .pcStyle,
                keyLayout: .gridScroll(
                    .init(
                        direction: .vertical,
                        rowCount: 4,
                        columnCount: 8
                    )
                ),
                keys: [
                    .gridScroll(0): .system(key),
                ]
            )
            #expect(throws: CustardInterfaceValidationError.qwertySystemKeyRequiresPCStyleGridFit) { try invalidScroll.validate() }
            #expect(throws: (any Error).self) { try JSONEncoder().encode(invalidScroll) }
        }

        let invalidTenkey = CustardInterface(
            keyStyle: .tenkeyStyle,
            keyLayout: .gridFit(.init(rowCount: 5, columnCount: 4)),
            keys: [
                .gridFit(.init(x: 0, y: 0)):
                    .system(.qwertyLanguageSwitch),
            ]
        )
        #expect(throws: (any Error).self) { try invalidTenkey.validate() }
    }

    @Test func decodeRejectsQwertySystemKeyInGridScroll() {
        let target = """
        {
          "key_layout": {
            "type": "grid_scroll",
            "direction": "vertical",
            "row_count": 4,
            "column_count": 8
          },
          "key_style": "pc_style",
          "keys": [{
            "specifier_type": "grid_scroll",
            "specifier": {"index": 0},
            "key_type": "system",
            "key": {"type": "qwerty_space"}
          }]
        }
        """

        #expect(CustardInterface.quickDecode(target: target) == nil)
    }
}
