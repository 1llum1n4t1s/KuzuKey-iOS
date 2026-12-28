import CustardKit
@testable import KeyboardViews
import Testing

struct QwertyNumberRowTests {
    /// 数字の段を足しても、元のキーが欠けたり重なったりせず、1段ずつ下がること
    @Test func numberRowIsAddedAboveTheLetters() {
        for (original, custard) in [(Custard.qwertyJapanese, Custard.qwertyJapaneseWithNumberRow), (.qwertyEnglish, .qwertyEnglishWithNumberRow)] {
            #expect(custard.interface.keyLayout == .gridFit(.init(rowCount: 10, columnCount: 5)))
            #expect(custard.interface.keys.count == original.interface.keys.count + 10)
            for case let (.gridFit(position), key) in original.interface.keys {
                let lowered = GridFitPositionSpecifier(x: position.x, y: position.y + 1, width: position.width, height: position.height)
                if position.y == 0 {
                    // q〜pは数字の段と重なるので、上フリックの数字だけが無くなる
                    guard case let .custom(before) = key, case let .custom(after) = custard.interface.keys[.gridFit(lowered)],
                          case let .input(letter) = before.press_actions.first else {
                        Issue.record("\(position)")
                        return
                    }
                    #expect(after.press_actions == before.press_actions)
                    #expect(after.design.label == .text(letter))
                    #expect(!before.variations.isEmpty)
                    #expect(after.variations.isEmpty)
                } else {
                    #expect(custard.interface.keys[.gridFit(lowered)] == key)
                }
            }
            for (index, digit) in ["1", "2", "3", "4", "5", "6", "7", "8", "9", "0"].enumerated() {
                guard case let .custom(key) = custard.interface.keys[.gridFit(.init(x: Double(index), y: 0))] else {
                    Issue.record(Comment(rawValue: digit))
                    return
                }
                #expect(key.press_actions == [.input(digit)])
            }
        }
    }
}
