//
//  KeyboardBarView.swift
//  azooKey
//
//  Created by ensan on 2020/04/10.
//  Copyright © 2020 ensan. All rights reserved.
//

import Foundation
import SwiftUI
import SwiftUIUtils

@MainActor
struct KeyboardBarView<Extension: ApplicationSpecificKeyboardViewExtension>: View {
    @Environment(VariableStates.self) private var variableStates
    @Binding private var isResultViewExpanded: Bool
    @Environment(Extension.Theme.self) private var theme
    // CursorBarは操作がない場合に非表示にする。これをハンドルするためのタスク
    @State private var dismissTask: Task<(), any Error>?

    private var displayCursorBarAutomatically: Bool {
        Extension.SettingProvider.displayCursorBarAutomatically
    }

    private var barHeight: CGFloat {
        Design.keyboardBarHeight(
            interfaceHeight: variableStates.interfaceSize.height,
            context: variableStates.layoutContext
        )
    }

    init(isResultViewExpanded: Binding<Bool>) {
        self._isResultViewExpanded = isResultViewExpanded
    }

    var body: some View {
        bar
            .environment(\.usesLiquidGlass, false)
            .modifier(SlidingDeletionPreviewModifier<Extension>(height: barHeight))
    }

    @ViewBuilder
    private var bar: some View {
        switch variableStates.barState {
        case .cursor:
            HStack(spacing: 0) {
                if Extension.SettingProvider.usesSlideCursorMode {
                    CursorSlideBar<Extension>(height: barHeight)
                } else {
                    ReflectStyleCursorBar<Extension>()
                }
                Button("カーソルバーを閉じる", systemImage: "xmark.circle.fill") {
                    KeyboardFeedback<Extension>.tabOrOtherKey()
                    variableStates.barState = .none
                }
                .labelStyle(.iconOnly)
                .font(.system(size: barHeight * 0.45))
                .foregroundStyle(theme.resultTextColor.color)
                .frame(width: 44, height: barHeight)
                .contentShape(Rectangle())
                .buttonStyle(.plain)
            }
            // 候補のタップ範囲を広げた分で、カーソルバーまで高くならないようにしています。
            .frame(height: barHeight)
            .onAppear {
                // 表示したタイミングでdismissTaskを開始
                self.restartCursorBarDismissTask()
            }
            .onChange(of: variableStates.textChangedCount) { (_, _) in
                // カーソルが動くたびにrestart
                self.restartCursorBarDismissTask()
            }
        case .tab:
            TabBarView<Extension>()
        case .none:
            if variableStates.tabManager.existentialTab().isTabBarPanel {
                TabBarView<Extension>()
            } else {
                ResultBar<Extension>(isResultViewExpanded: $isResultViewExpanded)
            }
        }
    }

    private func restartCursorBarDismissTask() {
        // 自動非表示はdisplayCursorBarAutomaticallyが有効の場合のみにする。
        guard self.displayCursorBarAutomatically else {
            return
        }
        self.dismissTask?.cancel()
        self.dismissTask = Task {
            // 10秒待つ
            try await Task.sleep(nanoseconds: 10_000_000_000)
            try Task.checkCancellation()
            withAnimation {
                variableStates.barState = .none
            }
        }
    }
}
