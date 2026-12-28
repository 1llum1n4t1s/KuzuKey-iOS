import SwiftUI

@MainActor
struct AppRootView: View {
    @Environment(\.scenePhase) private var scenePhase
    @Environment(KeyboardConfigurationState.self) private var keyboardConfiguration
    @Environment(AppRouter.self) private var router
    @Environment(OnboardingState.self) private var onboarding

    var body: some View {
        @Bindable var onboarding = onboarding
        AppTabView()
            .onAppear {
                onboarding.presentInterruptedTutorialIfNeeded()
            }
            .task {
                await AppLaunchTasks.performMaintenance()
            }
            .fullScreenCover(isPresented: $onboarding.isPresented, content: {
                EnableAzooKeyView(resumeProgress: onboarding.resumeProgress)
            })
            .onChange(of: onboarding.isPresented) {
                // 案内の中で開いたキーボードで、入力方法を選んでいることがある
                keyboardConfiguration.reloadLayouts()
            }
            .onOpenURL(perform: router.open)
            .onChange(of: scenePhase, initial: true) {
                keyboardConfiguration.reloadFullAccess()
                if scenePhase == .active {
                    keyboardConfiguration.reloadLayouts()
                    onboarding.reloadKeyboardActivation()
                    DictionarySyncManager.shared.sync()
                } else if scenePhase == .background {
                    DictionarySyncManager.shared.flush()
                }
            }
    }
}
