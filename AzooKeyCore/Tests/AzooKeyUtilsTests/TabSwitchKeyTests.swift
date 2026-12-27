import AzooKeyUtils
import CustardKit
@testable import KeyboardViews
import XCTest

/// 左下の二つのキーは、今の状態ではなく押した先を示す。
@MainActor
final class TabSwitchKeyTests: XCTestCase {
    private func makeStates() -> VariableStates {
        VariableStates(
            interfaceWidth: 390,
            orientation: .vertical,
            clipboardHistoryManagerConfig: ClipboardHistoryManagerConfig(),
            tabManagerConfig: TabManagerConfig(),
            userDefaults: UserDefaults(suiteName: "TabSwitchKeyTests.\(UUID().uuidString)")!,
            layoutIdiom: .phone
        )
    }

    private func actions(_ key: CustardKeyPositionSpecifier, custard: Custard, states: VariableStates) throws -> [ActionType] {
        guard case let .gridFit(position) = key else {
            return []
        }
        let models = custard.interface.unifiedKeyModels(extension: AzooKeyKeyboardViewExtension.self)
        let item = try XCTUnwrap(models.first { $0.position.x == CGFloat(position.x) && $0.position.y == CGFloat(position.y) })
        return item.model.pressActions(variableStates: states)
    }

    func test_keysSwapBetweenLettersAndNumbers() throws {
        let japanese: [ActionType] = [.moveTab(.system(.user_japanese))]
        let english: [ActionType] = [.moveTab(.system(.user_english))]
        let numbers: [ActionType] = [.moveTab(.system(.qwerty_numbers))]
        for (custard, language, number) in [
            (Custard.qwertyNumbers, CustardKeyPositionSpecifier.gridFit(.init(x: 0, y: 3)), CustardKeyPositionSpecifier.gridFit(.init(x: 1.15, y: 3))),
            (.flickNumberSymbols, .gridFit(.init(x: 0, y: 2)), .gridFit(.init(x: 0, y: 1))),
        ] {
            for (tab, other, own) in [(TabData.SystemTab.user_japanese, english, japanese), (.user_english, japanese, english)] {
                let states = makeStates()
                states.setTab(.system(tab))
                XCTAssertEqual(try actions(language, custard: custard, states: states), other)
                XCTAssertEqual(try actions(number, custard: custard, states: states), numbers)
                // 数字と記号のどのタブでも、直前の言語へは「123」と同じ場所のキーで戻る
                for numberTab in [TabData.SystemTab.qwerty_numbers, .qwerty_symbols, .flick_numbersymbols] {
                    states.setTab(.system(numberTab))
                    XCTAssertEqual(try actions(language, custard: custard, states: states), other)
                    XCTAssertEqual(try actions(number, custard: custard, states: states), own)
                }
            }
        }
    }
}
