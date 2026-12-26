import SwiftUI

@main
struct MainApp: App {
    @State private var router = AppRouter()
    @State private var keyboardConfiguration = KeyboardConfigurationState()
    @State private var onboarding = OnboardingState()
    @State private var reviewPrompt = RequestReviewManager()

    var body: some Scene {
        WindowGroup {
            AppRootView()
                .environment(router)
                .environment(keyboardConfiguration)
                .environment(onboarding)
                .environment(reviewPrompt)
                .onAppear {
                    AppLaunchTasks.performInitialSetup()
                }
        }
    }
}
