//
//  SimpleKeyView.swift
//  azooKey
//
//  Created by ensan on 2021/02/19.
//  Copyright © 2021 ensan. All rights reserved.
//

import Foundation
import SwiftUI
import SwiftUIUtils

@MainActor
public struct SimpleKeyView<Extension: ApplicationSpecificKeyboardViewExtension>: View {
    private let model: any SimpleKeyModelProtocol<Extension>
    @Environment(VariableStates.self) private var variableStates
    @Environment(Extension.Theme.self) private var theme
    @Environment(\.userActionManager) private var action

    private let keyViewWidth: CGFloat
    private let keyViewHeight: CGFloat
    /// 押せる範囲の高さ。上下のすき間も押せるようにするときは、キーの見た目より高くする。
    private let hitHeight: CGFloat

    init(model: any SimpleKeyModelProtocol<Extension>, tabDesign: TabDependentDesign) {
        self.model = model
        self.keyViewWidth = tabDesign.keyViewWidth
        self.keyViewHeight = tabDesign.keyViewHeight
        self.hitHeight = tabDesign.keyViewHeight
    }

    init(model: any SimpleKeyModelProtocol<Extension>, width: CGFloat, height: CGFloat, hitHeight: CGFloat? = nil) {
        self.model = model
        self.keyViewWidth = width
        self.keyViewHeight = height
        self.hitHeight = hitHeight ?? height
    }

    @State private var isPressed = false
    @State private var pressStartDate = Date()
    /// 指が大きく動いた押下は入力しない。
    @State private var isPressAbandoned = false
    /// 離す時点では状態が変わり得るので、予約した長押しを覚えて終了する。
    @State private var reservedLongPress: LongpressActionType?

    private func endReservedLongPress() {
        guard let reserved = reservedLongPress else {
            return
        }
        reservedLongPress = nil
        action.registerLongPressActionEnd(reserved)
    }

    private func label(width: CGFloat) -> some View {
        model.label(width: keyViewWidth, states: variableStates)
    }
    private var longpressDuration: TimeInterval {
        switch self.model.longPressActions(variableStates: variableStates).duration {
        case .light:
            0.125
        case .normal:
            0.400
        }
    }
    private var keyBackground: SimpleKeyBackgroundStyleValue {
        isPressed ? model.backgroundStyleWhenPressed(theme: theme) : model.unpressedKeyColorType.color(states: variableStates, theme: theme)
    }

    public var body: some View {
        label(width: keyViewWidth)
            .background {
                KeyBackground(
                    backgroundColor: keyBackground.color,
                    borderColor: theme.borderColor.color,
                    borderWidth: theme.borderWidth,
                    size: .init(width: keyViewWidth, height: keyViewHeight),
                    shadow: (
                        color: theme.keyShadow?.color.color ?? .clear,
                        radius: theme.keyShadow?.radius ?? 0.0,
                        x: theme.keyShadow?.x ?? 0,
                        y: theme.keyShadow?.y ?? 0
                    ),
                    blendMode: keyBackground.blendMode
                )
            }
            .frame(width: keyViewWidth, height: keyViewHeight)
            .frame(height: hitHeight)
            .overlay {
                Group {
                    if !(model is SimpleChangeKeyboardKeyModel<Extension> && SemiStaticStates.shared.needsInputModeSwitchKey) {
                        TouchDownAndTouchUpGestureView {
                            isPressed = true
                            pressStartDate = Date()
                            isPressAbandoned = false
                            model.feedback(variableStates: variableStates)
                            let longPressActions = self.model.longPressActions(variableStates: variableStates)
                            reservedLongPress = longPressActions
                            action.reserveLongPressAction(longPressActions, taskStartDuration: self.longpressDuration, variableStates: variableStates)
                        } touchMovedCallBack: { state  in
                            if state.distance > 15 {
                                isPressed = false
                                isPressAbandoned = true
                                endReservedLongPress()
                            }
                        } touchUpCallBack: {state in
                            isPressed = false
                            endReservedLongPress()
                            if !isPressAbandoned && state.distance <= 15 && Date().timeIntervalSince(pressStartDate) < longpressDuration {
                                action.registerActions(self.model.pressActions(variableStates: variableStates), variableStates: variableStates)
                                self.model.additionalOnPress(variableStates: variableStates)
                            }
                        } touchCancelCallBack: {
                            isPressed = false
                            endReservedLongPress()
                        }
                    }
                }
                .onDisappear {
                    endReservedLongPress()
                }
            }
            .frame(width: keyViewWidth, height: hitHeight)
    }
}
