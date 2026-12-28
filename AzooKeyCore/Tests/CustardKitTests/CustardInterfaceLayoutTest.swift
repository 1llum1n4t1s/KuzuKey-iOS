@testable import CustardKit
import Testing

struct CustardInterfaceLayoutTest {
    @Test func decode() {
        do {
            let target = """
            {
                "type": "grid_fit",
                "row_count": 5,
                "column_count": 4
            }
            """
            #expect(CustardInterfaceLayout.quickDecode(target: target) == .gridFit(.init(rowCount: 5, columnCount: 4)))
        }
        do {
            let target = """
            {
                "type": "grid_scroll",
                "direction": "vertical",
                "row_count": 8,
                "column_count": 4.9
            }
            """
            #expect(CustardInterfaceLayout.quickDecode(target: target) == .gridScroll(.init(direction: .vertical, rowCount: 8, columnCount: 4.9)))
        }
        do {
            let target = """
            {
                "type": "grid_fit",
                "direction": "vertical",
                "row_count": 4.2,
                "column_count": 3.1
            }
            """
            #expect(CustardInterfaceLayout.quickDecode(target: target) == .gridFit(.init(rowCount: 4, columnCount: 3)))
        }
    }

    @Test func encode() {
        do {
            let target = CustardInterfaceLayout.gridFit(.init(rowCount: 3, columnCount: 5))
            #expect(target.quickEncodeDecode() == target)
        }
        do {
            let target = CustardInterfaceLayout.gridScroll(.init(direction: .horizontal, rowCount: 3.1, columnCount: 2.9))
            #expect(target.quickEncodeDecode() == target)
        }
        do {
            let target = CustardInterfaceLayout.gridScroll(.init(direction: .vertical, rowCount: 10, columnCount: 1))
            #expect(target.quickEncodeDecode() == target)
        }
    }
}
