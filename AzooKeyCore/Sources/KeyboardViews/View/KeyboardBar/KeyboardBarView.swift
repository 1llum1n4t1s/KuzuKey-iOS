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
    @EnvironmentObject private var variableStates: VariableStates
    @Binding private var isResultViewExpanded: Bool
    @Environment(Extension.Theme.self) private var theme
    // CursorBarは操作がない場合に非表示にする。これをハンドルするためのタスク
    @State private var dismissTask: Task<(), any Error>?

    private var useReflectStyleCursorBar: Bool {
        Extension.SettingProvider.useReflectStyleCursorBar
    }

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
        if #available(iOS 26.0, *) {
            // Automatic scroll edge effects can cover the entire short bar in a
            // keyboard extension, blurring candidates and unpinned tab labels.
            barContent.scrollEdgeEffectHidden()
        } else {
            barContent
        }
    }

    @ViewBuilder
    private var barContent: some View {
        switch variableStates.barState {
        case .cursor:
            HStack(spacing: 0) {
                if useReflectStyleCursorBar {
                    ReflectStyleCursorBar<Extension>()
                } else {
                    SliderStyleCursorBar<Extension>()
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
            switch variableStates.tabManager.tab {
            case let .existential(.special(tab)) where tab == .emoji && !variableStates.isComposing:
                EmojiTabResultBar<Extension>()
                    .frame(height: barHeight)
            default:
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

@MainActor
struct KeyboardBarButton<Extension: ApplicationSpecificKeyboardViewExtension>: View {
    enum LabelType {
        case azooKeyIcon
        case systemImage(String)
    }
    @Environment(Extension.Theme.self) private var theme
    @EnvironmentObject private var variableStates: VariableStates
    private var action: () -> Void
    private let label: LabelType

    init(label: LabelType, action: @escaping () -> Void) {
        self.label = label
        self.action = action
    }

    private var buttonBackgroundColor: Color {
        theme.tabBarButtonBackgroundColor
    }

    private var buttonLabelColor: Color {
        theme.tabBarButtonForegroundColor
    }

    private var circleSize: CGFloat {
        Design.keyboardBarHeight(
            interfaceHeight: variableStates.interfaceSize.height,
            context: variableStates.layoutContext
        ) * 0.8
    }

    private var iconSize: CGFloat {
        Design.keyboardBarHeight(
            interfaceHeight: variableStates.interfaceSize.height,
            context: variableStates.layoutContext
        ) * 0.6
    }

    var body: some View {
        Button(action: self.action) {
            ZStack {
                Circle()
                    .strokeAndFill(fillContent: buttonBackgroundColor, strokeContent: theme.borderColor.color, lineWidth: theme.borderWidth)
                    .frame(width: circleSize, height: circleSize)
                switch label {
                case .azooKeyIcon:
                    AzooKeyIcon(fixedSize: iconSize)
                case let .systemImage(name):
                    Image(systemName: name)
                        .frame(width: iconSize, height: iconSize)
                        .foregroundStyle(buttonLabelColor)
                }
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .padding(.all, 5)
    }
}
