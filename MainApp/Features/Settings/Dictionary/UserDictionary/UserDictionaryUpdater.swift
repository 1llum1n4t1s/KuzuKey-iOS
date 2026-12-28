import AzooKeyUtils
import Foundation
import KanaKanjiConverterModule
import KeyboardViews
import SwiftUtils

extension UserDictionaryUpdater {
    static func loadCharID() -> [Character: UInt8] {
        do {
            let chidURL = Bundle.main.bundleURL.appendingPathComponent("charID.chid", isDirectory: false)
            let string = try String(contentsOf: chidURL, encoding: .utf8)
            return [Character: UInt8].init(uniqueKeysWithValues: string.enumerated().map {($0.element, UInt8($0.offset))})
        } catch {
            debug("ファイルが存在しません: \(error)")
            return [:]
        }
    }
}

struct UserDictionaryUpdater {
    let templateData: [TemplateData]
    let char2UInt8: [Character: UInt8]
    let additionalSystemDictionaries: [AdditionalSystemDictionarySetting.SystemDictionaryType]
    let denylist: Set<String>

    /// `LOUDSBuilder.init`
    /// - Parameters:
    ///   - additionalSystemDictionaries: "emoji" and "kaomoji" can be in this
    ///   - blockTarget: Target items to remove from additional dictionary
    init(additionalSystemDictionaries: [AdditionalSystemDictionarySetting.SystemDictionaryType], denylist: Set<String>) {
        self.char2UInt8 = Self.loadCharID()
        self.templateData = TemplateData.load()
        self.additionalSystemDictionaries = additionalSystemDictionaries
        self.denylist = denylist
    }

    /// 今のOSで使う絵文字辞書
    private static var emojiDictionaryFileName: String {
        if #available(iOS 26.4, *) {
            "emoji_dict_E17.0.txt"
        } else if #available(iOS 18.4, *) {
            "emoji_dict_E16.0.txt"
        } else {
            "emoji_dict_E15.1.txt"
        }
    }

    /// 辞書の作り直しが要るかを見分ける印。同じ名前の絵文字辞書の中身や、辞書に入れる単語の種類を変えたら番号を上げる
    private static var buildSource: String {
        "\(emojiDictionaryFileName) 2"
    }

    static var needsRebuild: Bool {
        DictionaryBuildRecord.needsBuild(source: buildSource)
    }

    func loadUserDictInfo() -> (paths: [String], useradds: [UserDictionaryData]) {

        // データファイル名
        let paths: [String] = self.additionalSystemDictionaries.flatMap {
            switch $0 {
            case .emoji:
                [Self.emojiDictionaryFileName]
            case .kaomoji:
                ["kaomoji_dict.tsv"]
            }
        }

        let useradds: [UserDictionaryData]
        if let dictionary = UserDictionary.get() {
            useradds = dictionary.items
        } else {
            useradds = []
        }

        return (paths, useradds)
    }

    func makeDictionaryForm(_ data: UserDictionaryData) -> [String] {
        UserDictionaryLineBuilder.lines(for: UserDictionaryEntryCore(
            ruby: data.ruby,
            word: data.word,
            isVerb: data.isVerb,
            isPersonName: data.isPersonName,
            isPlaceName: data.isPlaceName,
            id: data.id,
            isTemplateMode: data.isTemplateMode,
            formatLiteral: data.formatLiteral
        ))
    }

    @MainActor func process() throws {
        try DictionaryBuildRecord.build(source: Self.buildSource) {
            try self.exportDictionaries()
        }
        var manager = MessageManager()
        manager.done(.ver1_9_user_dictionary_update)
    }

    private func exportDictionaries() throws {
        let (paths, useradds) = self.loadUserDictInfo()

        // すべての行を読み込んで、DicdataElementへ変換
        var entries: [DicdataElement] = []
        var shortcutEntries: [DicdataElement] = []
        var csvLines: [Substring] = []
        for path in paths {
            let string = try String(contentsOfFile: Bundle.main.bundlePath + "/" + path, encoding: .utf8)
            csvLines.append(contentsOf: string.split(separator: "\n"))
        }
        csvLines.append(contentsOf: useradds.flatMap { self.makeDictionaryForm($0) }.map { Substring($0) })

        for line in csvLines {
            let items = line.split(separator: "\t", omittingEmptySubsequences: false).map(String.init)
            guard items.count == 6 else {
                continue
            }
            let ruby = items[0]
            let rawWord = items[1]
            guard let storedWord = UserDictionaryWordFilter.filter(rawWord, denylist: self.denylist),
                  TemplateLiteralStorage.canExpand(storedWord) else {
                continue
            }

            let lcid = Int(items[2]) ?? 0
            let rcid = Int(items[3]) ?? lcid
            let mid = Int(items[4]) ?? 0
            let value = PValue(items[5]) ?? -30.0
            let entry = DicdataElement(
                word: storedWord,
                ruby: ruby,
                lcid: lcid,
                rcid: rcid,
                mid: mid,
                value: value
            )
            // templateが含まれる場合ショートカット扱いする
            let isShortcut = Candidate.parseTemplate(storedWord) != storedWord
            if isShortcut {
                shortcutEntries.append(entry)
            } else {
                entries.append(entry)
            }
        }

        // 書き出し先と設定
        let directoryURL = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: SharedStore.appGroupKey)!
        // charID を利用（既存のマッピングを維持）
        let cmap = self.char2UInt8

        try DictionaryBuilder.exportDictionary(
            entries: entries,
            to: directoryURL,
            baseName: "user",
            shardByFirstCharacter: false,
            char2UInt8: cmap
        )
        try DictionaryBuilder.exportDictionary(
            entries: shortcutEntries,
            to: directoryURL,
            baseName: "user_shortcuts",
            shardByFirstCharacter: false,
            char2UInt8: cmap
        )
        debug(#function, "successfully exported dictionary", directoryURL)
    }

}
