@testable import AzooKeyUtils
import CustardKit
import Foundation
@testable import KeyboardViews
import Testing

extension KeyboardSceneTests {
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

        private func actions(_ key: CustardKeyPositionSpecifier, custard: Custard, states: VariableStates, flick: FlickDirection? = nil) throws -> [ActionType] {
            guard case let .gridFit(position) = key else {
                return []
            }
            let models = custard.interface.unifiedKeyModels(extension: AzooKeyKeyboardViewExtension.self)
            let item = try #require(models.first { $0.position.x == CGFloat(position.x) && $0.position.y == CGFloat(position.y) })
            guard let flick else {
                return item.model.pressActions(variableStates: states)
            }
            guard case let .fourWay(variations) = item.model.variationSpace(variableStates: states) else {
                return []
            }
            return variations[flick]?.pressActions ?? []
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

        @Test func liquidGlassToggleAppearsOnlyWhereSupported() throws {
            #expect(LiquidGlass.defaultValue)
            let previous = LiquidGlass.value
            defer { LiquidGlass.value = previous }
            LiquidGlass.value = false
            let toggle = AzooKeySettingProvider.quickToggles.first { $0.section == .theme }
            #expect((toggle != nil) == LiquidGlass.isSupported)
            LiquidGlass.value = true
            #expect(AzooKeySettingProvider.usesLiquidGlass == LiquidGlass.isSupported)
        }

        @Test func slideCursorModeIsSwitchedFromTheKeyboard() throws {
            #expect(!UsesSlideCursorMode.defaultValue)
            let previous = UsesSlideCursorMode.value
            defer { UsesSlideCursorMode.value = previous }
            UsesSlideCursorMode.value = false
            let toggle = try #require(AzooKeySettingProvider.quickToggles.first { $0.id == UsesSlideCursorMode.key })
            #expect(!toggle.isOn)
            toggle.set(true)
            #expect(AzooKeySettingProvider.usesSlideCursorMode)
        }

        @Test func nextCandidateKeyIsSetPerInputStyle() throws {
            let keys = [UseFlickNextCandidateKey.key, UseQwertyNextCandidateKey.key, UseFlickNextCandidateKey.keyBeforeSplit]
            let previous = keys.map { SharedStore.settings.object(forKey: $0) as? Bool }
            func restore(_ values: [Bool?]) {
                for (key, value) in zip(keys, values) {
                    SharedStore.settings.shared.set(value, forKey: key)
                }
            }
            defer { restore(previous) }

            restore([nil, nil, nil])
            #expect(AzooKeySettingProvider.useFlickNextCandidateKey)
            #expect(!AzooKeySettingProvider.useQwertyNextCandidateKey)
            for value in [true, false] {
                restore([nil, nil, value])
                #expect(AzooKeySettingProvider.useFlickNextCandidateKey == value)
                #expect(AzooKeySettingProvider.useQwertyNextCandidateKey == value)
                UseQwertyNextCandidateKey.value = !value
                #expect(AzooKeySettingProvider.useFlickNextCandidateKey == value)
                #expect(AzooKeySettingProvider.useQwertyNextCandidateKey == !value)
            }
        }

        @Test func onlyAccentKeysKeepTheirColorOnGlass() throws {
            for theme in [AzooKeyKeyboardViewExtension.ThemeExtension.native, AzooKeyKeyboardViewExtension.ThemeExtension.default] + KuzuKeyTheme.allCases.map(\.theme) {
                let accent = try #require(theme.keyAccentColor)
                #expect(theme.keyGlassStyle(fill: accent, isPressed: false).isAccent)
                #expect(theme.keyGlassStyle(fill: UnifiedEnterKeyModel<AzooKeyKeyboardViewExtension>().backgroundStyleWhenPressed(theme: theme).color, isPressed: true).isAccent)
                for color in [theme.normalKeyFillColor, theme.specialKeyFillColor, theme.pushedKeyFillColor] {
                    #expect(!theme.keyGlassStyle(fill: color.color, isPressed: false).isAccent)
                }
            }
        }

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

        private func flick(_ panel: FlickPanel, _ panels: Set<FlickPanel> = Set(FlickPanel.allCases), needsGlobe: Bool = false) -> Custard {
            panel.custard(switchingBetween: panels, needsInputModeSwitchKey: needsGlobe)
        }

        private func position(y: Double, height: Double = 1) -> CustardKeyPositionSpecifier {
            .gridFit(.init(x: 0, y: y, width: 1, height: height))
        }

        @Test func flickLeftColumnSwitchesLayoutAndPanels() throws {
            let original = SemiStaticStates.shared.needsInputModeSwitchKey
            defer { SemiStaticStates.shared.setNeedsInputModeSwitchKey(original) }
            let katakana: [ActionType] = [.completeCharacterForm([.katakana])]
            let width: [ActionType] = [.completeCharacterForm([.switchedWidth])]
            let japanese: [ActionType] = [.moveTab(.system(.user_japanese))]
            let english: [ActionType] = [.moveTab(.system(.user_english))]
            let numbers: [ActionType] = [.moveTab(.system(.flick_numbersymbols))]
            for needsGlobe in [false, true] {
                SemiStaticStates.shared.setNeedsInputModeSwitchKey(needsGlobe)
                for (panel, tab, upper, next) in [
                    (FlickPanel.japanese, TabData.SystemTab.user_japanese, numbers, english),
                    (.english, .user_english, japanese, numbers),
                    (.numbers, .flick_numbersymbols, english, japanese),
                ] {
                    let states = makeStates()
                    states.setTab(.system(tab))
                    let custard = flick(panel, needsGlobe: needsGlobe)
                    let switchKey = CustardKeyPositionSpecifier.gridFit(.init(x: needsGlobe ? 0.4 : 0, y: 3))
                    for isComposing in [false, true] {
                        states.setEnterKeyState(isComposing ? .complete : .return)
                        try #expect(actions(position(y: 0), custard: custard, states: states) == (!isComposing ? [.setCursorBar(.toggle)] : panel == .japanese ? katakana : width))
                        try #expect(actions(position(y: 1, height: 2), custard: custard, states: states) == next)
                        try #expect(actions(position(y: 1, height: 2), custard: custard, states: states, flick: .top) == upper)
                        try #expect(actions(switchKey, custard: custard, states: states) == [.switchKeyboardLayout])
                    }
                }
            }
        }

        @Test func flickLeftColumnIsFilled() {
            for needsGlobe in [false, true] {
                for panels in [Set(FlickPanel.allCases), [.japanese, .english], [.japanese, .numbers], [.english, .numbers], [.japanese], [.english], [.numbers]] {
                    for panel in FlickPanel.allCases {
                        var column: [GridFitPositionSpecifier] = []
                        for case let .gridFit(position) in flick(panel, panels, needsGlobe: needsGlobe).interface.keys.keys where position.x < 1 {
                            column.append(position)
                        }
                        #expect(abs(column.reduce(0) { $0 + $1.width * $1.height } - 4) < 0.001)
                    }
                }
            }
        }

        @Test func panelSwitchKeyMovesOnlyBetweenTheUsedPanels() throws {
            try withLayouts {
                (JapaneseKeyboardLayout.value, EnglishKeyboardLayout.value) = (.flick, .flick)
                FlickPanelsSetting.value = [.japanese, .numbers]
                for (panel, tab, next) in [(FlickPanel.japanese, TabData.SystemTab.user_japanese, TabData.SystemTab.flick_numbersymbols), (.numbers, .flick_numbersymbols, .user_japanese)] {
                    let states = makeStates()
                    states.setTab(.system(tab))
                    let custard = flick(panel, [.japanese, .numbers])
                    try #expect(actions(position(y: 1, height: 2), custard: custard, states: states) == [.moveTab(.system(next))])
                    try #expect(actions(position(y: 1, height: 2), custard: custard, states: states, flick: .top).isEmpty)
                }
            }
        }

        @Test func katakanaKeyRestoresTheCompositionUntilSomethingChanges() throws {
            let states = makeStates()
            states.setTab(.system(.user_japanese))
            func press() throws -> [ActionType] {
                try actions(position(y: 0), custard: flick(.japanese), states: states)
            }
            func allowRestoration() {
                states.undoAction = .init(action: .restoreComposition, textChangedCount: states.textChangedCount)
            }
            let katakana: [ActionType] = [.completeCharacterForm([.katakana])]
            let cursor: [ActionType] = [.setCursorBar(.toggle)]
            try #expect(press() == cursor)
            states.setEnterKeyState(.complete)
            try #expect(press() == katakana)
            states.setEnterKeyState(.return)
            allowRestoration()
            try #expect(press() == [.restoreComposition])
            states.setEnterKeyState(.complete)
            try #expect(press() == [.restoreComposition])
            states.setEnterKeyState(.return)
            states.textChangedCount += 1
            try #expect(press() == cursor)
            allowRestoration()
            states.setTab(.system(.flick_numbersymbols))
            states.setTab(.system(.user_japanese))
            try #expect(press() == cursor)
        }

        @Test func widthKeyRestoresTheCompositionWhenPressedAgain() throws {
            for (panel, tab) in [(FlickPanel.english, TabData.SystemTab.user_english), (.numbers, .flick_numbersymbols)] {
                let states = makeStates()
                states.setTab(.system(tab))
                states.undoAction = .init(action: .restoreComposition, textChangedCount: states.textChangedCount)
                try #expect(actions(position(y: 0), custard: flick(panel), states: states) == [.restoreComposition])
                states.textChangedCount += 1
                try #expect(actions(position(y: 0), custard: flick(panel), states: states) == [.setCursorBar(.toggle)])
            }
        }

        private func withLayouts(_ body: () throws -> Void) rethrows {
            let previous = (JapaneseKeyboardLayout.value, EnglishKeyboardLayout.value, FlickPanelsSetting.value)
            defer { (JapaneseKeyboardLayout.value, EnglishKeyboardLayout.value, FlickPanelsSetting.value) = previous }
            try body()
        }

        @Test func layoutSwitchRestoresDifferentLayoutsPerLanguage() {
            withLayouts {
                @MainActor func layouts() -> [LanguageLayout] { [JapaneseKeyboardLayout.value, EnglishKeyboardLayout.value] }
                (JapaneseKeyboardLayout.value, EnglishKeyboardLayout.value) = (.flick, .flick)
                KeyboardLayoutSwitch.switchLayouts(to: .qwerty, isEnglish: false)
                #expect(layouts() == [.qwerty, .qwerty])
                KeyboardLayoutSwitch.switchLayouts(to: .flick, isEnglish: true)
                #expect(layouts() == [.flick, .flick])

                EnglishKeyboardLayout.value = .qwerty
                KeyboardLayoutSwitch.switchLayouts(to: .qwerty, isEnglish: false)
                #expect(layouts() == [.qwerty, .qwerty])
                KeyboardLayoutSwitch.switchLayouts(to: .flick, isEnglish: false)
                #expect(layouts() == [.flick, .qwerty])

                KeyboardLayoutSwitch.switchLayouts(to: .qwerty, isEnglish: false)
                JapaneseKeyboardLayout.value = .qwerty
                KeyboardLayoutSwitch.switchLayouts(to: .flick, isEnglish: false)
                #expect(layouts() == [.flick, .flick])
            }
        }

        @Test func choosingALayoutForgetsTheMixedLayoutsKeptByTheKeyboard() {
            withLayouts {
                let revision = { SharedStore.settings.shared.string(forKey: "setting_revision.mixed_keyboard_layouts") }
                JapaneseKeyboardLayout.value = .flick
                let previous = revision()
                JapaneseKeyboardLayout.value = .qwerty
                #expect(revision() != nil)
                #expect(revision() != previous)
            }
        }

        @Test func switchingTheLayoutInAnEnglishFieldKeepsTheTabOfOtherFields() {
            withLayouts {
                (JapaneseKeyboardLayout.value, EnglishKeyboardLayout.value) = (.flick, .flick)
                for movesToNumbers in [false, true] {
                    (JapaneseKeyboardLayout.value, EnglishKeyboardLayout.value) = (.flick, .flick)
                    let states = makeStates()
                    states.initialize()
                    states.setKeyboardType(.URL)
                    if movesToNumbers {
                        states.setTab(.system(.flick_numbersymbols))
                    }
                    (JapaneseKeyboardLayout.value, EnglishKeyboardLayout.value) = (.qwerty, .qwerty)
                    states.moveToLetterTab(for: states.keyboardLanguage)
                    #expect(states.tabManager.existentialTab() == .qwerty_abc)
                    states.closeKeyboard()
                    #expect(states.tabManager.existentialTab() == .qwerty_hira)
                }
            }
        }

        @Test func openingAgainLeavesAPanelThatIsNoLongerUsed() {
            withLayouts {
                (JapaneseKeyboardLayout.value, EnglishKeyboardLayout.value) = (.flick, .flick)
                FlickPanelsSetting.value = Set(FlickPanel.allCases)
                for tab in [TabData.SystemTab.user_english, .flick_numbersymbols] {
                    FlickPanelsSetting.value = Set(FlickPanel.allCases)
                    let states = makeStates()
                    states.setTab(.system(tab))
                    FlickPanelsSetting.value = [.japanese]
                    states.closeKeyboard()
                    states.keyboardWillAppear()
                    #expect(states.tabManager.existentialTab() == .flick_hira)
                    #expect(states.keyboardLanguage == .ja_JP)
                }
            }
        }

        @Test func qwertyNumberKeyOpensOnlyAUsedFlickPanel() throws {
            try withLayouts {
                for panels in [Set(FlickPanel.allCases), [.japanese, .english]] {
                    FlickPanelsSetting.value = panels
                    let states = makeStates()
                    states.setTab(.system(.user_japanese))
                    let key = UnifiedPositionSpecifier(x: 2.25, y: 3, width: 1, height: 1)
                    let models = Custard.qwertyJapanese.interface.unifiedKeyModels(extension: AzooKeyKeyboardViewExtension.self)
                    let model = try #require(models.first { $0.position.x == key.x && $0.position.y == key.y }?.model)
                    #expect(model.isFlickAble(to: .top, variableStates: states) == panels.contains(.numbers))
                }
            }
        }

        @Test func unusedFlickPanelsAreNotOpened() {
            withLayouts {
                (JapaneseKeyboardLayout.value, EnglishKeyboardLayout.value) = (.flick, .flick)
                for (panels, first, japanese, english) in [
                    (Set(FlickPanel.allCases), KeyboardTab.ExistentialTab.flick_hira, TabData.SystemTab.user_japanese, TabData.SystemTab.user_english),
                    ([.english, .numbers], .flick_abc, .user_english, .user_english),
                    ([.numbers], .flick_numbersymbols, .flick_numbersymbols, .flick_numbersymbols),
                ] {
                    FlickPanelsSetting.value = panels
                    FlickPanelsSetting.value = []
                    #expect(FlickPanelsSetting.value == panels)
                    let manager = makeStates().tabManager
                    #expect(manager.existentialTab() == first)
                    #expect(manager.letterTab(for: .ja_JP) == japanese)
                    #expect(manager.letterTab(for: .en_US) == english)
                }
                FlickPanelsSetting.value = [.numbers]
                (JapaneseKeyboardLayout.value, EnglishKeyboardLayout.value) = (.qwerty, .qwerty)
                #expect(makeStates().tabManager.existentialTab() == .qwerty_hira)
                #expect(makeStates().tabManager.letterTab(for: .en_US) == .user_english)
            }
        }

        @Test func keyNextToTheGlobeFillsItsPlaceWhenItIsNotNeeded() throws {
            let original = SemiStaticStates.shared.needsInputModeSwitchKey
            defer {
                SemiStaticStates.shared.setNeedsInputModeSwitchKey(original)
            }
            for custard in [Custard.qwertyJapanese, .qwertyEnglish, .qwertyJapaneseWithNumberRow, .qwertyEnglishWithNumberRow, .qwertyNumbers, .qwertySymbols] {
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
                    #expect(abs(end - 10) <= 0.001)
                }
            }
        }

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
                (Custard.qwertyNumbers, CustardKeyPositionSpecifier.gridFit(.init(x: 1.25, y: 3)), CustardKeyPositionSpecifier.gridFit(.init(x: 2.25, y: 3)), [ActionType.moveTab(.system(.qwerty_numbers))]),
                (.qwertyJapanese, .gridFit(.init(x: 1.25, y: 3)), .gridFit(.init(x: 2.25, y: 3)), [.moveTab(.system(.qwerty_numbers))]),
            ] {
                for (tab, other, own) in [(TabData.SystemTab.user_japanese, english, japanese), (.user_english, japanese, english)] {
                    let states = makeStates()
                    states.setTab(.system(tab))
                    try #expect(actions(.gridFit(.init(x: 0, y: 3)), custard: custard, states: states) == [.switchKeyboardLayout])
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
