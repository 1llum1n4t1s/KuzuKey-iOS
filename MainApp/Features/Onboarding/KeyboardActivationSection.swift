import SwiftUI

/// キーボードを追加していないときに、一覧の最初へ出す案内。
struct KeyboardActivationSection: View {
    @Environment(OnboardingState.self) private var onboarding

    var body: some View {
        if !onboarding.isKeyboardActivated {
            Section {
                Button {
                    onboarding.present()
                } label: {
                    Label("キーボードを有効にする", systemImage: "keyboard.badge.ellipsis")
                }
            } footer: {
                Text("KuzuKeyはまだキーボードに追加されていません。")
            }
        }
    }
}
