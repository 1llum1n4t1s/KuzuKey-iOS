import AzooKeyUtils
import CustardKit
import Foundation
@testable import KeyboardViews
import Testing

extension KeyboardSceneTests {
    /// 左下の二つのキーは、今の状態ではなく押した先を示す。
    @MainActor
    struct TabSwitchKeyTests {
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
            let item = try #require(models.first { $0.position.x == CGFloat(position.x) && $0.position.y == CGFloat(position.y) })
            return item.model.pressActions(variableStates: states)
        }

        @Test func deleteKeyFlicksFollowTheSettingInEveryLayout() throws {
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
                    let key = try #require(models.first { $0.model.pressActions(variableStates: states) == [.delete(1)] })
                    var flicks: [FlickDirection: [ActionType]] = [:]
                    if case let .fourWay(variations) = key.model.variationSpace(variableStates: states) {
                        flicks = variations.mapValues(\.pressActions)
                    }
                    #expect(flicks == (isEnabled ? [.left: [.deleteBunsetsu], .top: [.deleteAll]] : [:]))
                }
            }
        }

        /// リキッドグラスは最初はオフで、使えるiOSでだけ着せ替えのパネルに出ること
        @Test func liquidGlassToggleAppearsOnlyWhereSupported() throws {
            #expect(!LiquidGlass.defaultValue)
            let previous = LiquidGlass.value
            defer { LiquidGlass.value = previous }
            LiquidGlass.value = false
            let toggle = AzooKeySettingProvider.quickToggles.first { $0.section == .theme }
            #expect((toggle != nil) == LiquidGlass.isSupported)
            LiquidGlass.value = true
            #expect(AzooKeySettingProvider.usesLiquidGlass == LiquidGlass.isSupported)
        }

        /// ガラスにしても、確定キーだけは押している間も濃い色のままにすること
        @Test func onlyAccentKeysKeepTheirColorOnGlass() throws {
            for theme in [AzooKeyKeyboardViewExtension.ThemeExtension.native, AzooKeyKeyboardViewExtension.ThemeExtension.default] {
                let accent = try #require(theme.keyAccentColor)
                #expect(theme.keyGlassStyle(fill: accent, isPressed: false).isAccent)
                #expect(theme.keyGlassStyle(fill: UnifiedEnterKeyModel<AzooKeyKeyboardViewExtension>().backgroundStyleWhenPressed(theme: theme).color, isPressed: true).isAccent)
                for color in [theme.normalKeyFillColor, theme.specialKeyFillColor, theme.pushedKeyFillColor] {
                    #expect(!theme.keyGlassStyle(fill: color.color, isPressed: false).isAccent)
                }
            }
        }

        /// フリックガイドは最初はオフで、オンにすると文字を選ぶキーにだけ出ること
        @Test func flickGuideAppearsOnlyOnCharacterKeysWhenEnabled() throws {
            #expect(!ShowsFlickGuide.defaultValue)
            @KeyboardSetting(.showsFlickGuide) var showsFlickGuide
            let previous = showsFlickGuide
            defer {
                showsFlickGuide = previous
            }
            func label(_ custard: Custard, x: CGFloat, y: CGFloat) throws -> KeyLabelType {
                let models = custard.interface.unifiedKeyModels(extension: AzooKeyKeyboardViewExtension.self)
                let model = try #require(models.first { $0.position.x == x && $0.position.y == y }).model
                return model.label(width: 60, theme: AzooKeyKeyboardViewExtension.ThemeExtension.default, states: makeStates(), color: nil).labelType
            }
            showsFlickGuide = false
            try #expect(label(.flickJapanese, x: 1, y: 0) == .text("あ"))
            try #expect(label(.flickEnglish, x: 2, y: 0) == .text("ABC"))
            let delete = try label(.flickJapanese, x: 4, y: 0)
            let space = try label(.flickJapanese, x: 4, y: 1)
            let qwerty = try label(.qwertyJapanese, x: 0, y: 0)

            showsFlickGuide = true
            try #expect(label(.flickJapanese, x: 1, y: 0) == .mainAndDirections("あ", .init(left: "い", top: "う", right: "え", bottom: "お")))
            try #expect(label(.flickJapanese, x: 3, y: 3) == .mainAndDirections("、", .init(left: "。", top: "？", right: "！")))
            try #expect(label(.flickEnglish, x: 2, y: 0) == .mainAndDirections("A", .init(left: "B", top: "C")))
            try #expect(label(.flickNumberSymbols, x: 1, y: 0) == .mainAndDirections("1", .init(left: "☆", top: "♪", right: "→")))
            try #expect(label(.flickJapanese, x: 4, y: 0) == delete)
            try #expect(label(.flickJapanese, x: 4, y: 1) == space)
            try #expect(label(.qwertyJapanese, x: 0, y: 0) == qwerty)
        }

        /// フリックの言語のキーは、文字のタブで未確定の文字がある間だけ「カナ」になること
        @Test func flickLanguageKeyBecomesKatakanaKeyOnlyWhileComposing() throws {
            let position = CustardKeyPositionSpecifier.gridFit(.init(x: 0, y: 2))
            for (custard, tab) in [(Custard.flickJapanese, TabData.SystemTab.user_japanese), (.flickEnglish, .user_english)] {
                let states = makeStates()
                states.setTab(.system(tab))
                let idle = try actions(position, custard: custard, states: states)
                states.setEnterKeyState(.complete)
                try #expect(actions(position, custard: custard, states: states) == [.completeCharacterForm([.katakana])])
                states.setEnterKeyState(.return)
                try #expect(actions(position, custard: custard, states: states) == idle)
                #expect(idle != [.completeCharacterForm([.katakana])])
            }
            let numbers = makeStates()
            numbers.setTab(.system(.flick_numbersymbols))
            let idle = try actions(position, custard: .flickNumberSymbols, states: numbers)
            numbers.setEnterKeyState(.complete)
            try #expect(actions(position, custard: .flickNumberSymbols, states: numbers) == idle)
            #expect(idle != [.completeCharacterForm([.katakana])])
            let states = makeStates()
            states.setEnterKeyState(.complete)
            try #expect(actions(.gridFit(.init(x: 0, y: 3)), custard: .qwertyJapanese, states: states) == [.moveTab(.system(.user_english))])
        }

        /// 地球儀キーが要らない端末では、隣のキーが広がり、段にすき間も重なりも残らないこと
        @Test func keyNextToTheGlobeFillsItsPlaceWhenItIsNotNeeded() throws {
            let original = SemiStaticStates.shared.needsInputModeSwitchKey
            defer {
                SemiStaticStates.shared.setNeedsInputModeSwitchKey(original)
            }
            for custard in [Custard.flickJapanese, .flickEnglish, .flickNumberSymbols, .qwertyJapanese, .qwertyEnglish, .qwertyJapaneseWithNumberRow, .qwertyEnglishWithNumberRow, .qwertyNumbers, .qwertySymbols] {
                let isFlick = custard.interface.keyStyle == .tenkeyStyle
                for needsGlobe in [true, false] {
                    SemiStaticStates.shared.setNeedsInputModeSwitchKey(needsGlobe)
                    let positions = custard.interface.unifiedKeyModels(extension: AzooKeyKeyboardViewExtension.self).map(\.position)
                    #expect(positions.count == custard.interface.keys.count - (needsGlobe ? 0 : 1))
                    let bottom = try #require(positions.map { $0.y + $0.height }.max())
                    let row = positions.filter { $0.y + $0.height == bottom }.sorted { $0.x < $1.x }
                    var end: CGFloat = 0
                    for key in row {
                        #expect(abs(key.x - end) <= 0.001)
                        end = key.x + key.width
                    }
                    #expect(abs(end - (isFlick ? 5 : 10)) <= 0.001)
                    if isFlick {
                        #expect(row.first?.height == (needsGlobe ? 1 : 2))
                    }
                }
            }
        }

        /// 小数の欄でも、必要な端末では地球儀キーを出し、要らない端末では「.」を1マスに広げること
        @Test func decimalPadShowsTheGlobeOnlyWhenItIsNeeded() {
            let original = SemiStaticStates.shared.needsInputModeSwitchKey
            defer {
                SemiStaticStates.shared.setNeedsInputModeSwitchKey(original)
            }
            for needsGlobe in [true, false] {
                SemiStaticStates.shared.setNeedsInputModeSwitchKey(needsGlobe)
                let positions = Custard.decimalPad.interface.unifiedKeyModels(extension: AzooKeyKeyboardViewExtension.self).map(\.position)
                let row = positions.filter { $0.y == 3 }.sorted { $0.x < $1.x }
                #expect(row.map(\.x) == (needsGlobe ? [0, 0.5, 1, 2] : [0, 1, 2]))
                #expect(row.map(\.width) == (needsGlobe ? [0.5, 0.5, 1, 1] : [1, 1, 1]))
                #expect(positions.allSatisfy { $0.height == 1 })
            }
        }

        @Test func consecutiveDeletionsAreUndoneTogether() {
            let states = makeStates()
            states.undoAction = .init(action: .input("晴れ", simplyInsert: true), textChangedCount: states.textChangedCount)
            #expect(states.undoAction(deletedText: "今日は", simplyInsert: true) == .input("今日は晴れ", simplyInsert: true))
            states.textChangedCount += 1
            #expect(states.undoAction(deletedText: "今日は", simplyInsert: true) == .input("今日は", simplyInsert: true))
        }

        @Test func onlyEditingActionsInvalidateTheDeletionUndo() {
            for action in [ActionType.input("あ"), .multiTapInput(["あ"]), .delete(1), .changeCharacterType(.default), .moveCursor(-1), .enter, .paste] {
                #expect(action.invalidatesDeletionUndo)
            }
            for action in [ActionType.deleteBunsetsu, .deleteAll, .smoothDelete, .moveTab(.system(.user_japanese)), .setTabBar(.off)] {
                #expect(!action.invalidatesDeletionUndo)
            }
        }

        @Test func keysSwapBetweenLettersAndNumbers() throws {
            let japanese: [ActionType] = [.moveTab(.system(.user_japanese))]
            let english: [ActionType] = [.moveTab(.system(.user_english))]
            for (custard, language, number, numbers) in [
                (Custard.qwertyNumbers, CustardKeyPositionSpecifier.gridFit(.init(x: 0, y: 3)), CustardKeyPositionSpecifier.gridFit(.init(x: 1.15, y: 3)), [ActionType.moveTab(.system(.qwerty_numbers))]),
                (.qwertyJapanese, .gridFit(.init(x: 0, y: 3)), .gridFit(.init(x: 1.15, y: 3)), [.moveTab(.system(.qwerty_numbers))]),
                (.flickJapanese, .gridFit(.init(x: 0, y: 2)), .gridFit(.init(x: 0, y: 1)), [.moveTab(.system(.flick_numbersymbols))]),
                (.flickEnglish, .gridFit(.init(x: 0, y: 2)), .gridFit(.init(x: 0, y: 1)), [.moveTab(.system(.flick_numbersymbols))]),
                (.flickNumberSymbols, .gridFit(.init(x: 0, y: 2)), .gridFit(.init(x: 0, y: 1)), [.moveTab(.system(.flick_numbersymbols))]),
            ] {
                for (tab, other, own) in [(TabData.SystemTab.user_japanese, english, japanese), (.user_english, japanese, english)] {
                    let states = makeStates()
                    states.setTab(.system(tab))
                    try #expect(actions(language, custard: custard, states: states) == other)
                    try #expect(actions(number, custard: custard, states: states) == numbers)
                    for numberTab in [TabData.SystemTab.qwerty_numbers, .qwerty_symbols, .flick_numbersymbols] {
                        states.setTab(.system(numberTab))
                        try #expect(actions(language, custard: custard, states: states) == other)
                        try #expect(actions(number, custard: custard, states: states) == own)
                    }
                }
            }
        }
    }
}
