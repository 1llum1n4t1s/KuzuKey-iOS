import AzooKeyUtils
import Foundation
import KeyboardViews

enum AppLaunchTasks {
    @MainActor
    static func performInitialSetup() {
        SemiStaticStates.shared.setup()
        SharedStore.setInitialAppVersion()
        SharedStore.setLastAppVersion()

        var messageManager = MessageManager()
        messageManager.getMessagesContainerAppShouldMakeWhichDone().forEach {
            messageManager.done($0.id)
        }
    }

    @MainActor
    static func performMaintenance() async {
        EnableClipboardHistoryManagerTab.removeStoredHistoryIfDisabled()
        if UserDictionaryUpdater.needsRebuild {
            AdditionalDictManager().userDictUpdate()
        }
        removeDownloadedDictionary()
        UserDictionaryMigrationRunner.runIfNeeded()
        DictionarySyncManager.shared.start()
    }

    /// 1.0.0 が azooKey のリポジトリから取得して保存した追加辞書を消す
    private static func removeDownloadedDictionary() {
        for suffix in ["", "_latest_tag", "_last_check_date"] {
            UserDefaults.standard.removeObject(forKey: "azooKey_hotfix_dictionary_storage" + suffix)
        }
    }
}
