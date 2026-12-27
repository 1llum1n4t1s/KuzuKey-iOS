//
//  EnableAzooKeyView.swift
//  MainApp
//
//  Created by ensan on 2020/11/18.
//  Copyright © 2020 ensan. All rights reserved.
//

import AzooKeyUtils
import SwiftUI
import func SwiftUtils.debug

/// 値は1.0.0が保存したものと合わせる。
enum EnableAzooKeyViewProgress: String {
    /// 「設定」アプリでキーボードを追加する
    case append
    /// 追加したキーボードに切り替える
    case switchKeyboard = "setting"
    case finish
}

/// インストールした後の案内。入力方法は、初めて開いたキーボードの中で選ぶ。
@MainActor
struct EnableAzooKeyView: View {
    @Environment(OnboardingState.self) private var onboarding
    @State private var step: EnableAzooKeyViewProgress

    init(resumeProgress: EnableAzooKeyViewProgress? = nil) {
        self._step = State(initialValue: resumeProgress ?? .append)
    }

    var body: some View {
        Group {
            switch step {
            case .append:
                AddKeyboardStepView()
            case .switchKeyboard, .finish:
                SwitchKeyboardStepView()
            }
        }
        .transition(.opacity)
        .animation(.default, value: step)
        .onChange(of: step, initial: true) {
            onboarding.setTutorialProgress(step)
        }
        .task {
            // 「設定」アプリで追加されたら、次の手順へ進む
            while !Task.isCancelled && !onboarding.isKeyboardActivated {
                if SharedStore.checkKeyboardActivation() {
                    self.step = .switchKeyboard
                    onboarding.markKeyboardActivated()
                }
                do {
                    try await Task.sleep(for: .milliseconds(200))
                } catch {
                    debug(error)
                }
            }
        }
    }
}
