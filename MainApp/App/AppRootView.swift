import SwiftUI

@MainActor
struct AppRootView: View {
    @Environment(\.scenePhase) private var scenePhase
    @EnvironmentObject private var keyboardConfiguration: KeyboardConfigurationState
    @EnvironmentObject private var router: AppRouter
    @EnvironmentObject private var onboarding: OnboardingState

    var body: some View {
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
        }
    }
}
