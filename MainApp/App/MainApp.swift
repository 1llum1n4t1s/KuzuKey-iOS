import SwiftUI

@main
struct MainApp: App {
    @StateObject private var router = AppRouter()
    @StateObject private var keyboardConfiguration = KeyboardConfigurationState()
    @StateObject private var onboarding = OnboardingState()
    @StateObject private var reviewPrompt = RequestReviewManager()

    var body: some Scene {
        WindowGroup {
            AppRootView()
                .environmentObject(router)
                .environmentObject(keyboardConfiguration)
                .environmentObject(onboarding)
                .environmentObject(reviewPrompt)
                .onAppear {
                    AppLaunchTasks.performInitialSetup()
                }
        }
    }
}
