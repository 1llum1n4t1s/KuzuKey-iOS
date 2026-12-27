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

    func test_deleteKeyFlicksFollowTheSettingInEveryLayout() throws {
        @KeyboardSetting(.deleteKeyFlick) var deleteKeyFlick
        let previous = deleteKeyFlick
        defer {
            deleteKeyFlick = previous
        }
        for isEnabled in [true, false] {
            deleteKeyFlick = isEnabled
            for custard in [Custard.flickJapanese, .flickEnglish, .flickNumberSymbols, .qwertyJapanese, .qwertyEnglish, .qwertyJapaneseWithNumberRow, .qwertyEnglishWithNumberRow, .qwertyNumbers, .qwertySymbols] {
                let states = makeStates()
                let models = custard.interface.unifiedKeyModels(extension: AzooKeyKeyboardViewExtension.self)
                let key = try XCTUnwrap(models.first { $0.model.pressActions(variableStates: states) == [.delete(1)] })
                var flicks: [FlickDirection: [ActionType]] = [:]
                if case let .fourWay(variations) = key.model.variationSpace(variableStates: states) {
                    flicks = variations.mapValues(\.pressActions)
                }
                XCTAssertEqual(flicks, isEnabled ? [.left: [.deleteBunsetsu], .top: [.deleteAll]] : [:])
            }
        }
    }

    /// フリックガイドは最初はオフで、オンにすると文字を選ぶキーにだけ出ること
    func test_flickGuideAppearsOnlyOnCharacterKeysWhenEnabled() throws {
        XCTAssertFalse(ShowsFlickGuide.defaultValue)
        @KeyboardSetting(.showsFlickGuide) var showsFlickGuide
        let previous = showsFlickGuide
        defer {
            showsFlickGuide = previous
        }
        func label(_ custard: Custard, x: CGFloat, y: CGFloat) throws -> KeyLabelType {
            let models = custard.interface.unifiedKeyModels(extension: AzooKeyKeyboardViewExtension.self)
            let model = try XCTUnwrap(models.first { $0.position.x == x && $0.position.y == y }).model
            return model.label(width: 60, theme: AzooKeyKeyboardViewExtension.ThemeExtension.default, states: makeStates(), color: nil).labelType
        }
        showsFlickGuide = false
        XCTAssertEqual(try label(.flickJapanese, x: 1, y: 0), .text("あ"))
        XCTAssertEqual(try label(.flickEnglish, x: 2, y: 0), .text("ABC"))
        let delete = try label(.flickJapanese, x: 4, y: 0)
        let space = try label(.flickJapanese, x: 4, y: 1)
        let qwerty = try label(.qwertyJapanese, x: 0, y: 0)

        showsFlickGuide = true
        XCTAssertEqual(try label(.flickJapanese, x: 1, y: 0), .mainAndDirections("あ", .init(left: "い", top: "う", right: "え", bottom: "お")))
        XCTAssertEqual(try label(.flickJapanese, x: 3, y: 3), .mainAndDirections("、", .init(left: "。", top: "？", right: "！")))
        XCTAssertEqual(try label(.flickEnglish, x: 2, y: 0), .mainAndDirections("A", .init(left: "B", top: "C")))
        XCTAssertEqual(try label(.flickNumberSymbols, x: 1, y: 0), .mainAndDirections("1", .init(left: "☆", top: "♪", right: "→")))
        XCTAssertEqual(try label(.flickJapanese, x: 4, y: 0), delete)
        XCTAssertEqual(try label(.flickJapanese, x: 4, y: 1), space)
        XCTAssertEqual(try label(.qwertyJapanese, x: 0, y: 0), qwerty)
    }

    /// フリックの言語のキーは、未確定の文字がある間だけ「カナ」になること
    func test_flickLanguageKeyBecomesKatakanaKeyOnlyWhileComposing() throws {
        let position = CustardKeyPositionSpecifier.gridFit(.init(x: 0, y: 2))
        for custard in [Custard.flickJapanese, .flickEnglish, .flickNumberSymbols] {
            let states = makeStates()
            let idle = try actions(position, custard: custard, states: states)
            states.setEnterKeyState(.complete)
            XCTAssertEqual(try actions(position, custard: custard, states: states), [.completeCharacterForm([.katakana])])
            states.setEnterKeyState(.return)
            XCTAssertEqual(try actions(position, custard: custard, states: states), idle)
            XCTAssertNotEqual(idle, [.completeCharacterForm([.katakana])])
        }
        let states = makeStates()
        states.setEnterKeyState(.complete)
        XCTAssertEqual(try actions(.gridFit(.init(x: 0, y: 3)), custard: .qwertyJapanese, states: states), [.moveTab(.system(.user_english))])
    }

    /// 地球儀キーが要らない端末では、隣のキーが広がり、段にすき間も重なりも残らないこと
    func test_keyNextToTheGlobeFillsItsPlaceWhenItIsNotNeeded() throws {
        let original = SemiStaticStates.shared.needsInputModeSwitchKey
        defer {
            SemiStaticStates.shared.setNeedsInputModeSwitchKey(original)
        }
        for custard in [Custard.flickJapanese, .flickEnglish, .flickNumberSymbols, .qwertyJapanese, .qwertyEnglish, .qwertyJapaneseWithNumberRow, .qwertyEnglishWithNumberRow, .qwertyNumbers, .qwertySymbols] {
            let isFlick = custard.interface.keyStyle == .tenkeyStyle
            for needsGlobe in [true, false] {
                SemiStaticStates.shared.setNeedsInputModeSwitchKey(needsGlobe)
                let positions = custard.interface.unifiedKeyModels(extension: AzooKeyKeyboardViewExtension.self).map(\.position)
                XCTAssertEqual(positions.count, custard.interface.keys.count - (needsGlobe ? 0 : 1))
                let bottom = try XCTUnwrap(positions.map { $0.y + $0.height }.max())
                let row = positions.filter { $0.y + $0.height == bottom }.sorted { $0.x < $1.x }
                var end: CGFloat = 0
                for key in row {
                    XCTAssertEqual(key.x, end, accuracy: 0.001)
                    end = key.x + key.width
                }
                XCTAssertEqual(end, isFlick ? 5 : 10, accuracy: 0.001)
                if isFlick {
                    XCTAssertEqual(row.first?.height, needsGlobe ? 1 : 2)
                }
            }
        }
    }

    /// 小数の欄でも、必要な端末では地球儀キーを出し、要らない端末では「.」を1マスに広げること
    func test_decimalPadShowsTheGlobeOnlyWhenItIsNeeded() {
        let original = SemiStaticStates.shared.needsInputModeSwitchKey
        defer {
            SemiStaticStates.shared.setNeedsInputModeSwitchKey(original)
        }
        for needsGlobe in [true, false] {
            SemiStaticStates.shared.setNeedsInputModeSwitchKey(needsGlobe)
            let positions = Custard.decimalPad.interface.unifiedKeyModels(extension: AzooKeyKeyboardViewExtension.self).map(\.position)
            let row = positions.filter { $0.y == 3 }.sorted { $0.x < $1.x }
            XCTAssertEqual(row.map(\.x), needsGlobe ? [0, 0.5, 1, 2] : [0, 1, 2])
            XCTAssertEqual(row.map(\.width), needsGlobe ? [0.5, 0.5, 1, 1] : [1, 1, 1])
            XCTAssertTrue(positions.allSatisfy { $0.height == 1 })
        }
    }

    func test_consecutiveDeletionsAreUndoneTogether() {
        let states = makeStates()
        states.undoAction = .init(action: .input("晴れ", simplyInsert: true), textChangedCount: states.textChangedCount)
        XCTAssertEqual(states.undoAction(deletedText: "今日は", simplyInsert: true), .input("今日は晴れ", simplyInsert: true))
        states.textChangedCount += 1
        XCTAssertEqual(states.undoAction(deletedText: "今日は", simplyInsert: true), .input("今日は", simplyInsert: true))
    }

    func test_onlyEditingActionsInvalidateTheDeletionUndo() {
        for action in [ActionType.input("あ"), .multiTapInput(["あ"]), .delete(1), .changeCharacterType(.default), .moveCursor(-1), .enter, .paste] {
            XCTAssertTrue(action.invalidatesDeletionUndo)
        }
        for action in [ActionType.deleteBunsetsu, .deleteAll, .smoothDelete, .moveTab(.system(.user_japanese)), .setTabBar(.off)] {
            XCTAssertFalse(action.invalidatesDeletionUndo)
        }
    }

    func test_keysSwapBetweenLettersAndNumbers() throws {
        let japanese: [ActionType] = [.moveTab(.system(.user_japanese))]
        let english: [ActionType] = [.moveTab(.system(.user_english))]
        for (custard, language, number, numbers) in [
            (Custard.qwertyNumbers, CustardKeyPositionSpecifier.gridFit(.init(x: 0, y: 3)), CustardKeyPositionSpecifier.gridFit(.init(x: 1.15, y: 3)), [ActionType.moveTab(.system(.qwerty_numbers))]),
            (.qwertyJapanese, .gridFit(.init(x: 0, y: 3)), .gridFit(.init(x: 1.15, y: 3)), [.moveTab(.system(.qwerty_numbers))]),
            // フリックの配列からは、同じ並びのテンキーへ移る
            (.flickJapanese, .gridFit(.init(x: 0, y: 2)), .gridFit(.init(x: 0, y: 1)), [.moveTab(.system(.flick_numbersymbols))]),
            (.flickEnglish, .gridFit(.init(x: 0, y: 2)), .gridFit(.init(x: 0, y: 1)), [.moveTab(.system(.flick_numbersymbols))]),
            (.flickNumberSymbols, .gridFit(.init(x: 0, y: 2)), .gridFit(.init(x: 0, y: 1)), [.moveTab(.system(.flick_numbersymbols))]),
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
