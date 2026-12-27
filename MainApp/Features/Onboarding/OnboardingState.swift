import AzooKeyUtils
import SwiftUI

@MainActor
@Observable
final class OnboardingState {
    private(set) var isKeyboardActivated: Bool
    var isPresented: Bool

    var resumeProgress: EnableAzooKeyViewProgress? {
        if isKeyboardActivated, !tutorialFinishedSuccessfully {
            return .switchKeyboard
        }
        return nil
    }

    init() {
        let isKeyboardActivated = SharedStore.checkKeyboardActivation()
        self.isKeyboardActivated = isKeyboardActivated
        self.isPresented = !isKeyboardActivated
    }

    func present() {
        isPresented = true
    }

    func dismiss() {
        isPresented = false
    }

    /// 案内を終える。次に起動したときは表示しない。
    func finish() {
        setTutorialProgress(.finish)
        isPresented = false
    }

    func presentInterruptedTutorialIfNeeded() {
        if isKeyboardActivated, !tutorialFinishedSuccessfully {
            isPresented = true
        }
    }

    func setTutorialProgress(_ progress: EnableAzooKeyViewProgress) {
        UserDefaults.standard.set(progress.rawValue, forKey: "tutorial_progress")
    }

    /// 「設定」アプリで変えて戻ってきたときに、今の状態に合わせる。案内を開いている間は、案内が自分で確かめて次の手順へ進む。
    func reloadKeyboardActivation() {
        if !isPresented {
            isKeyboardActivated = SharedStore.checkKeyboardActivation()
        }
    }

    func markKeyboardActivated() {
        isKeyboardActivated = true
    }

    private var tutorialFinishedSuccessfully: Bool {
        guard let progressString = UserDefaults.standard.string(forKey: "tutorial_progress"),
              let progress = EnableAzooKeyViewProgress(rawValue: progressString) else {
            return true
        }
        return progress == .finish
    }
}
