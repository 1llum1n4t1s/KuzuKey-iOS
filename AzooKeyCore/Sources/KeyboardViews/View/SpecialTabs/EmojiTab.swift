//
//  EmojiTab.swift
//  azooKey
//
//  Created by ensan on 2023/03/15.
//  Copyright © 2023 ensan. All rights reserved.
//

import KeyboardThemes
import SwiftUI
import SwiftUtils

@MainActor
struct EmojiTab<Extension: ApplicationSpecificKeyboardViewExtension>: View {
    @Environment(VariableStates.self) private var variableStates
    @Environment(Extension.Theme.self) private var theme
    @Environment(\.userActionManager) private var action

    private struct EmojiData: Identifiable {
        init(emoji: String, base: String, genre: Genre) {
            self.emoji = emoji
            self.base = base
            // 読み直すたびに一覧が作り直されないよう、内容から決める
            self.id = "\(genre.rawValue):\(base)"
        }

        var emoji: String
        var base: String
        var id: String
    }

    private enum Genre: UInt8, CaseIterable, Identifiable {
        /// 最近使った絵文字
        case recent

        /// 😁👪👩‍🦼👩‍💻
        case smileys

        /// 🐱🍄☀️🔥
        case natures

        /// ☕️🍰🍉🍞
        case eats

        /// ⚽️🏄🥇🎲
        case activities

        /// 🚗🏔🌊🚥
        case trips

        /// 🗒💽🔍💻
        case items

        /// ♌️❤️💮🎵
        case symbols

        /// 🏳️‍🌈🇯🇵🇺🇳🇰🇷
        case flags

        var id: UInt8 {
            self.rawValue
        }

        var icon: String {
            switch self {
            case .smileys:
                return "face.smiling"
            case .natures:
                return "fish"
            case .eats:
                return "fork.knife"
            case .activities:
                return "soccerball"
            case .trips:
                return "building.columns"
            case .items:
                return "lightbulb"
            case .symbols:
                return "exclamationmark.questionmark"
            case .flags:
                return "flag"
            case .recent:
                return "clock"
            }
        }

        var title: LocalizedStringKey {
            switch self {
            case .smileys:
                return "顔と感情"
            case .natures:
                return "生き物と自然"
            case .eats:
                return "食事"
            case .activities:
                return "アクティビティ"
            case .trips:
                return "旅行と場所"
            case .items:
                return "物"
            case .symbols:
                return "記号の絵文字"
            case .flags:
                return "旗"
            case .recent:
                return "履歴"
            }
        }
    }

    private var metrics: PaletteMetrics {
        .init(variableStates)
    }

    private var searchLayout: EmojiSearchLayout {
        .init(variableStates)
    }

    private var gridWidth: CGFloat {
        metrics.gridWidth
    }

    private var columnCount: Int {
        let width: CGFloat = switch self.expandLevel {
        case .small: 36
        case .medium: 43
        case .large: 64
        }
        let scale: CGFloat = Design.usesPhoneLayout(context: variableStates.layoutContext) ? 1 : 1.35
        return max(1, Int(gridWidth / (width * scale)))
    }

    private var cellSize: CGSize {
        let width = gridWidth / CGFloat(columnCount)
        return .init(width: width, height: width * 0.95)
    }

    private var allGenre: [Genre] {
        Genre.allCases.sorted(by: {$0.rawValue < $1.rawValue})
    }

    @State private var emojis: [Genre: [EmojiData]] = [:]

    @State private var selectedGenre: Genre = .smileys

    @State private var expandLevel: EmojiTabExpandModePreference.Level = .medium

    init() {}

    private static func getEmojiDataItem(for emoji: String, genre: Genre, replacements: [String: String]) -> EmojiData {
        .init(emoji: replacements[emoji, default: emoji], base: emoji, genre: genre)
    }

    private static func getEmojis(keyboardInternalSettingManager: KeyboardInternalSettingManager) -> [Genre: [EmojiData]] {
        let fileURL: URL
        // 読み込むファイルはバージョンごとに変更する必要がある
        if #available(iOS 26.4, *) {
            fileURL = Bundle.main.bundleURL.appendingPathComponent("emoji_genre_E17.0.txt", isDirectory: false)
        } else if #available(iOS 18.4, *) {
            fileURL = Bundle.main.bundleURL.appendingPathComponent("emoji_genre_E16.0.txt", isDirectory: false)
        } else {
            fileURL = Bundle.main.bundleURL.appendingPathComponent("emoji_genre_E15.1.txt", isDirectory: false)
        }
        let genres: [String: Genre] = [
            "Symbols": .symbols,
            "Flags": .flags,
            "Food & Drink": .eats,
            "Smileys & People": .smileys,
            "Activities": .activities,
            "Animals & Nature": .natures,
            "Travel & Places": .trips,
            "Objects": .items,
        ]
        let ignoredGenre = ["Component"]
        var emojis: [Genre: [String]] = [:]
        guard let parsed = EmojiFileCache.load(fileURL) else {
            return [:]
        }
        for (name, values) in parsed where !ignoredGenre.contains(name) {
            guard let genre = genres[name] else {
                debug("unknown genre", name)
                return [:]
            }
            emojis[genre] = values
        }
        let preference = keyboardInternalSettingManager.tabCharacterPreference
        let recentlyUsed = preference.getRecentlyUsed(for: .system(.emoji), count: 49)
        emojis[.recent] = recentlyUsed

        let replacements = preference.getPreferences(for: .system(.emoji))
        return emojis.reduce(into: [:]) { result, element in
            // 同梱の一覧には同じ絵文字が二度載っている分類がある
            var seen: Set<String> = []
            result[element.key] = element.value.map {
                getEmojiDataItem(for: $0, genre: element.key, replacements: replacements)
            }.filter {
                // 履歴では、肌の色を変えた絵文字が、検索で選んだものと重なることがある
                seen.insert(element.key == .recent ? $0.emoji : $0.base).inserted
            }
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            if !searchLayout.isInline {
                EmojiSearchFieldButton<Extension>(action: startSearch)
                    .padding(.horizontal, Design.panelHorizontalPadding)
                    .frame(height: searchLayout.fieldRowHeight)
            }
            emojiGrid
                .frame(maxHeight: .infinity)
            // 続けて押す絵文字に重ならず、一覧の位置も動かないよう、肌の色などの候補は分類と入れ替えて出す
            HStack(spacing: 0) {
                PaletteReturnButton<Extension>()
                Group {
                    if variants.isEmpty {
                        genreBar
                    } else {
                        variantBar
                    }
                }
                .background {
                    GlassBarBackground<Extension>()
                        .padding(.vertical, 2)
                }
                // 消した絵文字の候補を残すと、押したときに、その前の文字を置き換えてしまう
                PaletteDeleteButton<Extension>(onDelete: clearReplacementCandidates)
            }
            .padding(.horizontal, Design.panelHorizontalPadding)
            .frame(height: metrics.categoryBarHeight)
        }
        .frame(width: variableStates.interfaceSize.width, height: metrics.keysHeight)
        // 枠の大きさが決まっているので、キーの文字と同じ上限で止める
        .dynamicTypeSize(...Design.maximumDynamicTypeSize)
        .onChange(of: self.selectedGenre) { (_, _) in
            self.updateEmojiData()
        }
        .onAppear {
            self.updateEmojiData()
            self.expandLevel = variableStates.keyboardInternalSettingManager.emojiTabExpandModePreference.level
            if !self.emojis[.recent, default: []].isEmpty {
                self.selectedGenre = .recent
            }
            self.clearReplacementCandidates()
            variableStates.barState = .none
        }
        .onDisappear {
            self.clearReplacementCandidates()
        }
    }

    private var emojiGrid: some View {
        ScrollView(.vertical) {
            if selectedGenre == .recent, self.emojis[.recent, default: []].isEmpty {
                PaletteEmptyHistory<Extension>(message: "使った絵文字がここに並びます")
            }
            LazyVGrid(
                columns: Array(repeating: GridItem(.fixed(cellSize.width), spacing: 0), count: columnCount),
                spacing: 0
            ) {
                ForEach(self.emojis[selectedGenre, default: []]) { data in
                    emojiButton(data)
                }
            }
        }
        // 分類を変えたときに、一覧の先頭から表示する
        .id(selectedGenre)
    }

    private func emojiButton(_ data: EmojiData) -> some View {
        Button {
            KeyboardFeedback<Extension>.click()
            variableStates.keyboardInternalSettingManager.update(\.tabCharacterPreference) { value in
                value.setUsed(base: data.base, for: .system(.emoji))
            }
            self.action.registerAction(.input(data.emoji), variableStates: variableStates)
        } label: {
            Text(data.emoji)
                .font(.system(size: cellSize.height * 0.74))
                // 文字の幅の見積もりより絵が広い絵文字があり、枠に合わせると欠ける
                .fixedSize()
                .frame(width: cellSize.width, height: cellSize.height)
        }
        .buttonStyle(EmojiButtonStyle<Extension>())
    }

    /// 分類の右に、大きさのボタンを並べる。上に検索欄を置けない低い画面では、検索も左に並べる。
    private var genreBar: some View {
        HStack(spacing: 0) {
            if searchLayout.isInline {
                inlineSearchField
            }
            ForEach(allGenre) { genre in
                // 履歴は、まだ空でも場所が分かるように出しておく
                if genre == .recent || !self.emojis[genre, default: []].isEmpty {
                    genreButton(genre)
                }
            }
            // 狭いときは、分類の幅を優先する
            if variableStates.interfaceSize.width >= 200 {
                expandButton
            }
        }
    }

    private var barIconSize: CGFloat {
        min(18, gridWidth / CGFloat(Genre.allCases.count + 3) * 0.7)
    }

    private func genreButton(_ genre: Genre) -> some View {
        let isSelected = genre == selectedGenre
        return PaletteCategoryButton<Extension, _>(title: genre.title, isSelected: isSelected) {
            self.selectedGenre = genre
        } label: {
            Image(systemName: genre.icon)
                .font(.system(size: barIconSize, weight: isSelected ? .semibold : .regular))
        }
    }

    /// 直前に入力した絵文字の、肌の色などを変えた候補
    private var variants: [ResultData] {
        variableStates.isComposing ? [] : variableStates.resultModel.results
    }

    @ViewBuilder
    private var inlineSearchField: some View {
        if variableStates.interfaceSize.width >= 500 {
            EmojiSearchFieldButton<Extension>(action: startSearch)
                .frame(width: 180)
                .padding(.trailing, 8)
        } else {
            PaletteCategoryButton<Extension, _>(title: "絵文字を検索", isSelected: false, action: startSearch) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: barIconSize))
            }
        }
    }

    private func startSearch() {
        self.action.finishComposition()
        self.action.registerActions([
            .moveTab(.system(.user_japanese)),
            .setUpsideComponent(.search([.emoji])),
        ], variableStates: variableStates)
    }

    private var variantBar: some View {
        HStack(spacing: 0) {
            variantList
            PaletteCategoryButton<Extension, _>(title: "絵文字の分類に戻る", isSelected: false) {
                self.clearReplacementCandidates()
            } label: {
                Image(systemName: "xmark.circle.fill")
                    .font(.system(size: 18))
            }
            .frame(width: 44)
        }
    }

    private var variantList: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            LazyHStack(spacing: 0) {
                ForEach(variants, id: \.id) { data in
                    Button {
                        KeyboardFeedback<Extension>.click()
                        self.action.notifyComplete(data.candidate, variableStates: variableStates)
                    } label: {
                        Group {
                            switch data.candidate.label {
                            case let .text(text):
                                Text(text)
                                    .fixedSize()
                            case let .systemImage(name, accessibilityLabel):
                                Image(systemName: name)
                                    .accessibilityLabel(accessibilityLabel ?? name)
                            }
                        }
                        .font(.system(size: metrics.categoryBarHeight * 0.6))
                        .foregroundStyle(theme.resultTextColor.color)
                        .frame(minWidth: 44)
                        .frame(height: metrics.categoryBarHeight)
                    }
                    .buttonStyle(EmojiButtonStyle<Extension>())
                    .disabled(!data.candidate.inputable)
                    .contextMenu {
                        ResultContextMenuView(candidate: data.candidate, displayResetLearningButton: false)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: metrics.categoryBarHeight)
    }

    private var expandButton: some View {
        PaletteCategoryButton<Extension, _>(title: "絵文字の大きさを変える", isSelected: false) {
            let newValue = expandLevel.next()
            self.expandLevel = newValue
            variableStates.keyboardInternalSettingManager.update(\.emojiTabExpandModePreference) { value in
                value.level = newValue
            }
        } label: {
            Image(systemName: expandLevel.icon)
                .font(.system(size: barIconSize))
        }
    }

    /// 絵文字の置き換え候補を消す。入力中は変換候補を表示しているので消さない。
    private func clearReplacementCandidates() {
        if !variableStates.isComposing {
            variableStates.resultModel.setResults([])
        }
    }

    /// Recently Usedなどは更新される
    /// - note: 更新頻度が高すぎると使い辛いので、あまり頻繁に呼ばない方がよい。表示を切り替えた場面などに限るとよい
    private func updateEmojiData() {
        self.emojis = Self.getEmojis(keyboardInternalSettingManager: variableStates.keyboardInternalSettingManager)
    }
}

/// 絵文字ファイルの解析結果を、最後に読んだ1ファイル分だけ持つ。
@MainActor
private enum EmojiFileCache {
    private static var cache: (url: URL, genres: [String: [String]])?

    /// 読めないか形式が違う場合は`nil`を返し、何も保持しない。
    static func load(_ url: URL) -> [String: [String]]? {
        if let cache, cache.url == url {
            return cache.genres
        }
        var genres: [String: [String]] = [:]
        do {
            let string = try String(contentsOf: url, encoding: .utf8)
            for line in string.split(separator: "\n") {
                let splited = line.split(separator: "\t", omittingEmptySubsequences: false)
                guard splited.count == 2 else {
                    debug("error", line)
                    return nil
                }
                genres[String(splited[0]), default: []].append(contentsOf: splited[1].split(separator: ",").map(String.init))
            }
        } catch {
            debug(error)
            return nil
        }
        cache = (url, genres)
        return genres
    }
}

struct EmojiButtonStyle<Extension: ApplicationSpecificKeyboardViewExtension>: ButtonStyle {
    @Environment(Extension.Theme.self) private var theme

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(
                configuration.isPressed ? theme.highlightFillColor : .clear,
                in: RoundedRectangle(cornerRadius: Design.panelCornerRadius)
            )
            .contentShape(Rectangle())
    }
}

private extension EmojiTabExpandModePreference.Level {
    func next() -> Self {
        switch self {
        case .small: return .medium
        case .medium: return .large
        case .large: return .small
        }
    }

    var icon: String {
        switch self {
        case .small:
            return "arrow.up.left.and.arrow.down.right"
        case .medium:
            return "arrow.up.left.and.arrow.down.right"
        case .large:
            return "arrow.down.right.and.arrow.up.left"
        }
    }
}
