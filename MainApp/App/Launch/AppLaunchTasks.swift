import AzooKeyUtils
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
        if UserDictionaryUpdater.needsRebuild {
            AdditionalDictManager().userDictUpdate()
        }
        do {
            try await HotfixDictionaryV1.updateIfRequired()
        } catch {
            print(error)
        }
        UserDictionaryMigrationRunner.runIfNeeded()
    }
}
