import SwiftUI

@MainActor
struct AppRootView: View {
    @Environment(\.scenePhase) private var scenePhase
    @Environment(KeyboardConfigurationState.self) private var keyboardConfiguration
    @Environment(AppRouter.self) private var router
    @Environment(OnboardingState.self) private var onboarding

    var body: some View {
        @Bindable var onboarding = onboarding
        ZStack {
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
                .onOpenURL(perform: router.open)
            AppDataUpdateOverlay()
        }
        .onChange(of: scenePhase, initial: true) {
            keyboardConfiguration.reloadFullAccess()
            if scenePhase == .active {
                keyboardConfiguration.reloadLayouts()
            }
        }
    }
}
