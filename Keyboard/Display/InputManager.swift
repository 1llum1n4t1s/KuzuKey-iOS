//
//  InputManager.swift
//  Keyboard
//
//  Created by ensan on 2022/12/30.
//  Copyright © 2022 ensan. All rights reserved.
//

import AzooKeyUtils
import CoreText
import CustardKit
import FoundationModels
import KanaKanjiConverterModuleWithDefaultDictionary
import KeyboardExtensionUtils
import KeyboardViews
import OrderedCollections
import SwiftUtils
import UIKit

final class InputManager {
    // 入力中の文字列を管理する構造体
    private(set) var composingText = ComposingText()
    // 表示される文字列を管理するクラス
    private(set) var displayedTextManager: DisplayedTextManager
    // TODO: displayedTextManagerとliveConversionManagerを何らかの形で統合したい
    // ライブ変換を管理するクラス
    var liveConversionManager: LiveConversionManager
    // (ゼロクエリの)予測変換を管理するクラス
    var predictionManager = PredictionManager()
    // セレクトされているか否か、現在入力中の文字全体がセレクトされているかどうかである。
    // TODO: isSelectedはdisplayedTextManagerが持っているべき
    var isSelected = false
    /// 変換器と、付属の辞書だけを引く処理で共有する
    @MainActor private lazy var dicdataStore = DicdataStore.withDefaultDictionary()
    /// かな漢字変換を受け持つ変換器。
    @MainActor private lazy var kanaKanjiConverter = KanaKanjiConverter(dicdataStore: self.dicdataStore)
    @MainActor private var dynamicUserDictionary: [DicdataElement] = []
    /// Zenzaiで使う、文の全体を作る変換。モデルは、使うまで読み込まない
    @MainActor private var sentenceConversion: SentenceConversionSession {
        if let currentSentenceConversion {
            return currentSentenceConversion
        }
        let session = SentenceConversionSession(modelURL: self.zenzWeightURL)
        session.onUpdate = { [weak self, weak session] in
            guard let self, let session, session === self.currentSentenceConversion else {
                return
            }
            self.sentencesDidUpdate()
        }
        self.currentSentenceConversion = session
        return session
    }
    private var currentSentenceConversion: SentenceConversionSession?

    private struct ConvertedInput {
        var inputData: ComposingText
        var results: ConversionResult
        var language: KeyboardLanguage
    }
    /// 画面に出している候補のもとになった、変換器の結果
    private var convertedInput: ConvertedInput?
    var isSlidingToDelete: @MainActor () -> Bool = { false }
    var isPressingCandidate: @MainActor () -> Bool = { false }
    private var hasPostponedSentenceUpdate = false

    private struct CompositionRestoration {
        var composingText: ComposingText
        var committedText: String
    }
    private var compositionRestoration: CompositionRestoration?

    private var usesQwertyKeys = false

    @MainActor private var confirmsEnglish: Bool {
        @KeyboardSetting(.useQwertyNextCandidateKey) var useQwertyNextCandidateKey
        return self.keyboardLanguage == .en_US && self.usesQwertyKeys && !useQwertyNextCandidateKey
    }

    @MainActor private var isTypingConfirmedEnglish: Bool {
        self.confirmsEnglish
            && !self.isSelected
            && (self.displayedTextManager.displayedLiveConversionText ?? "").isEmpty
            && !self.composingText.convertTarget.unicodeScalars.contains { (0x3040 ... 0x30FF).contains($0.value) }
    }

    private struct TypoCorrection {
        var inputData: ComposingText
        var candidate: Candidate
    }
    private var typoCorrection: TypoCorrection?
    private var typoCorrectionTask: Task<Void, Never>?
    private var typoConverter: KanaKanjiConverter?

    private let chosenWordStore: ChosenWordStore
    /// Zenzaiのモデル
    private let zenzWeightURL: URL
    /// 画面に出している、読み全体の変換
    private struct ShownConversion {
        var reading: String
        /// 先頭の表記。予測や誤字の訂正のこともある
        var top: String
        /// 選び直しを反映する前の候補
        var original: [Candidate]
        /// 打ったとおりに読む候補のうち、いちばん上のもの
        var first: Candidate?
        /// `first`より上にあった表記
        var textsAboveFirst: Set<String>
    }
    private var shownConversion: ShownConversion?

    init(chosenWordStore: ChosenWordStore = ChosenWordStore(directory: InputManager.memoryDirectoryURL), zenzWeightURL: URL = InputManager.defaultZenzWeightURL) {
        self.chosenWordStore = chosenWordStore
        self.zenzWeightURL = zenzWeightURL
        @KeyboardSetting(.liveConversion) var liveConversion

        self.displayedTextManager = DisplayedTextManager(isLiveConversionEnabled: liveConversion)
        self.liveConversionManager = LiveConversionManager(enabled: liveConversion)
    }
    // キーボードの言語
    private var keyboardLanguage: KeyboardLanguage = .ja_JP
    @MainActor func setKeyboardLanguage(_ value: KeyboardLanguage, usesQwertyKeys: Bool = false) {
        let wasTypingConfirmedEnglish = self.isTypingConfirmedEnglish && !self.composingText.isEmpty
        self.keyboardLanguage = value
        self.usesQwertyKeys = usesQwertyKeys
        if wasTypingConfirmedEnglish, !self.confirmsEnglish {
            self.stopComposition()
        }
        self.kanaKanjiConverter.setKeyboardLanguage(value)
    }

    // 再変換機能の提供のために用いる辞書
    private var rubyLog: OrderedDictionary<String, String> = [:]

    // 変換結果の通知用関数
    private var updateResult: (((inout ResultModel) -> Void) -> Void)?

    /// 学習の消去に失敗したことの通知用関数
    var notifyLearningResetFailure: (@MainActor () -> Void)?
    /// 消去に失敗した要求の識別子。入力のたびに繰り返さず、次にキーボードを開いたときにやり直すために持つ。
    private var failedResetIdentifier: String?

    @MainActor private var liveConversionEnabled: Bool {
        liveConversionManager.enabled && !self.isSelected && !self.isTypingConfirmedEnglish
    }

    @MainActor func getEnterKeyState() -> RoughEnterKeyState {
        if !self.isSelected && !self.composingText.isEmpty && !self.isTypingConfirmedEnglish {
            return .complete
        } else {
            return .return
        }
    }

    @MainActor func getSurroundingText() -> (leftText: String, center: String, rightText: String) {
        let left = adjustLeftString(self.displayedTextManager.documentContextBeforeInput(ignoreComposition: true) ?? "")
        let center = self.displayedTextManager.selectedText ?? ""
        let right = self.displayedTextManager.documentContextAfterInput ?? ""

        return (left, center, right)
    }

    func getTextChangedCount() -> Int {
        self.displayedTextManager.getTextChangedCount()
    }

    func getComposingText() -> ComposingText {
        self.composingText
    }

    private static func switchingWidth(of text: String) -> String {
        let fullwidth = text.applyingTransform(.fullwidthToHalfwidth, reverse: true) ?? text
        if fullwidth != text {
            return fullwidth
        }
        let halfwidthSymbols: ClosedRange<Unicode.Scalar> = "\u{FFE8}"..."\u{FFEE}"
        return text.toKatakana().map { character in
            let original = String(character)
            let halfwidth = original.applyingTransform(.fullwidthToHalfwidth, reverse: false) ?? original
            return halfwidth.unicodeScalars.contains(where: halfwidthSymbols.contains) ? original : halfwidth
        }.joined()
    }

    @MainActor private var shownTextToConfirm: String? {
        if self.isSelected {
            return self.displayedTextManager.selectedText
        }
        guard self.composingText.convertTargetCursorPosition == self.composingText.convertTarget.count else {
            return nil
        }
        return self.displayedTextManager.displayedLiveConversionText
    }

    @MainActor func getCandidate(for forms: [CharacterForm]) -> Candidate {
        // `composingCount`はカーソルまでの文字数なので、文字列もカーソルまでに揃える
        var text = String(self.composingText.convertTargetBeforeCursor)
        for form in forms {
            switch form {
            case .hiragana:
                text = text.toHiragana()
            case .katakana:
                text = text.toKatakana()
            case .halfwidthKatakana:
                text = text.toKatakana().applyingTransform(.fullwidthToHalfwidth, reverse: false)!
            case .uppercase:
                text = text.uppercased()
            case .lowercase:
                text = text.lowercased()
            case .switchedWidth:
                text = Self.switchingWidth(of: self.shownTextToConfirm ?? text)
            }
        }
        return .init(text: text, value: 0, composingCount: .surfaceCount(self.composingText.convertTargetCursorPosition), lastMid: MIDData.一般.mid, data: [])
    }

    static let memoryDirectoryURL = (try? FileManager.default.url(for: .libraryDirectory, in: .userDomainMask, appropriateFor: nil, create: false)) ?? sharedContainerURL
    private static let sharedContainerURL = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: SharedStore.appGroupKey)!
    static let defaultZenzWeightURL = Bundle.main.bundleURL.appendingPathComponent("kuzukey-zenz-gguf/model-Q8_0.gguf", isDirectory: false)

    @MainActor private func usesSentenceConversion(language: KeyboardLanguage) -> Bool {
        @KeyboardSetting(.zenzaiEnable) var isEnabled
        return isEnabled && language == .ja_JP && !self.sentenceConversion.isUnavailable
    }

    @MainActor func releaseSentenceConversionIfDisabled() {
        @KeyboardSetting(.zenzaiEnable) var isEnabled
        if !isEnabled {
            self.currentSentenceConversion?.reset()
            self.currentSentenceConversion = nil
        }
    }

    /// Zenzaiがオンのとき、モデルが作った文を候補の上に加える
    @MainActor private func addingSentences(to candidates: [Candidate], inputData: ComposingText, language: KeyboardLanguage) -> [Candidate] {
        let reading = inputData.convertTarget
        guard self.usesSentenceConversion(language: language), let (kana, rest) = SentenceCandidates.split(reading: reading) else {
            return candidates
        }
        let sentences = self.sentenceConversion.sentences(reading: kana, leftContext: self.getSurroundingText().leftText).map { $0 + rest }
        return SentenceCandidates.merging(sentences, into: candidates, reading: reading, composingCount: .inputCount(inputData.input.count))
    }

    @MainActor private func getConvertRequestOptions(inputStylePreference: InputStyle? = nil) -> ConvertRequestOptions {
        let requireJapanesePrediction: Bool
        let requireEnglishPrediction: Bool
        switch (isSelected, inputStylePreference ?? .direct) {
        case (true, _):
            requireJapanesePrediction = false
            requireEnglishPrediction = false
        case (false, .direct):
            requireJapanesePrediction = true
            requireEnglishPrediction = true
        case (false, .roman2kana):
            requireJapanesePrediction = keyboardLanguage == .ja_JP
            requireEnglishPrediction = keyboardLanguage == .en_US
        case (false, .mapped):
            requireJapanesePrediction = keyboardLanguage == .ja_JP
            requireEnglishPrediction = false
        }
        @KeyboardSetting(.typographyLetter) var typographyLetterCandidate
        @KeyboardSetting(.englishCandidate) var englishCandidateInRoman2KanaInput
        @KeyboardSetting(.learningType) var learningType

        var providers: [any SpecialCandidateProvider] = [.calendar, .commaSeparatedNumber, .emailAddress, .timeExpression, .unicode, .version]
        if typographyLetterCandidate {
            providers.append(.typography)
        }

        let zenzaiMode: ConvertRequestOptions.ZenzaiMode
        @KeyboardSetting(.zenzaiEnable) var zenzaiToggle
        // 変換器は辞書の候補だけを出し、文は`sentenceConversion`が作る。使えないときだけ、変換器のZenzaiに任せる
        if zenzaiToggle, self.keyboardLanguage == .ja_JP, self.sentenceConversion.isUnavailable {
            zenzaiMode = .on(
                weight: self.zenzWeightURL,
                inferenceLimit: 1,
                personalizationMode: nil,
                versionDependentMode: .v3(.init(leftSideContext: self.getSurroundingText().leftText, maxLeftSideContextLength: 20))
            )
        } else {
            zenzaiMode = .off
        }

        return ConvertRequestOptions(
            N_best: 10,
            requireJapanesePrediction: .autoMix,
            requireEnglishPrediction: .autoMix,
            keyboardLanguage: keyboardLanguage,
            // KeyboardSettingsを注入
            englishCandidateInRoman2KanaInput: englishCandidateInRoman2KanaInput,
            fullWidthRomanCandidate: true,
            halfWidthKanaCandidate: true,
            learningType: learningType,
            maxMemoryCount: 65536,
            memoryDirectoryURL: Self.memoryDirectoryURL,
            sharedContainerURL: Self.sharedContainerURL,
            textReplacer: self.textReplacer,
            specialCandidateProviders: providers,
            zenzaiMode: zenzaiMode,
            metadata: .init(versionString: "KuzuKey version " + (SharedStore.currentAppVersion?.description ?? "Unknown")))
    }

    @MainActor private func getConvertRequestOptionsForPrediction() -> (ConvertRequestOptions, denylist: Set<String>) {
        // 絵文字変換が無効になっている場合、予測変換からも絵文字を抜く
        var options = getConvertRequestOptions()
        @KeyboardSetting(.additionalSystemDictionarySetting) var additionalSystemDictionarySetting
        if additionalSystemDictionarySetting.systemDictionarySettings[.emoji]?.enabled == false {
            options.textReplacer = .empty
        }
        return (options, additionalSystemDictionarySetting.systemDictionarySettings[.emoji]?.denylist ?? [])
    }

    private func updateLog(candidate: Candidate) {
        for data in candidate.data {
            // 「感謝する: カンシャスル」→を「感謝: カンシャ」に置き換える
            var word = data.word.toHiragana()
            var ruby = data.ruby.toHiragana()

            // wordのlastがrubyのlastである時、この文字は仮名なので
            while !word.isEmpty && word.last == ruby.last {
                word.removeLast()
                ruby.removeLast()
            }
            while !word.isEmpty && word.first == ruby.first {
                word.removeFirst()
                ruby.removeFirst()
            }
            if word.isEmpty {
                continue
            }
            // 一度消してから入れる(reorder)
            rubyLog.removeValue(forKey: word)
            rubyLog[word] = ruby
        }
        while rubyLog.count > 100 {  // 最大100個までログを取る
            rubyLog.removeFirst()
        }
        debug("rubyLog", rubyLog)
    }

    /// ルビ(ひらがな)を返す
    private func getRubyIfPossible(text: String) -> String? {
        // TODO: もう少しやりようがありそう、例えばログを見てひたすら置換し、最後にkanaだったらヨシ、とか？
        // ユーザがテキストを選択した場合、というやや強い条件が入っているので、パフォーマンスをあまり気にしなくても大丈夫
        // 長い文章を再変換しない、みたいな仮定も入れられる
        if let ruby = rubyLog[text] {
            return ruby.toHiragana()
        }
        // 長い文章は諦めてもらう
        if text.count > 20 {
            return nil
        }
        // {hiragana}*{known word}のパターンを救う
        do {
            for (word, ruby) in rubyLog where text.hasSuffix(word) {
                if text.dropLast(word.count).isKana {
                    return (text.dropLast(word.count) + ruby).toHiragana()
                }
            }
        }
        // {known word}{hiragana}*のパターンを救う
        do {
            for (word, ruby) in rubyLog where text.hasPrefix(word) {
                if text.dropFirst(word.count).isKana {
                    return (ruby + text.dropFirst(word.count)).toHiragana()
                }
            }
        }
        return nil
    }
    /// 置換機
    private var textReplacer = TextReplacer(emojiDataProvider: {
        // 読み込むファイルはバージョンごとに変更する必要がある
        if #available(iOS 26.4, *) {
            Bundle.main.bundleURL.appendingPathComponent("emoji_all_E17.0.txt", isDirectory: false)
        } else if #available(iOS 18.4, *) {
            Bundle.main.bundleURL.appendingPathComponent("emoji_all_E16.0.txt", isDirectory: false)
        } else {
            Bundle.main.bundleURL.appendingPathComponent("emoji_all_E15.1.txt", isDirectory: false)
        }
    })

    func setTextDocumentProxy(_ proxy: AnyTextDocumentProxy) {
        self.displayedTextManager.setTextDocumentProxy(proxy)
    }

    func setUpdateResult(_ updateResult: (((inout ResultModel) -> Void) -> Void)?) {
        self.updateResult = updateResult
    }

    @MainActor
    func consumeExpectedEdit(beforeLeft: String, beforeCenter: String, beforeRight: String, afterLeft: String, afterCenter: String, afterRight: String) -> ExpectedEditTracker.Consumption {
        let before = ObservedTextState(left: beforeLeft, center: beforeCenter, right: beforeRight)
        let after = ObservedTextState(left: afterLeft, center: afterCenter, right: afterRight)
        return self.displayedTextManager.consumeExpectedEdit(before: before, after: after)
    }

    /// 結果の更新
    func updateTextReplacementCandidates(left: String, center: String, right: String, target: [ConverterBehaviorSemantics.ReplacementTarget]) {
        // 入力中は変換候補を表示し続ける
        guard self.isSelected || self.composingText.isEmpty else {
            return
        }
        // 選択中に左隣の文字の候補を出しても、選択範囲を消さずには置き換えられない
        let left = center.isEmpty ? left : ""
        let results = self.textReplacer.getReplacementCandidate(left: left, center: center, right: right, target: target)
        self.convertedInput = nil
        if let updateResult {
            updateResult {
                $0.setResults(results)
            }
        }
    }

    /// 検索結果の更新
    func getSearchResult(query: String, target: [ConverterBehaviorSemantics.ReplacementTarget]) -> [any ResultViewItemData] {
        let results = self.textReplacer.getSearchResult(query: query, target: target)
        guard results.isEmpty, !self.composingText.isEmpty else {
            return results
        }
        // 検索中は変換候補を選べないので、ライブ変換の漢字で見つからなければ、読みで探す
        let reading = self.composingText.convertTarget
        let displayed = self.displayedTextManager.displayedLiveConversionText ?? reading
        let confirmed = query.hasSuffix(displayed) ? String(query.dropLast(displayed.count)) : ""
        return self.textReplacer.getSearchResult(query: confirmed + reading, target: target)
    }

    /// 絵文字候補のクリーニング
    @MainActor func cleaningEmojiPredictionCandidates(candidates: consuming [PostCompositionPredictionCandidate], denylist: Set<String>) -> [PostCompositionPredictionCandidate] {
        candidates.filter {
            // variation selectorを外す
            let normalized = String($0.text.unicodeScalars.filter { $0.value != 0xFE0F })
            // 1文字でもdenylistに含まれるものがあったらエラー
            return normalized.allSatisfy({!denylist.contains(String($0))})
        }

    }

    /// 確定直後に呼ぶ
    @MainActor func updatePostCompositionPredictionCandidates(candidate: Candidate) {
        let (options, denylist) = getConvertRequestOptionsForPrediction()
        var results = self.kanaKanjiConverter.requestPostCompositionPredictionCandidates(leftSideCandidate: candidate, options: options)
        results = self.cleaningEmojiPredictionCandidates(candidates: results, denylist: denylist)
        predictionManager.updateAfterComplete(candidate: candidate, textChangedCount: self.displayedTextManager.getTextChangedCount())
        if let updateResult {
            updateResult {
                $0.setPredictionResults(results)
            }
        }
    }

    /// 予測変換を選んだ後に呼ぶ
    @MainActor func postCompositionPredictionCandidateSelected(candidate: PostCompositionPredictionCandidate) {
        guard let lastUsedCandidate = predictionManager.getLastCandidate() else {
            return
        }
        self.kanaKanjiConverter.updateLearningData(lastUsedCandidate, with: candidate)
        let newCandidate = candidate.join(to: lastUsedCandidate)

        // 絵文字変換が無効になっている場合、予測変換からも絵文字を抜く
        let (options, denylist) = getConvertRequestOptionsForPrediction()
        var results = self.kanaKanjiConverter.requestPostCompositionPredictionCandidates(leftSideCandidate: newCandidate, options: options)
        results = self.cleaningEmojiPredictionCandidates(candidates: results, denylist: denylist)
        predictionManager.update(candidate: newCandidate, textChangedCount: self.displayedTextManager.getTextChangedCount())
        if let updateResult {
            updateResult {
                $0.setPredictionResults(results)
            }
        }
    }

    func resetPostCompositionPredictionCandidates() {
        if let updateResult {
            updateResult {
                $0.setPredictionResults([])
            }
        }
    }

    func resetPostCompositionPredictionCandidatesIfNecessary(textChangedCount: Int) {
        if predictionManager.shouldResetPrediction(textChangedCount: textChangedCount) {
            self.resetPostCompositionPredictionCandidates()
        }
    }

    /// `composingText`に入力されていた全体が変換された後に呼ばれる関数
    @MainActor private func conversionCompleted(candidate: Candidate) {
        // 予測変換を更新する
        self.updatePostCompositionPredictionCandidates(candidate: candidate)
    }

    /// - Parameter isWhole: 入力中の文字を残さずに確定したかどうか
    @MainActor private func updateLearningData(_ candidate: Candidate, isWhole: Bool) {
        if isWhole {
            self.learnCorrection(candidate)
        }
        var candidate = candidate
        // 学習しない候補も「直前の語」として残り、次の確定で一緒に覚えられてしまう
        if !candidate.isLearningTarget {
            candidate.data = []
        }
        self.kanaKanjiConverter.updateLearningData(candidate)
    }

    /// 先頭の候補から選び直した表記を覚え、直された句を忘れる
    @MainActor private func learnCorrection(_ candidate: Candidate) {
        @KeyboardSetting(.learningType) var learningType
        // 選択した文章の再変換では、読みが推定なので使わない
        guard learningType == .inputAndOutput, !self.isSelected, candidate.isLearningTarget,
              let shown = self.shownConversion, self.reads(candidate, as: shown.reading) else {
            return
        }
        if candidate.isSingleClause {
            // 予測を除いて先頭だった表記
            let converted = shown.original.first { self.reads($0, as: shown.reading) }?.text
            self.chosenWordStore.record(reading: shown.reading, shown: shown.top, converted: converted ?? shown.top, committed: candidate.text)
        } else if candidate.text != shown.top, self.chosenWordStore.word(for: shown.reading) == shown.top {
            // 複数の文節に直したのに、前に選び直した表記が先頭に戻らないようにする
            self.chosenWordStore.forget(reading: shown.reading)
        }
        // より上の候補を選んだときは、下の句は直されていない
        guard candidate.text != shown.top, var rejected = shown.first, candidate.text != rejected.text,
              !shown.textsAboveFirst.contains(candidate.text) else {
            return
        }
        let phrases = rejected.rejectedPhrases(committed: candidate.text)
        guard !phrases.isEmpty else {
            return
        }
        rejected.data = self.excludingDictionaryWords(phrases)
        if !rejected.data.isEmpty {
            self.kanaKanjiConverter.forgetMemory(rejected)
        }
    }

    /// 候補が、打ったとおりの読みの変換かどうか。「はし」の「橋」が誤字の訂正の「バシ」で並んでいても、辞書に「ハシ」があれば含める
    @MainActor private func reads(_ candidate: Candidate, as reading: String) -> Bool {
        if candidate.reads(as: reading) {
            return true
        }
        guard candidate.readsLoosely(as: reading), candidate.data.count == 1, var element = candidate.data.first else {
            return false
        }
        element.ruby = reading.toKatakana()
        return self.excludingDictionaryWords([element]).isEmpty
    }

    /// 付属の辞書とユーザ辞書にある語を除く
    @MainActor private func excludingDictionaryWords(_ elements: [DicdataElement]) -> [DicdataElement] {
        // 学習を混ぜずに引くため、変換中の変換器とは状態を分ける
        let converter = KanaKanjiConverter(dicdataStore: self.dicdataStore)
        converter.importDynamicUserDictionary(self.dynamicUserDictionary)
        let options = self.dictionaryOnlyOptions()
        return elements.filter { element in
            var composingText = ComposingText()
            composingText.insertAtCursorPosition(element.ruby.toHiragana(), inputStyle: .direct)
            converter.stopComposition()
            return !converter.requestCandidates(composingText, options: options).mainResults.contains {
                $0.data.count == 1 && $0.data[0].word == element.word && $0.data[0].ruby == element.ruby
            }
        }
    }

    @MainActor private func dictionaryOnlyOptions() -> ConvertRequestOptions {
        var options = self.getConvertRequestOptions()
        options.learningType = .nothing
        options.zenzaiMode = .off
        options.requireJapanesePrediction = .disabled
        options.requireEnglishPrediction = .disabled
        options.typoCorrectionMode = .disabled
        options.specialCandidateProviders = []
        return options
    }

    /// 「〜にしよう」と、前に選び直した表記を先頭に出す
    @MainActor private func reorder(_ candidates: [Candidate], inputData: ComposingText, language: KeyboardLanguage) -> [Candidate] {
        self.shownConversion = nil
        let reading = RelativeDateExpression.completingLastN(inputData.convertTarget)
        // 英単語は、文頭かどうかで大文字と小文字が変わるので固定しない
        guard !self.isSelected, language == .ja_JP, !reading.contains(where: { $0.isASCII && $0.isLetter }) else {
            return candidates
        }
        var candidates = VolitionalExpression.prioritizing(candidates, reading: reading, leftText: self.getSurroundingText().leftText)
        let original = candidates
        @KeyboardSetting(.learningType) var learningType
        if learningType != .nothing, let word = self.chosenWordStore.word(for: reading),
           let index = candidates.firstIndex(where: { $0.text == word && $0.readsLoosely(as: reading) }) {
            candidates.insert(candidates.remove(at: index), at: 0)
            // 「仕様」を選び直したことがあっても、「明日に」の後の「しよう」は動詞を先にする
            candidates = VolitionalExpression.prioritizing(candidates, reading: reading, leftText: self.getSurroundingText().leftText)
        }
        guard let top = candidates.first?.text else {
            return candidates
        }
        let first = candidates.firstIndex { $0.reads(as: reading) }
        self.shownConversion = ShownConversion(
            reading: reading,
            top: top,
            original: original,
            first: first.map { candidates[$0] },
            textsAboveFirst: Set(candidates.prefix(first ?? 0).map(\.text))
        )
        return candidates
    }

    /// 変換を選択した場合に呼ばれる
    @MainActor func complete(candidate: Candidate) {
        self.updateLog(candidate: candidate)
        self.composingText.prefixComplete(composingCount: candidate.composingCount)
        self.displayedTextManager.updateComposingText(composingText: self.composingText, completedPrefix: candidate.text, isSelected: self.isSelected)
        self.updateLearningData(candidate, isWhole: self.composingText.isEmpty)
        guard !self.composingText.isEmpty else {
            // ここで入力を停止する
            self.stopComposition()
            self.conversionCompleted(candidate: candidate)
            return
        }
        self.isSelected = false
        self.kanaKanjiConverter.setCompletedData(candidate)

        if liveConversionEnabled {
            self.liveConversionManager.updateAfterFirstClauseCompletion()
        }
        self.setResult()
    }

    @MainActor func prepareRestoration(completing candidate: Candidate) -> Bool {
        guard !self.isSelected else {
            self.compositionRestoration = nil
            return false
        }
        self.compositionRestoration = .init(composingText: self.composingText, committedText: candidate.text)
        return true
    }

    @MainActor func restoreComposition() {
        guard let restoration = self.compositionRestoration else {
            return
        }
        self.compositionRestoration = nil
        let manager = self.displayedTextManager
        guard !self.isSelected, (manager.selectedText ?? "").isEmpty else {
            return
        }
        let remaining = manager.displayedLiveConversionText ?? self.composingText.convertTarget
        let cursorPosition = manager.displayedLiveConversionText?.count ?? self.composingText.convertTargetCursorPosition
        guard (manager.documentContextBeforeInput() ?? "").hasSuffix(restoration.committedText + remaining.prefix(cursorPosition)) else {
            return
        }
        manager.moveCursor(count: remaining.count - cursorPosition)
        let shownText = restoration.committedText + remaining
        guard (manager.documentContextBeforeInput() ?? "").hasSuffix(shownText) else {
            self.stopComposition()
            return
        }
        let deletedText = manager.deleteBackwardRecordingText(matching: shownText)
        self.stopComposition()
        guard deletedText == shownText else {
            manager.insertText(deletedText)
            return
        }
        self.composingText = restoration.composingText
        self.setResult()
    }

    /// 候補に付いている、確定した後のカーソルの移動。変換器は「［］」や「“”」などのカッコの組には付けないので補う
    func cursorActions(of candidate: Candidate) -> [ActionType] {
        candidate.actions.isEmpty ? ActionType.cursorActions(afterInserting: candidate.text) : candidate.actions.map(\.action)
    }

    /// 確定した直後に行う、カーソルの移動。未確定が残っているときは、残りの中で動いてしまうので行わない
    @MainActor func cursorActions(afterCompleting candidate: Candidate) -> [ActionType] {
        self.composingText.isEmpty ? self.cursorActions(of: candidate) : []
    }

    @MainActor
    func completeAndStartNewComposition(candidate: Candidate, with text: String, simpleInsert: Bool = false, inputStyle: InputStyle) -> Bool {
        // カーソルを動かす候補では、確定して動かした後の位置に、続きの文字を入れる
        guard !self.isSelected, self.cursorActions(of: candidate).isEmpty, !self.shouldDirectInsert(text: text, simpleInsert: simpleInsert) else {
            return false
        }

        self.updateLog(candidate: candidate)
        var composingText = self.composingText
        composingText.prefixComplete(composingCount: candidate.composingCount)
        self.updateLearningData(candidate, isWhole: composingText.isEmpty)

        if composingText.isEmpty {
            self.liveConversionManager.stopComposition()
            self.kanaKanjiConverter.stopComposition()
            self.conversionCompleted(candidate: candidate)
        } else {
            self.kanaKanjiConverter.setCompletedData(candidate)
            if liveConversionEnabled {
                self.liveConversionManager.updateAfterFirstClauseCompletion()
            }
        }

        self.isSelected = false
        composingText.insertAtCursorPosition(text, inputStyle: inputStyle)
        self.composingText = composingText
        self.displayedTextManager.updateComposingText(completedPrefix: candidate.text, composingText: composingText, newLiveConversionText: nil)
        self.setResult()
        return true
    }

    /// 入力を停止する。DisplayedTextには特に何もしない。
    @MainActor func stopComposition() {
        self.cancelTypoCorrection()
        self.shownConversion = nil
        self.convertedInput = nil
        self.currentSentenceConversion?.reset()
        self.composingText.stopComposition()
        self.displayedTextManager.stopComposition()
        self.liveConversionManager.stopComposition()
        self.kanaKanjiConverter.stopComposition()

        self.isSelected = false

        if let updateResult {
            updateResult {
                $0.setResults([])
            }
        }

        @KeyboardSetting(.liveConversion) var liveConversion

        self.displayedTextManager.updateSettings(isLiveConversionEnabled: liveConversion)
    }

    @MainActor func closeKeyboard() {
        debug("closeKeyboard: キーボードが閉じます")
        self.failedResetIdentifier = nil
        self.kanaKanjiConverter.commitUpdateLearningData()
        // 開いていない間に、別のアプリで開いたキーボードが変えることがある
        self.chosenWordStore.discardCache()
        self.kanaKanjiConverter.updateUserDictionaryURL(Self.sharedContainerURL, forceReload: true)
        // 検索欄の未確定は、proxyを外すと本文へ向かうので先に終える
        if self.displayedTextManager.isEditingInKeyboardTextField {
            self.stopComposition()
        }
        self.displayedTextManager.closeKeyboard()
        _ = self.enter()
        // カーソルより後ろの未確定が、次の入力欄へ残らないようにする
        self.stopComposition()
        self.typoConverter = nil
    }

    /// 「現在入力中として表示されている文字列で確定する」というセマンティクスを持った操作である。
    /// - parameters:
    ///  - shouldModifyDisplayedText: DisplayedTextを操作して良いか否か。`textDidChange`などの場合は操作してはいけない。
    @MainActor func enter(shouldModifyDisplayedText: Bool = true, requireSetResult: Bool = true) -> [ActionType] {
        // selectedの場合、単に変換を止める
        if isSelected {
            self.stopComposition()
            return []
        }
        if self.composingText.isEmpty {
            return []
        }
        var candidate: Candidate
        if liveConversionEnabled, let _candidate = liveConversionManager.lastUsedCandidate {
            candidate = _candidate
        } else {
            let composingText = self.composingText.prefixToCursorPosition()
            candidate = Candidate(
                text: composingText.convertTarget,
                value: -18,
                composingCount: .inputCount(composingText.input.count),
                lastMid: MIDData.一般.mid,
                data: [
                    DicdataElement(
                        word: composingText.convertTarget,
                        ruby: composingText.convertTarget.toKatakana(),
                        cid: CIDData.固有名詞.cid,
                        mid: MIDData.一般.mid,
                        value: -18
                    ),
                ]
            )
        }
        let actions = self.kanaKanjiConverter.getAppropriateActions(candidate)
        candidate.withActions(actions)
        candidate.parseTemplate()
        self.updateLog(candidate: candidate)
        if shouldModifyDisplayedText {
            self.composingText.prefixComplete(composingCount: candidate.composingCount)
            self.displayedTextManager.updateComposingText(composingText: self.composingText, completedPrefix: candidate.text, isSelected: self.isSelected)
        }
        if #available(iOS 27.0, *), !shouldModifyDisplayedText {
            // iOS 27以降では、ホスト側の変更後は表示を再更新せず入力状態だけを終了する。
            self.stopComposition()
        } else if self.displayedTextManager.composingText.isEmpty {
            self.stopComposition()
            self.conversionCompleted(candidate: candidate)
        } else if requireSetResult {
            self.setResult()
        }
        return self.cursorActions(afterCompleting: candidate)
    }

    @MainActor func insertMainDisplayText(_ text: String) {
        self.displayedTextManager.insertMainDisplayText(text)
    }

    @MainActor func deleteSelection() {
        // 選択部分を削除する
        self.displayedTextManager.deleteBackward(count: 1)
        // 状態をリセットする
        self.composingText.stopComposition()
        self.kanaKanjiConverter.stopComposition()
        self.isSelected = false
    }

    /// テキスト入力を扱う関数
    /// - Parameters:
    ///   - text: 入力される関数
    ///   - requireSetResult: `View`のアップデートを、この呼び出しで実施するべきか。この後さらに別の呼び出しを行う場合は、`false`にする。
    ///   - simpleInsert: `ComposingText`を作るのではなく、直接文字を入力し、変換候補を表示しない。
    ///   - inputStyle: 入力スタイル
    @MainActor func input(text: String, requireSetResult: Bool = true, simpleInsert: Bool = false, inputStyle: InputStyle) {
        // 直接入力の条件
        if self.shouldDirectInsert(text: text, simpleInsert: simpleInsert) {
            self.insertDirectly(text)
            return
        }
        // 直接入力にならない場合はまず選択部分を削除する
        if self.isSelected {
            // 選択部分を削除する
            self.deleteSelection()
        }
        if self.confirmsEnglish, !self.isTypingConfirmedEnglish {
            self.displayPendingInput()
            self.confirmDisplayedText()
        }
        self.composingText.insertAtCursorPosition(text, inputStyle: inputStyle)
        debug("Input Manager input:", composingText)
        if requireSetResult {
            // 変換を実施する
            self.setResult()
        }
    }

    @discardableResult
    @MainActor func insertDirectly(_ text: String) -> String {
        self.confirmDisplayedText()
        let contextBeforeInsertion = self.displayedTextManager.documentContextBeforeInput() ?? ""
        self.displayedTextManager.insertText(text)
        return contextBeforeInsertion
    }

    @MainActor func displayPendingInput() {
        if !self.isSelected, self.displayedTextManager.composingText != self.composingText {
            self.setResult()
        }
    }

    @MainActor private func confirmDisplayedText() {
        // 必要に応じて確定する。文字の途中にカーソルがあるときは、前半だけの確定にせず、表示のまま全体を終える
        if !self.isSelected, self.composingText.convertTargetCursorPosition == self.composingText.convertTarget.count {
            _ = self.enter()
        } else {
            self.stopComposition()
        }
    }

    @MainActor private func shouldDirectInsert(text: String, simpleInsert: Bool) -> Bool {
        simpleInsert
            || text == "\n"
            || text == " " || text == "　" || text == "\t" || text == "\0"
            || self.keyboardLanguage == .none
    }

    /// テキストの進行方向に削除する
    /// `ab|c → ab|`のイメージ
    @MainActor func deleteForward(count: Int, requireSetResult: Bool = true) {
        if count < 0 {
            return
        }

        guard !self.composingText.isEmpty else {
            self.displayedTextManager.deleteForward(count: count)
            return
        }

        self.composingText.deleteForwardFromCursorPosition(count: count)
        debug("Input Manager deleteForward: ", composingText)

        if requireSetResult {
            // 変換を実施する
            self.setResult()
        }
    }

    /// テキストの進行方向と逆に削除する
    /// `ab|c → a|c`のイメージ
    /// - Parameters:
    ///   - convertTargetCount: `convertTarget`の文字数。`displayedText`の文字数ではない。
    ///   - requireSetResult: `setResult()`の呼び出しを要求するか。
    @MainActor func deleteBackward(convertTargetCount: Int, requireSetResult: Bool = true) {
        if convertTargetCount == 0 {
            return
        }
        // 選択状態ではオール削除になる
        // 再変換しない選択ではisSelectedが立たないので、選択文字列も見る
        if self.isSelected || (self.composingText.isEmpty && !(self.displayedTextManager.selectedText ?? "").isEmpty) {
            // 選択部分を削除する
            self.displayedTextManager.deleteBackward(count: 1)
            // 変換をリセットする
            self.stopComposition()
            return
        }
        // 条件
        if convertTargetCount < 0 {
            self.deleteForward(count: abs(convertTargetCount), requireSetResult: requireSetResult)
            return
        }
        guard !self.composingText.isEmpty else {
            self.displayedTextManager.deleteBackward(count: convertTargetCount)
            return
        }

        self.composingText.deleteBackwardFromCursorPosition(count: convertTargetCount)
        debug("Input Manager deleteBackword: ", composingText)

        if requireSetResult {
            // 変換を実施する
            self.setResult()
        }
    }

    /// 特定の文字まで削除する
    ///  - returns: 削除した文字列
    @MainActor func smoothDelete(to nexts: [Character] = ["、", "。", "！", "？", ".", ",", "．", "，", "\n"], requireSetResult: Bool = true) -> String {
        // 選択状態ではオール削除になる
        if let selectedText = self.deleteSelectedText() {
            return selectedText
        }
        // 入力中の場合
        if !self.composingText.isEmpty {
            // この実装は、ライブ変換時はカーソルより右に文字列が存在しないことが保証されているために有効になっている。
            let targetText = self.displayedTextManager.displayedLiveConversionText ?? String(self.composingText.convertTargetBeforeCursor)
            // カーソルより前を全部消す
            self.composingText.deleteBackwardFromCursorPosition(count: self.composingText.convertTargetCursorPosition)
            // 文字がもうなかった場合、ここで全て削除して終了
            if self.composingText.isEmpty {
                // 全て削除する
                self.displayedTextManager.updateComposingText(composingText: self.composingText, newLiveConversionText: nil)
                self.stopComposition()
                return targetText
            }
            // 残った文字列を変換できるように、カーソルを末尾に移動する
            self.moveCursor(count: self.composingText.convertTarget.count, requireSetResult: requireSetResult)
            return targetText
        }

        var deletedCount = 0
        var targetText = ""
        while let last = self.displayedTextManager.documentContextBeforeInput()?.last {
            if nexts.contains(last) {
                break
            } else {
                let context = self.displayedTextManager.surroundingContext()
                self.displayedTextManager.deleteBackward(count: 1)
                // ホストが削除を受け付けないと終わらなくなる
                if context == self.displayedTextManager.surroundingContext() {
                    return targetText
                }
                targetText.insert(last, at: targetText.startIndex)
                deletedCount += 1
            }
        }
        if deletedCount == 0 {
            if let last = self.displayedTextManager.documentContextBeforeInput()?.last {
                targetText.insert(last, at: targetText.startIndex)
            }
            self.displayedTextManager.deleteBackward(count: 1)
        }
        return targetText
    }

    /// カーソルの前の1文節を削除する。
    ///  - returns: 削除した文字列と、それが入力中の読みだったかどうか
    @MainActor func deleteBunsetsu(requireSetResult: Bool = true) -> (text: String, wasComposing: Bool) {
        if let selectedText = self.deleteSelectedText() {
            return (selectedText, false)
        }
        if !self.composingText.isEmpty {
            let before = String(self.composingText.convertTargetBeforeCursor)
            // ライブ変換をしているときは、画面に見えている変換の文節に合わせる
            let count = min(before.count, self.liveConversionManager.clauses(convertTarget: before)?.last?.readingCount ?? BunsetsuBoundary.trailingCount(in: before))
            self.deleteBackward(convertTargetCount: count, requireSetResult: requireSetResult)
            return (String(before.suffix(count)), true)
        }
        let count = BunsetsuBoundary.trailingCount(in: self.displayedTextManager.documentContextBeforeInput() ?? "")
        guard count > 0 else {
            // 行の先頭などで前の文字列が見えないときも、1文字の削除は試す
            self.displayedTextManager.deleteBackward(count: 1)
            return ("", false)
        }
        return (self.displayedTextManager.deleteBackwardRecordingText(count: count), false)
    }

    /// 削除キーを左へ滑らせたときに消せる範囲。カーソルに近い順に並べる。
    /// 選択しているときは選択した文字列、入力中は入力中の文字だけを範囲にする。
    @MainActor func slidingDeletionScope() -> (units: [SlidingDeletionUnit], isSelection: Bool) {
        if let selectedText = self.textToDeleteAsSelection {
            return (selectedText.isEmpty ? [] : [.init(displayText: selectedText, source: selectedText)], true)
        }
        guard !self.composingText.isEmpty else {
            return (SlidingDeletionUnit.units(in: self.displayedTextManager.documentContextBeforeInput() ?? ""), false)
        }
        let before = String(self.composingText.convertTargetBeforeCursor)
        // ライブ変換をしているときは、画面に見えている変換の文節に合わせる
        guard self.displayedTextManager.displayedLiveConversionText != nil,
              let clauses = self.liveConversionManager.clauses(convertTarget: before) else {
            return (SlidingDeletionUnit.units(in: before), false)
        }
        var rest = before
        let units = clauses.reversed().map { clause in
            let source = String(rest.suffix(clause.readingCount))
            rest.removeLast(source.count)
            return SlidingDeletionUnit(displayText: clause.text, source: source)
        }
        return (units, false)
    }

    /// 滑らせて選んだ、先頭から`count`個の範囲を削除する。
    /// 末尾だけを比べると、同じ文字が続くときに変化を見落とすので、範囲の全体を比べる。
    ///  - returns: 削除した文字列と、それが入力中の読みだったかどうか
    @MainActor func deleteBySliding(_ units: [SlidingDeletionUnit], count: Int) -> (text: String, wasComposing: Bool) {
        let text = units.prefix(count).reversed().map(\.source).joined()
        // ライブ変換の表記と区切りは後から変わることがあるので、読みで比べる
        let current = self.slidingDeletionScope().units
        guard !text.isEmpty, current.reversed().map(\.source).joined() == units.reversed().map(\.source).joined() else {
            return ("", false)
        }
        if let selectedText = self.deleteSelectedText() {
            return (selectedText, false)
        }
        if !self.composingText.isEmpty {
            self.deleteBackward(convertTargetCount: text.count)
            return (text, true)
        }
        return (self.displayedTextManager.deleteBackwardRecordingText(count: text.count), false)
    }

    /// 選択しているときに、削除で消える文字列。選択していなければnil
    /// 再変換しない選択ではisSelectedが立たないので、選択文字列も見る
    @MainActor private var textToDeleteAsSelection: String? {
        let selectedText = self.displayedTextManager.selectedText ?? ""
        guard self.isSelected || !selectedText.isEmpty else {
            return nil
        }
        return selectedText.isEmpty ? self.composingText.convertTarget : selectedText
    }

    /// 選択しているときだけ削除して、画面で選択していた文字列を返す
    @MainActor func deleteSelectedText() -> String? {
        guard let targetText = self.textToDeleteAsSelection else {
            return nil
        }
        self.displayedTextManager.deleteBackward(count: 1)
        self.stopComposition()
        return targetText
    }

    /// テキストの進行方向に、特定の文字まで削除する
    /// 入力中はカーソルから右側を全部消す
    @MainActor func smoothDeleteForward(to nexts: [Character] = ["、", "。", "！", "？", ".", ",", "．", "，", "\n"], requireSetResult: Bool = true) -> String {
        // 選択状態ではオール削除になる
        if let selectedText = self.deleteSelectedText() {
            return selectedText
        }
        // 入力中の場合
        if !self.composingText.isEmpty {
            // TODO: Check implementation of `requireSetResult`
            // count文字消せるのは自明なので、返り値は無視できる
            let targetText = self.composingText.convertTarget.suffix(self.composingText.convertTarget.count - self.composingText.convertTargetCursorPosition)
            self.composingText.deleteForwardFromCursorPosition(count: self.composingText.convertTarget.count - self.composingText.convertTargetCursorPosition)
            // 文字がもうなかった場合
            if self.composingText.isEmpty {
                // 全て削除する
                self.displayedTextManager.updateComposingText(composingText: self.composingText, newLiveConversionText: nil)
                self.stopComposition()
            }
            // setResultを呼ばない(カーソル右側の文字列は変換対象にならないため)
            return String(targetText)
        }

        var deletedCount = 0
        var targetText = ""
        while let first = self.displayedTextManager.documentContextAfterInput?.first {
            if nexts.contains(first) {
                break
            } else {
                let context = self.displayedTextManager.surroundingContext()
                self.displayedTextManager.deleteForward(count: 1)
                if context == self.displayedTextManager.surroundingContext() {
                    return targetText
                }
                targetText.append(first)
                deletedCount += 1
            }
        }
        if deletedCount == 0 {
            if let first = self.displayedTextManager.documentContextAfterInput?.first {
                targetText.append(first)
            }
            self.displayedTextManager.deleteForward(count: 1)
        }
        return targetText
    }

    /// テキストの進行方向と逆に、特定の文字までカーソルを動かす
    @MainActor func smartMoveCursorBackward(to nexts: [Character] = ["、", "。", "！", "？", ".", ",", "．", "，", "\n"], requireSetResult: Bool = true) {
        // 選択状態では左にカーソルを移動
        if isSelected {
            // 左にカーソルを動かす
            self.displayedTextManager.moveCursor(count: -1)
            self.stopComposition()
            return
        }
        self.stopConfirmedEnglish()
        // 入力中の場合
        if !composingText.isEmpty {
            if self.liveConversionEnabled {
                _ = self.enter()
                return
            }
            _ = self.composingText.moveCursorFromCursorPosition(count: -self.composingText.convertTargetCursorPosition)
            if requireSetResult {
                self.setResult()
            }
            return
        }

        var movedCount = 0
        while let last = displayedTextManager.documentContextBeforeInput()?.last {
            if nexts.contains(last) {
                break
            } else {
                let context = self.displayedTextManager.surroundingContext()
                self.displayedTextManager.moveCursor(count: -1)
                if context == self.displayedTextManager.surroundingContext() {
                    return
                }
                movedCount += 1
            }
        }
        if movedCount == 0 {
            self.displayedTextManager.moveCursor(count: -1)
        }
    }

    /// テキストの進行方向に、特定の文字までカーソルを動かす
    @MainActor func smartMoveCursorForward(to nexts: [Character] = ["、", "。", "！", "？", ".", ",", "．", "，", "\n"], requireSetResult: Bool = true) {
        // 選択状態では最も右にカーソルを移動
        if isSelected {
            self.displayedTextManager.moveCursor(count: 1)
            self.stopComposition()
            return
        }
        self.stopConfirmedEnglish()
        // 入力中の場合
        if !composingText.isEmpty {
            if self.liveConversionEnabled {
                _ = self.enter()
                return
            }
            _ = self.composingText.moveCursorFromCursorPosition(count: self.composingText.convertTarget.count - self.composingText.convertTargetCursorPosition)
            if requireSetResult {
                setResult()
            }
            return
        }

        var movedCount = 0
        while let first = displayedTextManager.documentContextAfterInput?.first {
            if nexts.contains(first) {
                break
            } else {
                let context = self.displayedTextManager.surroundingContext()
                self.displayedTextManager.moveCursor(count: 1)
                if context == self.displayedTextManager.surroundingContext() {
                    return
                }
                movedCount += 1
            }
        }
        if movedCount == 0 {
            self.displayedTextManager.moveCursor(count: 1)
        }
    }

    /// iOS16以上の仕様変更に対応するため追加されたAPI
    func adjustLeftString(_ left: String) -> String {
        var newLeft = left.components(separatedBy: "\n").last ?? ""
        if left.contains("\n") && newLeft.isEmpty {
            newLeft = "\n"
        }
        return newLeft
    }

    /// クリップボードの文字列をペーストする
    @MainActor func paste() {
        let text = (UIPasteboard.general.strings ?? []).joined(separator: " ")
        guard !text.isEmpty else {
            return
        }
        if isSelected {
            // 選択部分を削除する
            self.deleteSelection()
        }
        self.input(text: text, simpleInsert: true, inputStyle: .direct)
    }

    /// 文字のreplaceを実施する
    /// `changeCharacter`を`CustardKit`で扱うためのAPI。
    /// キーボード経由でのみ実行される。
    @MainActor func replaceLastCharacters(table: [String: String], requireSetResult: Bool = true, inputStyle: InputStyle) {
        debug(table, composingText, isSelected)
        if isSelected {
            if let replace = table[self.composingText.convertTarget] {
                // 選択部分を削除する
                self.deleteSelection()
                // 入力を実行する
                self.input(text: replace, simpleInsert: true, inputStyle: .direct)
            }
            return
        }
        let counts: (max: Int, min: Int) = table.keys.reduce(into: (max: 0, min: .max)) {
            $0.max = max($0.max, $1.count)
            $0.min = min($0.min, $1.count)
        }
        // 入力状態の場合、入力中のテキストの範囲でreplaceを実施する。
        if !composingText.isEmpty {
            let leftside = composingText.convertTargetBeforeCursor
            var found = false
            for count in (counts.min...counts.max).reversed() where count <= composingText.convertTargetCursorPosition {
                if let replace = table[String(leftside.suffix(count))] {
                    // deleteとinputを効率的に行うため、setResultを要求しない (変換を行わない)
                    self.deleteBackward(convertTargetCount: leftside.suffix(count).count, requireSetResult: false)
                    // ここで変換が行われる。内部的には差分管理システムによって「置換」の場合のキャッシュ変換が呼ばれる。
                    self.input(text: replace, requireSetResult: requireSetResult, inputStyle: inputStyle)
                    found = true
                    break
                }
            }
            if !found && requireSetResult {
                self.setResult()
            }
            return
        }
        // 言語の指定がない場合は、入力中のテキストの範囲でreplaceを実施する。
        if keyboardLanguage == .none {
            // 選択中の削除は選択範囲を消すので、選択した文字列そのものだけを置き換える
            if let selectedText = displayedTextManager.selectedText, !selectedText.isEmpty {
                if let replace = table[selectedText] {
                    self.displayedTextManager.deleteBackward(count: 1)
                    self.displayedTextManager.insertText(replace)
                }
                return
            }
            let leftside = displayedTextManager.documentContextBeforeInput() ?? ""
            for count in (counts.min...counts.max).reversed() where count <= leftside.count {
                if let replace = table[String(leftside.suffix(count))] {
                    self.displayedTextManager.deleteBackward(count: count)
                    self.displayedTextManager.insertText(replace)
                    break
                }
            }
        }
    }

    /// カーソル左側の1文字を変更する関数
    /// ひらがなの場合は小書き・濁点・半濁点化し、英字・ギリシャ文字・キリル文字の場合は大文字・小文字化する
    @MainActor func changeCharacter(behavior: ReplaceBehavior, requireSetResult: Bool = true, inputStyle: InputStyle) {
        if self.isSelected {
            return
        }
        guard let char = self.composingText.convertTargetBeforeCursor.last else {
            return
        }
        let changed = ReplaceBehaviorManager.apply(replaceBehavior: behavior, to: char)
        // 同じ文字の場合は無視する
        if Character(changed) == char {
            return
        }
        // deleteとinputを効率的に行うため、setResultを要求しない (変換を行わない)
        self.deleteBackward(convertTargetCount: 1, requireSetResult: false)
        // inputの内部でsetResultが発生する
        self.input(text: changed, requireSetResult: requireSetResult, inputStyle: inputStyle)
    }

    /// キーボード経由でのカーソル移動
    @MainActor func moveCursor(count: Int, requireSetResult: Bool = true) {
        if count == 0 {
            return
        }
        if self.isSelected {
            // 向きの側へ動かして選択を解除する
            self.displayedTextManager.moveCursor(count: count < 0 ? -1 : 1)
            // 解除する
            self.stopComposition()
            return
        }
        self.stopConfirmedEnglish()
        // 入力中の文字が空の場合は普通に動かす
        if composingText.isEmpty {
            self.displayedTextManager.moveCursor(count: count)
            return
        }
        if self.liveConversionEnabled {
            _ = self.enter()
            return
        }

        debug("Input Manager moveCursor:", composingText, count)

        _ = self.composingText.moveCursorFromCursorPosition(count: count)
        if count != 0 && requireSetResult {
            setResult()
        }
    }

    @MainActor private func stopConfirmedEnglish() {
        if !self.composingText.isEmpty, self.isTypingConfirmedEnglish {
            self.displayPendingInput()
            self.stopComposition()
        }
    }

    @MainActor private var showsCursorBarAutomatically: Bool {
        @KeyboardSetting(.displayCursorBarAutomatically) var displayCursorBarAutomatically
        @KeyboardSetting(.usesSlideCursorMode) var usesSlideCursorMode
        return displayCursorBarAutomatically && !usesSlideCursorMode
    }

    /// ユーザがキーボードを経由せずにカーソルを何かした場合の後処理を行う関数。
    ///  - note: この関数をユーティリティとして用いてはいけない。
    @MainActor func userMovedCursor(count: Int) -> [ActionType] {
        debug("userによるカーソル移動を検知、今の位置は\(composingText.convertTargetCursorPosition)、動かしたオフセットは\(count)")
        // 選択しているテキストがある場合はリザルトバーを表示する
        if self.isSelected {
            // リザルトバーを表示する
            return [.setCursorBar(.off), .setTabBar(.off)]
        }
        // 入力テキストなし
        if self.composingText.isEmpty {
            return showsCursorBarAutomatically ? [.setCursorBar(.on)] : []
        }
        if liveConversionEnabled || isTypingConfirmedEnglish {
            // 移動先で差分編集すると本文を壊すので、ここで入力を終える
            self.stopComposition()
            return showsCursorBarAutomatically ? [.setCursorBar(.on)] : []
        }
        let actualCount = composingText.moveCursorFromCursorPosition(count: count)
        _ = self.displayedTextManager.updateComposingText(composingText: self.composingText, userMovedCount: count, adjustedMovedCount: actualCount)
        setResult()
        return [.setCursorBar(.off), .setTabBar(.off)]
    }

    /// ユーザが行を跨いでカーソルを動かした場合に利用する
    @MainActor func userJumpedCursor() -> [ActionType] {
        if self.composingText.isEmpty {
            return showsCursorBarAutomatically ? [.setCursorBar(.on)] : []
        }
        self.stopComposition()
        return []
    }

    /// ユーザがキーボードを経由せずカットした場合の処理
    @MainActor func userCutText(text: String) {
        self.stopComposition()
    }

    @MainActor func forgetMemory(_ candidate: Candidate) {
        self.kanaKanjiConverter.forgetMemory(candidate)
        self.chosenWordStore.forget(word: candidate.text)
    }

    @MainActor func importDynamicUserDictionary(_ userDictionary: [DicdataElement]) {
        self.dynamicUserDictionary = userDictionary
        self.kanaKanjiConverter.importDynamicUserDictionary(userDictionary)
    }

    // Reference: https://teratail.com/questions/57039?link=qa_related_pc
    func getReadingFromSystemAPI(_ text: String) -> String {
        let inputText = text as NSString
        let outputText = NSMutableString()

        // トークナイザ
        let tokenizer: CFStringTokenizer = CFStringTokenizerCreate(
            kCFAllocatorDefault,
            inputText as CFString,
            CFRangeMake(0, inputText.length),
            kCFStringTokenizerUnitWordBoundary,
            CFLocaleCopyCurrent()
        )

        // 形態素解析した結果を順に得る
        var tokenType: CFStringTokenizerTokenType = CFStringTokenizerGoToTokenAtIndex(tokenizer, 0)
        while tokenType.rawValue != 0 {
            let range = CFStringTokenizerGetCurrentTokenRange(tokenizer)
            let original = inputText.substring(with: NSRange(location: range.location, length: range.length))
            if original.isEnglishSentence {
                outputText.append(original)
            } else if let romaji = CFStringTokenizerCopyCurrentTokenAttribute(tokenizer, kCFStringTokenizerAttributeLatinTranscription) as? NSString {
                // ローマ字をまず得て、そのあとでカタカナにする
                let reading: NSMutableString = romaji.mutableCopy() as! NSMutableString  // swiftlint:disable:this force_cast
                CFStringTransform(reading as CFMutableString, nil, kCFStringTransformLatinKatakana, false)
                outputText.append(reading as String)
            } else {
                // タイ語の文字など扱えない文字が入ってくるとここに来うる
                outputText.append(original)
            }
            tokenType = CFStringTokenizerAdvanceToNextToken(tokenizer)
        }
        return (outputText as String).toHiragana()
    }

    // ユーザが文章を選択した場合、その部分を入力中であるとみなす(再変換)
    @MainActor func userSelectedText(text: String, lengthLimit: Int) {
        // 表示側に前の未確定が残ると、次の差分編集で選択の左まで消える
        self.stopComposition()
        // 文字がない場合
        if text.isEmpty
            // 文字数が多すぎる場合
            || text.count > lengthLimit
            // httpで始まる場合
            || text.hasPrefix("http")
            // 扱いにくい文字を含む場合
            || text.contains("\n") || text.contains("\r") || text.contains(" ") || text.contains("\t") {
            // setResultは空文字の挿入で選択を消しうるので呼ばない。候補はstopCompositionで消えている
            updateResult? { $0.resetSupplementaryCandidates() }
            return
        }
        // 過去のログを見て、再変換に利用する
        let ruby = getReadingFromSystemAPI(self.getRubyIfPossible(text: text) ?? text)
        self.composingText.insertAtCursorPosition(ruby, inputStyle: .direct)

        self.isSelected = true
        self.setResult()
    }

    /// 選択を解除した場合、Compositionをリセットする
    @MainActor func userDeselectedText() {
        self.stopComposition()
    }

    /// 変換し、学習の消去が要求されていれば消去してから変換し直す
    @MainActor private func requestCandidatesResettingMemoryIfNeeded(_ inputData: ComposingText, options: ConvertRequestOptions) -> ConversionResult {
        let results = self.kanaKanjiConverter.requestCandidates(inputData, options: options)
        // 変換器が学習の保存先を知るのは、文字のある変換を一度通したあと
        guard !inputData.convertTarget.isEmpty, let identifier = MemoryResetCondition.pendingResetIdentifier(), identifier != self.failedResetIdentifier else {
            return results
        }
        self.kanaKanjiConverter.resetMemory()
        if LearningMemoryStorage.removeAll(in: Self.memoryDirectoryURL) {
            MemoryResetCondition.markFinished(identifier)
        } else {
            self.failedResetIdentifier = identifier
            self.notifyLearningResetFailure?()
        }
        self.chosenWordStore.discardCache()
        // 消去前の学習を含む途中結果を捨てる
        self.kanaKanjiConverter.stopComposition()
        return self.kanaKanjiConverter.requestCandidates(inputData, options: options)
    }

    /// 変換リクエストを送信し、結果をDisplayed Textにも反映する関数
    @MainActor func setResult() {
        let inputData = composingText.prefixToCursorPosition()
        debug("InputManager.setResult: value to be input", inputData)
        self.cancelTypoCorrection()
        self.showResults(self.convert(inputData))
        self.searchTypoCorrection(of: inputData)
        if self.updateResult != nil, inputData.convertTarget == "えもじ", #available(iOS 26, *) {
            self.triggerFoundationModelEmojiSuggestion(for: inputData)
        }
    }

    @MainActor private func cancelTypoCorrection() {
        self.typoCorrectionTask?.cancel()
        self.typoCorrectionTask = nil
        self.typoCorrection = nil
    }

    @MainActor private func searchTypoCorrection(of inputData: ComposingText) {
        guard !self.isSelected, self.keyboardLanguage == .ja_JP, !inputData.isEmpty,
              let converted = self.convertedInput, converted.inputData == inputData, self.composingText.prefixToCursorPosition() == inputData else {
            return
        }
        let shown = converted.results.mainResults.first { $0.reads(as: inputData.convertTarget) }
        self.typoCorrectionTask = Task(priority: .utility) { [weak self] in
            try? await Task.sleep(for: .milliseconds(120))
            guard !Task.isCancelled, let options = self?.prepareTypoConverter() else {
                return
            }
            let corrector = TypoCorrector { [weak self] in self?.plainConversion(of: $0, options: options) }
            guard var candidate = await corrector.correction(of: inputData.input, shown: shown)?.candidate, !Task.isCancelled, let self else {
                return
            }
            candidate.composingCount = .inputCount(inputData.input.count)
            self.typoCorrection = .init(inputData: inputData, candidate: candidate)
            self.updateShownResults()
        }
    }

    @MainActor private func prepareTypoConverter() -> ConvertRequestOptions {
        let converter = self.typoConverter ?? KanaKanjiConverter(dicdataStore: self.dicdataStore)
        self.typoConverter = converter
        converter.importDynamicUserDictionary(self.dynamicUserDictionary)
        var options = self.dictionaryOnlyOptions()
        options.N_best = 1
        return options
    }

    @MainActor private func plainConversion(of reading: String, options: ConvertRequestOptions) -> Candidate? {
        guard let typoConverter else {
            return nil
        }
        var composingText = ComposingText()
        composingText.insertAtCursorPosition(reading, inputStyle: .direct)
        typoConverter.stopComposition()
        return typoConverter.requestCandidates(composingText, options: options).mainResults.first { $0.reads(as: reading) }
    }

    @MainActor func waitForTypoCorrection() async {
        await self.typoCorrectionTask?.value
    }

    @MainActor private func insertingTypoCorrection(into candidates: [Candidate], inputData: ComposingText) -> [Candidate] {
        guard let typoCorrection, typoCorrection.inputData == inputData, !candidates.prefix(2).contains(where: { $0.text == typoCorrection.candidate.text }) else {
            return candidates
        }
        var candidates = candidates.filter { $0.text != typoCorrection.candidate.text }
        candidates.insert(typoCorrection.candidate, at: min(1, candidates.count))
        return candidates
    }

    @MainActor private func convert(_ inputData: ComposingText) -> ConvertedInput {
        let options = self.getConvertRequestOptions(inputStylePreference: inputData.input.last?.inputStyle)
        debug("InputManager.convert: options", options)
        let results = self.requestCandidatesResettingMemoryIfNeeded(inputData, options: options)
        let converted = ConvertedInput(inputData: inputData, results: results, language: self.keyboardLanguage)
        self.convertedInput = converted
        self.hasPostponedSentenceUpdate = false
        return converted
    }

    @MainActor func applyPostponedSentenceUpdate() {
        guard self.hasPostponedSentenceUpdate else {
            return
        }
        self.hasPostponedSentenceUpdate = false
        self.sentencesDidUpdate()
    }

    /// 裏で作っていた文ができたときに、候補とライブ変換の表示に反映する
    @MainActor private func sentencesDidUpdate() {
        self.updateShownResults(reconvertsIfUnavailable: true)
    }

    @MainActor private func updateShownResults(reconvertsIfUnavailable: Bool = false) {
        guard let converted = self.convertedInput, converted.inputData == self.composingText.prefixToCursorPosition(), !converted.inputData.isEmpty else {
            return
        }
        // 候補を選んでいる間は、並びを変えない
        var isSelecting = false
        self.updateResult? { isSelecting = $0.getSelectedCandidate() != nil }
        guard !isSelecting else {
            return
        }
        guard !self.isPressingCandidate() else {
            self.hasPostponedSentenceUpdate = true
            return
        }
        if reconvertsIfUnavailable, self.sentenceConversion.isUnavailable, converted.language == self.keyboardLanguage {
            self.showResults(self.convert(converted.inputData), isUpdate: true)
        } else {
            self.showResults(converted, isUpdate: true)
        }
    }

    /// 裏の変換が終わり、結果を反映するまで待つ
    @MainActor func waitForSentences() async {
        await self.currentSentenceConversion?.waitUntilFinished()
    }

    /// 変換器の結果に、モデルが作った文を加えて表示する
    /// - Parameter isUpdate: 入力は変わらず、モデルの文だけが変わったかどうか
    @MainActor private func showResults(_ converted: ConvertedInput, isUpdate: Bool = false) {
        let inputData = converted.inputData
        var results = converted.results
        results.mainResults = self.reorder(self.addingSentences(to: results.mainResults, inputData: inputData, language: converted.language), inputData: inputData, language: converted.language)

        // 表示を更新する
        if !self.isSelected {
            if liveConversionEnabled {
                let liveConversionText = self.liveConversionManager.updateWithNewResults(inputData, results.mainResults, firstClauseResults: results.firstClauseResults, convertTargetCursorPosition: inputData.convertTargetCursorPosition, convertTarget: inputData.convertTarget)
                if !isUpdate {
                    self.displayedTextManager.updateComposingText(composingText: self.composingText, newLiveConversionText: liveConversionText)
                } else if liveConversionText != self.displayedTextManager.displayedLiveConversionText {
                    self.displayedTextManager.replaceLiveConversionText(with: liveConversionText)
                }
            } else if !isUpdate {
                self.displayedTextManager.updateComposingText(composingText: self.composingText, newLiveConversionText: nil)
            }
        }

        if let updateResult {
            updateResult { model in
                let candidates = self.insertingTypoCorrection(into: RelativeDateExpression.inserting(into: results.mainResults, inputData: inputData), inputData: inputData)
                if isUpdate {
                    model.updateResults(candidates)
                } else {
                    model.setResults(candidates)
                }
            }
            // 仮の文は変わることがあるので、文節を自動で確定するのは結果が出てからにする
            if liveConversionEnabled, converted.language == self.keyboardLanguage, !self.isSlidingToDelete(), !(self.usesSentenceConversion(language: converted.language) && self.sentenceConversion.isProvisional), let firstClause = self.liveConversionManager.candidateForCompleteFirstClause() {
                debug("InputManager.setResult: Complete first clause", firstClause)
                self.complete(candidate: firstClause)
            }
        }
    }
}

struct EmojiTabShortcutCandidate: ResultViewItemData {
    let systemImageName: String
    let accessibilityLabel: String
    var inputable: Bool { true }
    var label: ResultViewItemLabelStyle { .systemImage(name: systemImageName, accessibilityLabel: accessibilityLabel) }
    #if DEBUG
    func getDebugInformation() -> String { "EmojiTabShortcutCandidate" }
    #endif
    init(systemImageName: String = "ellipsis.circle", accessibilityLabel: String = "絵文字キーボードを開く") {
        self.systemImageName = systemImageName
        self.accessibilityLabel = accessibilityLabel
    }
}

@available(iOS 26, *)
private extension InputManager {
    func rendersAsSingleGlyph(_ s: String, font: UIFont = .systemFont(ofSize: 17)) -> Bool {
        let attr = NSAttributedString(string: s, attributes: [.font: font])
        let line = CTLineCreateWithAttributedString(attr as CFAttributedString)
        let runs = CTLineGetGlyphRuns(line) as? [CTRun] ?? []
        var glyphCount = 0
        for run in runs {
            glyphCount += CTRunGetGlyphCount(run)
        }
        return glyphCount == 1
    }

    @Generable
    struct EmojiSuggestion {
        @Guide(description: "Emoji Suggestions for the given context. Give 1-5 suggestions. Each suggestion must be a single character.")
        var emojis: [String]
    }

    @MainActor
    private func triggerFoundationModelEmojiSuggestion(for inputData: ComposingText) {
        let leftContext = self.getSurroundingText().leftText.trimmingCharacters(in: .whitespacesAndNewlines)
        let contextSnippet = String(leftContext.suffix(120))
        @KeyboardSetting(.additionalSystemDictionarySetting) var additionalSystemDictionarySetting
        let emojiDenylist = additionalSystemDictionarySetting.systemDictionarySettings[.emoji]?.denylist ?? []
        Task { [weak self] in
            guard let self else { return }
            let model = SystemLanguageModel(useCase: .general)
            guard model.isAvailable else {
                debug("Model is not available in this context.", model.availability)
                return
            }
            let session = LanguageModelSession(
                model: model,
                instructions: "You are an emoji recommendation engine. Read the provided CONTEXT and suggest 1-5 emojis that best match the overall meaning, tone, or sentiment. Reply with only emoji characters separated by spaces."
            )
            guard !contextSnippet.isEmpty else {
                debug("FoundationModels skipped", "empty context")
                return
            }
            let finalPrompt = "context: \(contextSnippet)"
            let response = session.streamResponse(to: finalPrompt, generating: EmojiSuggestion.self)
            do {
                for try await partiallyGenerated in response {
                    debug("FoundationModels partial", partiallyGenerated)
                }
                let collected = try await response.collect()
                let filteredEmojis: [String] = collected.content.emojis
                    .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                    .filter { emoji in
                        if emoji.count != 1 {
                            return false
                        }
                        if emojiDenylist.contains(emoji) {
                            return false
                        }
                        if emoji.unicodeScalars.contains(where: { scalar in
                            emojiDenylist.contains(String(scalar))
                        }) {
                            return false
                        }
                        if !self.rendersAsSingleGlyph(emoji) {
                            return false
                        }
                        return true
                    }
                guard !filteredEmojis.isEmpty else { return }
                var candidates: [any ResultViewItemData] = filteredEmojis.uniqued().prefix(5).map { Self.makeEmojiCandidate(from: $0, composingCount: .surfaceCount(inputData.convertTargetCursorPosition)) }
                let shortcut = EmojiTabShortcutCandidate()
                candidates.append(shortcut)
                await MainActor.run { [weak self] in
                    guard let self else { return }
                    guard self.composingText.convertTarget == inputData.convertTarget,
                          self.composingText.convertTargetCursorPosition == inputData.convertTargetCursorPosition else {
                        debug("FoundationModels skipped", "stale context")
                        return
                    }
                    self.updateResult? { model in
                        model.setSupplementaryCandidates(candidates)
                    }
                }
            } catch {
                debug("FoundationModels error", error)
            }
        }
    }

    private static func makeEmojiCandidate(from text: String, composingCount: ComposingCount) -> Candidate {
        Candidate(
            text: text,
            value: -1,
            composingCount: composingCount,
            lastMid: MIDData.一般.mid,
            data: [
                DicdataElement(
                    word: text,
                    ruby: "えもじ",
                    cid: CIDData.記号.cid,
                    mid: MIDData.一般.mid,
                    value: -1
                ),
            ],
            actions: [],
            inputable: true,
            isLearningTarget: false
        )
    }
}

extension Candidate: @retroactive ResultViewItemData {
    public var label: ResultViewItemLabelStyle { .text(self.text) }
    #if DEBUG
    public func getDebugInformation() -> String {
        "Candidate(text: \(self.text), value: \(self.value), data: \(self.data.debugDescription))"
    }
    #endif
}

extension CompleteAction {
    var action: ActionType {
        switch self {
        case .moveCursor(let value):
            return .moveCursor(value)
        }
    }
}

extension ReplacementCandidate: @retroactive ResultViewItemData {
    public var label: ResultViewItemLabelStyle { .text(self.text) }
}

extension TextReplacer.SearchResultItem: @retroactive ResultViewItemData {
    public var label: ResultViewItemLabelStyle { .text(self.text) }
}

// TextReplacerがprintされると非常に長大なログが発生して支障があるため
extension TextReplacer: @retroactive CustomStringConvertible {
    public var description: String {
        "TextReplacer(emojiSearchDict: [...], emojiGroups: [...], nonBaseEmojis: [...])"
    }
}
