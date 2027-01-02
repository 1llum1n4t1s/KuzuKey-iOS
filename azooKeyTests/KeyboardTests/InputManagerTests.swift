import AzooKeyUtils
import CustardKit
import KanaKanjiConverterModuleWithDefaultDictionary
import KeyboardExtensionUtils
import KeyboardViews
import SwiftUtils
import Testing
import UIKit

private let isIOS27OrLater = if #available(iOS 27.0, *) { true } else { false }

extension KeyboardExtensionTests {
    @MainActor
    struct InputManagerTests {
        private func withLiveConversion(_ body: () throws -> Void) rethrows {
            @KeyboardSetting(.liveConversion) var liveConversion
            let previousLiveConversion = liveConversion
            liveConversion = true
            defer {
                liveConversion = previousLiveConversion
            }
            try body()
        }

        private func makeComposition(prefix: String) -> (InputManager, TextDocumentProxy) {
            let manager = InputManager()
            let proxy = TextDocumentProxy()
            proxy.insertText(prefix)
            manager.setTextDocumentProxy(.mainProxy(proxy))
            // Set up a known live-conversion result without depending on model output.
            manager.input(text: "さくらのはな", requireSetResult: false, inputStyle: .direct)
            let candidate = Candidate(
                text: "桜の花",
                value: -18,
                composingCount: .inputCount(manager.composingText.input.count),
                lastMid: MIDData.一般.mid,
                data: [.init(word: "桜の花", ruby: "サクラノハナ", cid: CIDData.一般名詞.cid, mid: MIDData.一般.mid, value: -18)]
            )
            manager.liveConversionManager.setLastUsedCandidate(candidate)
            manager.displayedTextManager.updateComposingText(composingText: manager.composingText, newLiveConversionText: candidate.text)
            return (manager, proxy)
        }

        @available(iOS 27.0, *)
        @Test func enterAfterExternalChangeEndsCompositionWithoutEditingDocument() throws {
            withLiveConversion {
                for prefix in ["", "今日は"] {
                    for position in [0, 1] {
                        for requireSetResult in [true, false] {
                            let (manager, proxy) = makeComposition(prefix: prefix)
                            proxy.adjustTextPosition(byCharacterOffset: position - "桜の花".utf16.count)
                            let before = proxy.documentContextBeforeInput
                            let after = proxy.documentContextAfterInput
                            let edits = proxy.textEditCount

                            _ = manager.enter(shouldModifyDisplayedText: false, requireSetResult: requireSetResult)

                            #expect(manager.composingText.isEmpty)
                            #expect(manager.displayedTextManager.composingText.isEmpty)
                            #expect(manager.liveConversionManager.lastUsedCandidate == nil)
                            #expect(proxy.documentContextBeforeInput == before)
                            #expect(proxy.documentContextAfterInput == after)
                            #expect(proxy.textEditCount == edits)
                        }
                    }
                }
            }
        }

        @available(iOS 27.0, *)
        @Test func inputAfterExternalChangeStartsNewComposition() throws {
            withLiveConversion {
                let (manager, proxy) = makeComposition(prefix: "今日は")
                proxy.adjustTextPosition(byCharacterOffset: -"桜の花".utf16.count)
                _ = manager.enter(shouldModifyDisplayedText: false, requireSetResult: false)

                // Inspect the next composition before conversion so this assertion is
                // independent of dictionary ranking, learning data, and zenzai.
                manager.input(text: "いぬ", requireSetResult: false, inputStyle: .direct)

                #expect(manager.composingText.convertTarget == "いぬ")
                #expect(manager.liveConversionManager.lastUsedCandidate == nil)
                #expect(proxy.documentContextBeforeInput == "今日は")
                #expect(proxy.documentContextAfterInput == "桜の花")
            }
        }

        @Test(.enabled(if: !isIOS27OrLater, "Legacy behavior applies to iOS 26 and earlier"))
        func legacyEnterAfterExternalChangePreservesExistingBehavior() throws {
            withLiveConversion {
                let (manager, proxy) = makeComposition(prefix: "今日は")
                proxy.adjustTextPosition(byCharacterOffset: -"桜の花".utf16.count)
                let before = proxy.documentContextBeforeInput
                let after = proxy.documentContextAfterInput
                let edits = proxy.textEditCount

                _ = manager.enter(shouldModifyDisplayedText: false, requireSetResult: false)

                #expect(manager.composingText.convertTarget == "さくらのはな")
                #expect(manager.displayedTextManager.composingText.convertTarget == "さくらのはな")
                #expect(manager.liveConversionManager.lastUsedCandidate?.text == "桜の花")
                #expect(proxy.documentContextBeforeInput == before)
                #expect(proxy.documentContextAfterInput == after)
                #expect(proxy.textEditCount == edits)
            }
        }

        @Test func selectingTextEndsTheCompositionOnBothSides() {
            withLiveConversion {
                let (manager, proxy) = makeComposition(prefix: "今日は")
                proxy.select(location: 0, length: 2)

                manager.userSelectedText(text: "今日", lengthLimit: 0)

                #expect(manager.composingText.isEmpty)
                #expect(manager.displayedTextManager.composingText.isEmpty)
                #expect(manager.displayedTextManager.displayedLiveConversionText == nil)
                #expect(proxy.selectedText == "今日")
            }
        }

        @Test func cursorMoveDuringLiveConversionEndsComposition() {
            withLiveConversion {
                let (manager, proxy) = makeComposition(prefix: "今日は")
                proxy.adjustTextPosition(byCharacterOffset: -"桜の花".utf16.count)
                let edits = proxy.textEditCount

                _ = manager.userMovedCursor(count: -"桜の花".count)

                #expect(manager.composingText.isEmpty)
                #expect(manager.displayedTextManager.composingText.isEmpty)
                #expect(proxy.textEditCount == edits)
            }
        }

        @Test func smoothDeleteRemovesOnlyTheSelection() {
            let manager = InputManager()
            let proxy = TextDocumentProxy()
            proxy.insertText("前の文a b後")
            proxy.select(location: 3, length: 3)
            manager.setTextDocumentProxy(.mainProxy(proxy))

            #expect(manager.smoothDelete() == "a b")
            #expect(proxy.documentContextBeforeInput == "前の文")
            #expect(proxy.documentContextAfterInput == "後")
        }

        @Test func smoothDeleteStopsWhenTheHostRefusesDeletion() {
            let manager = InputManager()
            let proxy = TextDocumentProxy()
            proxy.insertText("abc")
            proxy.refusesDeletion = true
            manager.setTextDocumentProxy(.mainProxy(proxy))

            #expect(manager.smoothDelete() == "")
            #expect(proxy.documentContextBeforeInput == "abc")
        }

        @Test func replacementDoesNotDeleteAnUnrelatedSelection() {
            let manager = InputManager()
            let proxy = TextDocumentProxy()
            proxy.insertText("👍a b")
            proxy.select(location: 2, length: 3)
            manager.setTextDocumentProxy(.mainProxy(proxy))
            manager.setKeyboardLanguage(.none)

            manager.replaceLastCharacters(table: ["👍": "👍🏻"], inputStyle: .direct)
            #expect(proxy.selectedText == "a b")

            proxy.select(location: 0, length: 2)
            manager.replaceLastCharacters(table: ["👍": "👍🏻"], inputStyle: .direct)
            #expect(proxy.documentContextBeforeInput == "👍🏻")
            #expect(proxy.documentContextAfterInput == "a b")
        }

        @Test func selectionWithoutReconversionIsDeletedAsAWhole() {
            for count in [3, -1] {
                let manager = InputManager()
                let proxy = TextDocumentProxy()
                proxy.insertText("前の文字後")
                proxy.select(location: 3, length: 1)
                manager.setTextDocumentProxy(.mainProxy(proxy))

                manager.deleteBackward(convertTargetCount: count)
                #expect(proxy.documentContextBeforeInput == "前の文")
                #expect(proxy.documentContextAfterInput == "後")
            }
        }

        @Test func directInsertionReturnsTheContextAfterFinishingTheComposition() {
            withLiveConversion {
                let (manager, proxy) = makeComposition(prefix: "今日は")
                #expect(manager.insertDirectly("東京") == "今日は桜の花")
                #expect(manager.composingText.isEmpty)
                #expect(proxy.documentContextBeforeInput == "今日は桜の花東京")
            }
        }

        @Test func directInputInTheMiddleOfACompositionKeepsTheRest() {
            @KeyboardSetting(.liveConversion) var liveConversion
            let previousLiveConversion = liveConversion
            liveConversion = false
            defer {
                liveConversion = previousLiveConversion
            }
            for (offset, before, after) in [(-1, "か→", "き"), (0, "かき→", "")] {
                let manager = InputManager()
                let proxy = TextDocumentProxy()
                manager.setTextDocumentProxy(.mainProxy(proxy))
                manager.input(text: "かき", requireSetResult: false, inputStyle: .direct)
                // 変換を通さずに、入力とカーソルの移動を表示へ反映する
                manager.displayedTextManager.updateComposingText(composingText: manager.composingText, newLiveConversionText: nil)
                if offset != 0 {
                    manager.moveCursor(count: offset, requireSetResult: false)
                    manager.displayedTextManager.updateComposingText(composingText: manager.composingText, newLiveConversionText: nil)
                }
                // 絵文字や記号のパネルでは言語が無い
                manager.setKeyboardLanguage(.none)
                manager.input(text: "→", requireSetResult: false, inputStyle: .direct)

                #expect(manager.composingText.isEmpty)
                #expect(proxy.documentContextBeforeInput == before)
                #expect(proxy.documentContextAfterInput == after)
            }
        }

        @Test func cursorMovesInsideInsertedBrackets() {
            withLiveConversion {
                // 未確定があれば確定してから入力する
                for prefix in ["", "今日は"] {
                    let (manager, proxy) = makeComposition(prefix: prefix)
                    manager.input(text: "「」", requireSetResult: false, simpleInsert: true, inputStyle: .direct)
                    manager.moveCursor(count: -1)

                    #expect(manager.composingText.isEmpty)
                    #expect(proxy.documentContextBeforeInput == prefix + "桜の花「")
                    #expect(proxy.documentContextAfterInput == "」")
                }
            }
        }

        private func bracketCandidate(composingCount: ComposingCount) -> Candidate {
            // 変換器がカーソルの移動を付けない組
            Candidate(
                text: "［］",
                value: -18,
                composingCount: composingCount,
                lastMid: MIDData.一般.mid,
                data: [.init(word: "［］", ruby: "カッコ", cid: CIDData.一般名詞.cid, mid: MIDData.一般.mid, value: -18)]
            )
        }

        @Test func typingAfterABracketCandidateContinuesInside() {
            withLiveConversion {
                let (manager, proxy) = makeComposition(prefix: "今日は")
                let candidate = bracketCandidate(composingCount: .inputCount(manager.composingText.input.count))
                // 続きの文字と一緒に確定すると、カッコの外に入る
                #expect(!manager.completeAndStartNewComposition(candidate: candidate, with: "あ", inputStyle: .direct))
                manager.complete(candidate: candidate)
                #expect(manager.cursorActions(afterCompleting: candidate) == [.moveCursor(-1)])
                manager.moveCursor(count: -1)
                manager.input(text: "あ", requireSetResult: false, inputStyle: .direct)
                #expect(manager.composingText.convertTarget == "あ")
                #expect(proxy.documentContextBeforeInput?.hasPrefix("今日は［") == true)
                #expect(proxy.documentContextAfterInput == "］")
            }
        }

        @Test func enterMovesTheCursorInsideConvertedBrackets() {
            withLiveConversion {
                let (manager, proxy) = makeComposition(prefix: "")
                let candidate = bracketCandidate(composingCount: .inputCount(manager.composingText.input.count))
                manager.liveConversionManager.setLastUsedCandidate(candidate)
                #expect(manager.enter() == [.moveCursor(-1)])
                #expect(proxy.documentContextBeforeInput == "［］")
            }
        }

        @Test func bracketsBeforeRemainingTextDoNotMoveTheCursor() async throws {
            try await withLearning { manager, _ in
                manager.input(text: "かっこのはな", requireSetResult: false, inputStyle: .direct)
                let candidate = bracketCandidate(composingCount: .inputCount(3))
                manager.complete(candidate: candidate)
                #expect(manager.composingText.convertTarget == "のはな")
                #expect(manager.cursorActions(afterCompleting: candidate).isEmpty)
            }
        }

        @Test func deleteBunsetsuFollowsTheDisplayedClauseAndTheDocument() {
            withLiveConversion {
                let (manager, _) = makeComposition(prefix: "")
                let deleted = manager.deleteBunsetsu(requireSetResult: false)
                #expect(deleted.wasComposing)
                #expect(deleted.text == "さくらのはな")
                #expect(manager.composingText.isEmpty)
            }
            let manager = InputManager()
            let proxy = TextDocumentProxy()
            proxy.insertText("今日は天気が")
            manager.setTextDocumentProxy(.mainProxy(proxy))
            #expect(manager.deleteBunsetsu().text == "天気が")
            #expect(proxy.documentContextBeforeInput == "今日は")
            proxy.refusesDeletion = true
            #expect(manager.deleteBunsetsu().text == "")
        }

        @Test func slidingDeletesOnlyTheSelectedPhrases() {
            withLiveConversion {
                // 入力中は、入力中の文字だけを範囲にする
                let (manager, proxy) = makeComposition(prefix: "今日は")
                let units = manager.slidingDeletionScope().units
                #expect(units.reversed().map(\.source).joined() == "さくらのはな")
                #expect(units.reversed().map(\.displayText).joined() == "桜の花")
                #expect(manager.deleteBySliding(units, count: units.count) == ("さくらのはな", true))
                #expect(manager.composingText.isEmpty)
                #expect(proxy.documentContextBeforeInput == "今日は")
            }
            let manager = InputManager()
            let proxy = TextDocumentProxy()
            proxy.insertText("今日は天気がいい")
            manager.setTextDocumentProxy(.mainProxy(proxy))
            let units = manager.slidingDeletionScope().units
            #expect(manager.deleteBySliding(units, count: 2) == ("天気がいい", false))
            #expect(proxy.documentContextBeforeInput == "今日は")
            // 選んだ後に本文が変わっていたら、消さない
            #expect(manager.deleteBySliding(units, count: 1) == ("", false))
            #expect(proxy.documentContextBeforeInput == "今日は")
            // 同じ文字が増えて、末尾が同じままでも消さない
            proxy.insertText("www")
            let repeated = manager.slidingDeletionScope().units
            proxy.insertText("w")
            #expect(manager.deleteBySliding(repeated, count: 1) == ("", false))
            #expect(proxy.documentContextBeforeInput == "今日はwwww")
        }

        /// `body`の間だけ、空の保存先で学習を使う
        private func withLearning(_ body: @MainActor (InputManager, @MainActor () -> [Candidate]) async throws -> Void) async throws {
            @KeyboardSetting(.learningType) var learningType
            @KeyboardSetting(.liveConversion) var liveConversion
            @KeyboardSetting(.zenzaiEnable) var zenzaiEnable
            let previous = (learningType, liveConversion, zenzaiEnable)
            (learningType, liveConversion, zenzaiEnable) = (.inputAndOutput, false, false)
            let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            #expect(LearningMemoryStorage.removeAll(in: InputManager.memoryDirectoryURL))
            defer {
                (learningType, liveConversion, zenzaiEnable) = previous
                try? FileManager.default.removeItem(at: directory)
                _ = LearningMemoryStorage.removeAll(in: InputManager.memoryDirectoryURL)
            }
            let manager = InputManager(chosenWordStore: ChosenWordStore(directory: directory), zenzWeightURL: Self.zenzWeightURL)
            manager.setTextDocumentProxy(.mainProxy(TextDocumentProxy()))
            var model = ResultModel()
            manager.setUpdateResult { $0(&model) }
            try await body(manager) {
                defer { model.setSelectionRequest(nil) }
                var candidates: [Candidate] = []
                for index in 0..<1000 {
                    model.setSelectionRequest(.exact(index))
                    guard let candidate = model.getSelectedCandidate() as? Candidate, candidates.last != candidate else {
                        break
                    }
                    candidates.append(candidate)
                }
                return candidates
            }
        }

        /// リポジトリに置いたモデル。シミュレータは Mac のファイルを読める
        private nonisolated static let zenzWeightURL = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("kuzukey-zenz-gguf/model-Q8_0.gguf")

        /// モデルは大きくてリポジトリに無いので、作ってあるときだけ確かめる
        @Test(.enabled(if: FileManager.default.fileExists(atPath: Self.zenzWeightURL.path)))
        func zenzaiConvertsWithSentencesOfTheModel() async throws {
            try await withLearning { manager, candidates in
                @KeyboardSetting(.zenzaiEnable) var zenzaiEnable
                zenzaiEnable = true
                for character in "あついひはあついおちゃをのむ" {
                    manager.input(text: String(character), inputStyle: .direct)
                }
                await manager.waitForSentences()
                let sentence = try #require(candidates().first)
                #expect(sentence.text == "暑い日は熱いお茶を飲む")
                manager.complete(candidate: sentence)
                #expect(manager.composingText.isEmpty)

                // 選び直した表記は、次から先頭に出る
                manager.input(text: "はし", inputStyle: .direct)
                await manager.waitForSentences()
                try manager.complete(candidate: #require(candidates().first { $0.text == "端" }))
                manager.input(text: "はし", inputStyle: .direct)
                await manager.waitForSentences()
                #expect(candidates().first?.text == "端")
                manager.stopComposition()
            }
        }

        private func startSentence(_ manager: InputManager) {
            @KeyboardSetting(.zenzaiEnable) var zenzaiEnable
            zenzaiEnable = true
            manager.stopComposition()
            manager.setTextDocumentProxy(.mainProxy(TextDocumentProxy()))
            manager.input(text: "このはしをわたるべからず", inputStyle: .direct)
        }

        private nonisolated static let expectedSentence = "この橋を渡るべからず"

        @Test(.enabled(if: FileManager.default.fileExists(atPath: Self.zenzWeightURL.path)))
        func sentenceArrivesAfterSwitchingTheLanguage() async throws {
            try await withLearning { manager, candidates in
                startSentence(manager)
                manager.setKeyboardLanguage(.en_US)
                await manager.waitForSentences()
                #expect(candidates().first?.text == Self.expectedSentence)
            }
        }

        @Test(.enabled(if: FileManager.default.fileExists(atPath: Self.zenzWeightURL.path)))
        func sentenceWaitsUntilThePressedCandidateIsReleased() async throws {
            try await withLearning { manager, candidates in
                startSentence(manager)
                var isPressing = true
                manager.isPressingCandidate = { isPressing }
                await manager.waitForSentences()
                #expect(candidates().first?.text != Self.expectedSentence)

                startSentence(manager)
                await manager.waitForSentences()
                isPressing = false
                manager.applyPostponedSentenceUpdate()
                #expect(candidates().first?.text == Self.expectedSentence)
            }
        }

        @Test(.enabled(if: FileManager.default.fileExists(atPath: Self.zenzWeightURL.path)))
        func sentenceDoesNotReplaceTextReplacementCandidates() async throws {
            try await withLearning { manager, candidates in
                startSentence(manager)
                manager.isSelected = true
                manager.updateTextReplacementCandidates(left: "", center: "", right: "", target: [])
                await manager.waitForSentences()
                #expect(candidates().isEmpty)
            }
        }

        @Test(.enabled(if: FileManager.default.fileExists(atPath: Self.zenzWeightURL.path)))
        func turningZenzaiOffAndOnConvertsAgain() async throws {
            try await withLearning { manager, candidates in
                startSentence(manager)
                @KeyboardSetting(.zenzaiEnable) var zenzaiEnable
                await manager.waitForSentences()
                manager.stopComposition()
                zenzaiEnable = false
                manager.releaseSentenceConversionIfDisabled()
                startSentence(manager)
                await manager.waitForSentences()
                #expect(candidates().first?.text == Self.expectedSentence)
            }
        }

        @Test func firstClauseIsNotCompletedWhileSlidingToDelete() async throws {
            try await withLearning { manager, _ in
                @KeyboardSetting(.liveConversion) var liveConversion
                @KeyboardSetting(.automaticCompletionStrength) var strength
                let previous = strength
                liveConversion = true
                strength = .ultrastrong
                defer {
                    strength = previous
                }
                manager.stopComposition()
                var isSliding = true
                manager.isSlidingToDelete = { isSliding }
                let reading = "きょうはとてもいいてんきなのでこうえんにさんぽにいきます"
                for character in reading {
                    manager.input(text: String(character), inputStyle: .direct)
                }
                #expect(manager.composingText.convertTarget == reading)
                isSliding = false
                manager.input(text: "か", inputStyle: .direct)
                #expect(manager.composingText.convertTarget.count < reading.count)
                manager.stopComposition()
            }
        }

        @Test(.enabled(if: FileManager.default.fileExists(atPath: Self.zenzWeightURL.path)))
        func sentenceIsNotSplitAfterSwitchingTheLanguage() async throws {
            try await withLearning { manager, _ in
                @KeyboardSetting(.liveConversion) var liveConversion
                @KeyboardSetting(.zenzaiEnable) var zenzaiEnable
                @KeyboardSetting(.automaticCompletionStrength) var strength
                let previous = strength
                (liveConversion, zenzaiEnable, strength) = (true, true, .ultrastrong)
                defer {
                    strength = previous
                }
                manager.stopComposition()
                let reading = "きょうはとてもいいてんきなのでこうえんにさんぽにいきます"
                for character in reading {
                    manager.input(text: String(character), inputStyle: .direct)
                }
                #expect(manager.composingText.convertTarget == reading)
                manager.setKeyboardLanguage(.en_US)
                await manager.waitForSentences()
                #expect(manager.composingText.convertTarget == reading)
                manager.stopComposition()
            }
        }

        @Test func clausesKeepWhetherTheCandidateIsLearned() {
            func clause(isLearningTarget: Bool) -> Candidate? {
                let manager = LiveConversionManager(enabled: true)
                @KeyboardSetting(.automaticCompletionStrength) var strength
                for count in 1...strength.threshold {
                    let reading = "サクラ" + String(repeating: "ア", count: count)
                    manager.setLastUsedCandidate(Candidate(
                        text: reading,
                        value: 0,
                        composingCount: .surfaceCount(reading.count),
                        lastMid: MIDData.一般.mid,
                        data: [.init(word: "桜", ruby: reading, cid: CIDData.一般名詞.cid, mid: MIDData.一般.mid, value: 0)],
                        isLearningTarget: isLearningTarget
                    ))
                }
                return manager.candidateForCompleteFirstClause()
            }
            #expect(clause(isLearningTarget: false)?.isLearningTarget == false)
            #expect(clause(isLearningTarget: true)?.isLearningTarget == true)

            var candidate = Candidate(
                text: "桜が",
                value: 0,
                composingCount: .surfaceCount(4),
                lastMid: MIDData.一般.mid,
                data: [
                    .init(word: "桜", ruby: "サクラ", cid: CIDData.一般名詞.cid, mid: MIDData.一般.mid, value: 0),
                    .init(word: "が", ruby: "ガ", cid: CIDData.一般名詞.cid, mid: MIDData.一般.mid, value: 0),
                ],
                isLearningTarget: false
            )
            LiveConversionManager(enabled: true).adjustCandidate(candidate: &candidate)
            #expect(!candidate.isLearningTarget)
        }

        @Test func chosenWordLeadsTheNextConversion() async throws {
            try await withLearning { manager, candidates in
                // 学習の点だけでは先頭にならない、下位の候補も選び直せる
                for word in ["端", "橋"] {
                    manager.input(text: "はし", inputStyle: .direct)
                    let chosen = try #require(candidates().first { $0.text == word })
                    manager.complete(candidate: chosen)

                    manager.input(text: "はし", inputStyle: .direct)
                    #expect(candidates().first?.text == word)
                    manager.stopComposition()
                }
            }
        }

        @Test func correctedPhraseIsForgotten() async throws {
            try await withLearning { manager, candidates in
                let reading = "これでないようにしてください"
                manager.input(text: reading, inputStyle: .direct)
                manager.complete(candidate: Candidate(
                    text: "これで内容にしてください",
                    value: -10,
                    composingCount: .surfaceCount(reading.count),
                    lastMid: MIDData.一般.mid,
                    data: [.init(word: "これで内容にしてください", ruby: reading.toKatakana(), cid: CIDData.一般名詞.cid, mid: MIDData.一般.mid, value: -10)]
                ))
                manager.input(text: reading, inputStyle: .direct)
                #expect(candidates().first?.text == "これで内容にしてください")
                #expect(candidates().contains { candidate in
                    candidate.data.contains { $0.word == "これで内容にしてください" && $0.metadata.contains(.isLearned) }
                })
                let corrected = try #require(candidates().first { $0.reads(as: reading) && $0.text.contains("ないように") })
                manager.complete(candidate: corrected)

                manager.input(text: reading, inputStyle: .direct)
                #expect(!candidates().contains { candidate in
                    candidate.data.contains { $0.word == "これで内容にしてください" && $0.metadata.contains(.isLearned) }
                })
            }
        }

        @Test func volitionalFormLeads() async throws {
            try await withLearning { manager, candidates in
                manager.input(text: "りょこうとしよう", inputStyle: .direct)
                #expect(candidates().first?.text == "旅行としよう")
            }
        }

        private func completeKatakana(_ manager: InputManager, _ form: CharacterForm) -> Bool {
            let candidate = manager.getCandidate(for: [form])
            let canRestore = manager.prepareRestoration(completing: candidate)
            manager.complete(candidate: candidate)
            return canRestore
        }

        @Test(arguments: [true, false]) func katakanaCompletionIsRestored(isLive: Bool) {
            @KeyboardSetting(.liveConversion) var liveConversion
            let previous = liveConversion
            liveConversion = isLive
            defer { liveConversion = previous }
            for (form, katakana) in [(CharacterForm.katakana, "ガッコウ"), (.halfwidthKatakana, "ｶﾞｯｺｳ")] {
                let manager = InputManager()
                let proxy = TextDocumentProxy()
                proxy.insertText("今日は")
                manager.setTextDocumentProxy(.mainProxy(proxy))
                manager.input(text: "がっこう", inputStyle: .direct)
                let shown = proxy.documentContextBeforeInput
                #expect(completeKatakana(manager, form))
                #expect(proxy.documentContextBeforeInput == "今日は" + katakana)
                #expect(manager.composingText.isEmpty)

                manager.restoreComposition()
                #expect(proxy.documentContextBeforeInput == shown)
                #expect(manager.composingText.convertTarget == "がっこう")

                manager.restoreComposition()
                #expect(proxy.documentContextBeforeInput == shown)
            }
        }

        @Test func widthIsSwitchedAndRestored() {
            @KeyboardSetting(.liveConversion) var liveConversion
            let previous = liveConversion
            liveConversion = false
            defer { liveConversion = previous }
            for (typed, switched) in [("2027", "２０２７"), ("Abc", "Ａｂｃ"), ("１２", "12"), ("あ12", "あ１２"), ("がっこう", "ｶﾞｯｺｳ"), ("→", "→")] {
                let manager = InputManager()
                let proxy = TextDocumentProxy()
                manager.setTextDocumentProxy(.mainProxy(proxy))
                manager.input(text: typed, inputStyle: .direct)
                #expect(completeKatakana(manager, .switchedWidth))
                #expect(proxy.documentContextBeforeInput == switched)
                manager.restoreComposition()
                #expect(proxy.documentContextBeforeInput == typed)
                #expect(manager.composingText.convertTarget == typed)
            }
        }

        @Test func widthIsSwitchedInTheShownLiveConversion() {
            withLiveConversion {
                let manager = InputManager()
                let proxy = TextDocumentProxy()
                manager.setTextDocumentProxy(.mainProxy(proxy))
                manager.input(text: "ごご3", requireSetResult: false, inputStyle: .direct)
                manager.displayedTextManager.updateComposingText(composingText: manager.composingText, newLiveConversionText: "午後3")
                #expect(proxy.documentContextBeforeInput == "午後3")
                #expect(completeKatakana(manager, .switchedWidth))
                #expect(proxy.documentContextBeforeInput == "午後３")
                #expect(manager.composingText.isEmpty)
                manager.restoreComposition()
                #expect(manager.composingText.convertTarget == "ごご3")
            }
        }

        @Test func widthIsSwitchedInTheSelectedText() {
            let manager = InputManager()
            let proxy = TextDocumentProxy()
            proxy.insertText("東京2020")
            manager.setTextDocumentProxy(.mainProxy(proxy))
            proxy.select(location: 0, length: 6)
            manager.userSelectedText(text: "東京2020", lengthLimit: 100)
            #expect(manager.isSelected)
            #expect(manager.getCandidate(for: [.switchedWidth]).text == "東京２０２０")
        }

        @Test func partialKatakanaCompletionIsRestoredWithItsCursor() {
            @KeyboardSetting(.liveConversion) var liveConversion
            let previous = liveConversion
            liveConversion = false
            defer { liveConversion = previous }
            let manager = InputManager()
            let proxy = TextDocumentProxy()
            proxy.insertText("前")
            manager.setTextDocumentProxy(.mainProxy(proxy))
            manager.input(text: "あいしてる", inputStyle: .direct)
            manager.moveCursor(count: -3)
            #expect(completeKatakana(manager, .katakana))
            #expect((proxy.documentContextBeforeInput ?? "") + (proxy.documentContextAfterInput ?? "") == "前アイしてる")

            manager.restoreComposition()
            #expect(proxy.documentContextBeforeInput == "前あい")
            #expect(proxy.documentContextAfterInput == "してる")
            #expect(manager.composingText.convertTarget == "あいしてる")
            #expect(manager.composingText.convertTargetCursorPosition == 2)
        }

        @Test func restorationLeavesAChangedDocumentAlone() {
            let manager = InputManager()
            let proxy = TextDocumentProxy()
            manager.setTextDocumentProxy(.mainProxy(proxy))
            manager.input(text: "さくら", inputStyle: .direct)
            #expect(completeKatakana(manager, .katakana))
            proxy.insertText("。")
            manager.restoreComposition()
            #expect(proxy.documentContextBeforeInput == "サクラ。")

            proxy.deleteBackward()
            manager.input(text: "うめ", inputStyle: .direct)
            #expect(completeKatakana(manager, .katakana))
            proxy.refusesDeletion = true
            manager.restoreComposition()
            #expect(proxy.documentContextBeforeInput == "サクラウメ")
            #expect(manager.composingText.isEmpty)
        }

        @Test(arguments: [true, false]) func qwertyEnglishIsConfirmedAsTypedWithCandidates(isLive: Bool) throws {
            @KeyboardSetting(.liveConversion) var liveConversion
            @KeyboardSetting(.useQwertyNextCandidateKey) var useQwertyNextCandidateKey
            let previous = (liveConversion, useQwertyNextCandidateKey)
            liveConversion = isLive
            defer { (liveConversion, useQwertyNextCandidateKey) = previous }
            for usesNextCandidate in [false, true] {
                useQwertyNextCandidateKey = usesNextCandidate
                let manager = InputManager()
                let proxy = TextDocumentProxy()
                var model = ResultModel()
                manager.setUpdateResult { $0(&model) }
                manager.setTextDocumentProxy(.mainProxy(proxy))

                manager.setKeyboardLanguage(.en_US)
                manager.input(text: "x", inputStyle: .direct)
                #expect(manager.getEnterKeyState() == .complete)
                manager.stopComposition()
                proxy.deleteBackward()

                manager.setKeyboardLanguage(.en_US, usesQwertyKeys: true)
                for letter in ["h", "e", "l", "l"] {
                    manager.input(text: letter, inputStyle: .direct)
                }
                let candidates = (0..<20).compactMap { index in
                    model.setSelectionRequest(.exact(index))
                    return model.getSelectedCandidate() as? Candidate
                }
                #expect(!candidates.isEmpty)
                #expect(manager.getEnterKeyState() == (usesNextCandidate ? .complete : .return))
                guard !usesNextCandidate else { continue }
                #expect(proxy.documentContextBeforeInput == "hell")
                let candidate = try #require(candidates.first { $0.text != "hell" && $0.text.lowercased().hasPrefix("hell") })
                manager.complete(candidate: candidate)
                #expect(proxy.documentContextBeforeInput == candidate.text)
                manager.input(text: " ", inputStyle: .direct)
                manager.input(text: "o", inputStyle: .direct)
                manager.input(text: "k", inputStyle: .direct)
                manager.input(text: "\n", inputStyle: .direct)
                #expect(proxy.documentContextBeforeInput == candidate.text + " ok\n")
                #expect(manager.composingText.isEmpty)
            }
        }

        @Test(arguments: [true, false]) func confirmedEnglishStaysApartFromJapanese(isLive: Bool) {
            @KeyboardSetting(.liveConversion) var liveConversion
            @KeyboardSetting(.useQwertyNextCandidateKey) var useQwertyNextCandidateKey
            let previous = (liveConversion, useQwertyNextCandidateKey)
            liveConversion = isLive
            useQwertyNextCandidateKey = false
            defer { (liveConversion, useQwertyNextCandidateKey) = previous }
            let manager = InputManager()
            let proxy = TextDocumentProxy()
            manager.setTextDocumentProxy(.mainProxy(proxy))
            manager.setKeyboardLanguage(.ja_JP, usesQwertyKeys: true)
            manager.input(text: "あい", inputStyle: .direct)
            let japanese = proxy.documentContextBeforeInput ?? ""
            manager.setKeyboardLanguage(.en_US, usesQwertyKeys: true)
            #expect(manager.getEnterKeyState() == .complete)
            manager.input(text: "a", inputStyle: .direct)
            #expect(proxy.documentContextBeforeInput == japanese + "a")
            #expect(manager.composingText.convertTarget == "a")
            #expect(manager.getEnterKeyState() == .return)

            manager.setKeyboardLanguage(.ja_JP, usesQwertyKeys: true)
            #expect(manager.composingText.isEmpty)
            manager.input(text: "う", requireSetResult: false, inputStyle: .direct)
            #expect(manager.composingText.convertTarget == "う")
        }

        private func withConfirmedEnglish(isLive: Bool, _ body: (InputManager, TextDocumentProxy) throws -> Void) rethrows {
            @KeyboardSetting(.liveConversion) var liveConversion
            @KeyboardSetting(.useQwertyNextCandidateKey) var useQwertyNextCandidateKey
            let previous = (liveConversion, useQwertyNextCandidateKey)
            (liveConversion, useQwertyNextCandidateKey) = (isLive, false)
            defer { (liveConversion, useQwertyNextCandidateKey) = previous }
            let manager = InputManager()
            let proxy = TextDocumentProxy()
            manager.setTextDocumentProxy(.mainProxy(proxy))
            try body(manager, proxy)
        }

        @Test(arguments: [true, false]) func cursorLeavesConfirmedEnglish(isLive: Bool) {
            withConfirmedEnglish(isLive: isLive) { manager, proxy in
                proxy.insertText("x")
                manager.setKeyboardLanguage(.en_US, usesQwertyKeys: true)
                for letter in ["h", "e"] {
                    manager.input(text: letter, inputStyle: .direct)
                }
                manager.moveCursor(count: -3)
                #expect(manager.composingText.isEmpty)
                #expect(proxy.documentContextBeforeInput ?? "" == "")
                #expect(proxy.documentContextAfterInput == "xhe")
            }
        }

        @Test(arguments: [true, false]) func englishAfterErasedJapaneseStaysTogether(isLive: Bool) {
            withConfirmedEnglish(isLive: isLive) { manager, proxy in
                manager.setKeyboardLanguage(.ja_JP, usesQwertyKeys: true)
                manager.input(text: "あ", inputStyle: .direct)
                manager.deleteBackward(convertTargetCount: 1)
                #expect(manager.composingText.isEmpty)
                manager.setKeyboardLanguage(.en_US, usesQwertyKeys: true)
                for letter in ["h", "e"] {
                    manager.input(text: letter, inputStyle: .direct)
                }
                #expect(manager.composingText.convertTarget == "he")
                #expect(manager.getEnterKeyState() == .return)
                #expect(proxy.documentContextBeforeInput == "he")
            }
        }

        @Test func pendingInputSurvivesMovingTabs() {
            withConfirmedEnglish(isLive: false) { manager, proxy in
                manager.setKeyboardLanguage(.ja_JP, usesQwertyKeys: true)
                manager.input(text: "あ", requireSetResult: false, inputStyle: .direct)
                manager.displayPendingInput()
                manager.setKeyboardLanguage(.en_US, usesQwertyKeys: true)
                manager.input(text: "h", inputStyle: .direct)
                #expect(proxy.documentContextBeforeInput == "あh")
            }
        }

        @Test func typoCorrectionIsTheSecondCandidate() async throws {
            try await withLearning { manager, candidates in
                let proxy = TextDocumentProxy()
                manager.setTextDocumentProxy(.mainProxy(proxy))
                manager.setKeyboardLanguage(.ja_JP)
                @MainActor func type(_ text: String) {
                    for character in text {
                        manager.input(text: String(character), inputStyle: .direct)
                    }
                }
                type("にゅうひょく")
                let first = try #require(candidates().first).text
                #expect(!candidates().contains { $0.text == "入力" })
                await manager.waitForTypoCorrection()
                try #require(candidates().count > 1)
                #expect(candidates()[0].text == first)
                let correction = candidates()[1]
                #expect(correction.text == "入力")
                #expect(proxy.documentContextBeforeInput == "にゅうひょく")
                manager.complete(candidate: correction)
                #expect(manager.composingText.isEmpty)
                #expect(proxy.documentContextBeforeInput == "入力")

                type("にゅうひょく")
                type("を")
                manager.stopComposition()
                type("にゅうりょく")
                let count = candidates().count
                await manager.waitForTypoCorrection()
                #expect(candidates().count == count)
            }
        }

        private final class TextDocumentProxy: NSObject, UITextDocumentProxy {
            private var text = ""
            private var cursor = 0
            private(set) var textEditCount = 0
            var documentIdentifier = UUID()
            var documentInputMode: UITextInputMode? { nil }
            /// カーソル位置から右へ選択しているUTF-16の長さ
            var selectionLength = 0
            /// ホストが削除を受け付けない場合を再現する
            var refusesDeletion = false
            var selectedText: String? {
                selectionLength == 0 ? nil : (text as NSString).substring(with: NSRange(location: cursor, length: selectionLength))
            }
            var hasText: Bool { !text.isEmpty }
            var documentContextBeforeInput: String? { (text as NSString).substring(to: cursor) }
            var documentContextAfterInput: String? { (text as NSString).substring(from: cursor + selectionLength) }

            func select(location: Int, length: Int) {
                cursor = location
                selectionLength = length
            }

            func insertText(_ insertedText: String) {
                text = documentContextBeforeInput! + insertedText + documentContextAfterInput!
                cursor += insertedText.utf16.count
                selectionLength = 0
                textEditCount += 1
            }

            func deleteBackward() {
                if refusesDeletion {
                    return
                }
                let before = selectionLength == 0 ? String(documentContextBeforeInput!.dropLast()) : documentContextBeforeInput!
                text = before + documentContextAfterInput!
                cursor = before.utf16.count
                selectionLength = 0
                textEditCount += 1
            }

            func adjustTextPosition(byCharacterOffset offset: Int) {
                cursor = max(0, min(cursor + offset, text.utf16.count))
            }

            func setMarkedText(_ markedText: String, selectedRange: NSRange) {
                Issue.record("Marked text is disabled for these tests")
            }

            func unmarkText() {}
        }
    }
}
