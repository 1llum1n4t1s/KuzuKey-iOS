import AzooKeyUtils
import Foundation
import struct KanaKanjiConverterModule.TemplateData

enum UserDictionaryMigrationRunner {
    private static let flagKey = "user_dict_migration_v1_done"
    private static let backupKey = "user_dict_backup_v1"
    private static let repairFlagKey = "user_dict_random_string_repair_done"

    @MainActor static func runIfNeeded() {
        let templates = TemplateData.load()
        let raw = try? UserDictionaryFile.standard().load()
        let entries: [UserDictionaryEntryCore]
        if let userDict = UserDictionary.get() {
            entries = userDict.items.map { item in
                .init(
                    ruby: item.ruby,
                    word: item.word,
                    isVerb: item.isVerb,
                    isPersonName: item.isPersonName,
                    isPlaceName: item.isPlaceName,
                    id: item.id,
                    isTemplateMode: item.isTemplateMode,
                    formatLiteral: item.formatLiteral
                )
            }
        } else {
            entries = []
        }

        let result = UserDictionaryMigrationCoordinator.runIfNeeded(userDefaults: .standard, flagKey: flagKey, backupKey: backupKey, currentRawData: raw, currentEntries: entries, templates: templates)
        if result.didMigrate {
            let newItems: [UserDictionaryData] = result.entries.map { e in
                UserDictionaryData(
                    ruby: e.ruby,
                    word: e.word,
                    isVerb: e.isVerb,
                    isPersonName: e.isPersonName,
                    isPlaceName: e.isPlaceName,
                    id: e.id,
                    shared: nil,
                    isTemplateMode: e.isTemplateMode,
                    formatLiteral: e.formatLiteral
                )
            }
            try? UserDictionary(items: newItems).save()
            AdditionalDictManager().userDictUpdate()
        }
        repairRandomStringsIfNeeded()
    }

    /// 壊れた文字列は読み込むときに直るので、一度だけ保存し直して、変換候補に使う辞書も作り直す
    @MainActor private static func repairRandomStringsIfNeeded() {
        guard !UserDefaults.standard.bool(forKey: repairFlagKey) else {
            return
        }
        if let userDict = UserDictionary.get(), userDict.items.contains(where: { $0.formatLiteral?.hasPrefix("<random") == true }) {
            do {
                try userDict.save()
            } catch {
                return
            }
            AdditionalDictManager().userDictUpdate()
        }
        UserDefaults.standard.set(true, forKey: repairFlagKey)
    }

    #if DEBUG
    static func resetFlagForDebug() {
        UserDefaults.standard.set(false, forKey: flagKey)
    }
    #endif
}
