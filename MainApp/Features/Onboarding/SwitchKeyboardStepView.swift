import AzooKeyUtils
import SwiftUI

/// 追加したキーボードへ切り替える手順。KuzuKeyが開いたら完了を知らせる。
struct SwitchKeyboardStepView: View {
    @Environment(OnboardingState.self) private var onboarding
    @State private var text = ""
    @State private var isReady = false
    @FocusState private var isFocused: Bool

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                if isReady {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 48))
                        .foregroundStyle(.green)
                        .accessibilityHidden(true)
                }
                Text(isReady ? "準備ができました" : "KuzuKeyに切り替える")
                    .font(.title.bold())
                    .accessibilityAddTraits(.isHeader)
                Group {
                    if isReady {
                        Text("入力方法を選ぶ画面が出たら、好きな方を選んでください。")
                    } else {
                        TipsStep(nil, "キーボードの下にある地球儀のキーを長押しして、「KuzuKey」を選びます。") {
                            TipsKeyFigure(.image("globe"), .longPress)
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                TextField("ここで試し打ちできます", text: $text)
                    .textFieldStyle(.roundedBorder)
                    .focused($isFocused)
            }
            .padding(24)
            .frame(maxWidth: MainAppDesign.imageMaximumWidth)
            .frame(maxWidth: .infinity)
        }
        .scrollDismissesKeyboard(.interactively)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            OnboardingFooter {
                if isReady {
                    Button("始める") {
                        onboarding.finish()
                    }
                    .buttonStyle(LargeButtonStyle(backgroundColor: .blue))
                    .foregroundStyle(.white)
                } else {
                    Button("あとで切り替える") {
                        onboarding.finish()
                    }
                    .frame(minHeight: 44)
                }
            }
        }
        .animation(.default, value: isReady)
        .task {
            // 画面が切り替わっている間は、入力欄を選べない
            try? await Task.sleep(for: .milliseconds(600))
            isFocused = true
        }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.keyboardDidShowNotification)) { _ in
            updateReadiness()
        }
        .onReceive(NotificationCenter.default.publisher(for: UITextInputMode.currentInputModeDidChangeNotification)) { _ in
            updateReadiness()
        }
    }

    private func updateReadiness() {
        // 参考：https://stackoverflow.com/questions/26153336/how-do-i-find-out-the-current-keyboard-used-on-ios8
        let identifier = NSArray(array: UITextInputMode.activeInputModes)
            .filtered(using: NSPredicate(format: "isDisplayed = YES"))
            .first
            .flatMap { ($0 as? UITextInputMode)?.value(forKey: "identifier") as? String }
        if identifier?.hasPrefix(SharedStore.bundleName) == true {
            isReady = true
        }
    }
}
