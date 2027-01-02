//
//  ReflectStyleCursorBar.swift
//
//
//  Created by miwa on 2023/09/30.
//

import Foundation
import SwiftUI
import SwiftUIUtils

struct ReflectStyleCursorBar<Extension: ApplicationSpecificKeyboardViewExtension>: View {
    init() {}

    @Environment(VariableStates.self) private var variableStates
    @Environment(Extension.Theme.self) private var theme
    @Environment(\.userActionManager) private var action

    private enum SwipeGestureState: Equatable {
        case inactive
        case tap
        case moving(CursorDrag)

        var drag: CursorDrag? {
            if case let .moving(drag) = self { drag } else { nil }
        }
    }
    @State private var swipeGestureState: SwipeGestureState = .inactive
    @GestureState private var isTouching = false
    @State private var awaitsLineChange = false
    @State private var feelsLineChange = false
    @State private var cursorBarState = CursorBarState()
    @State private var longPressTask: Task<(), any Error>?
    @State private var availableWidth: CGFloat = 0

    @MainActor
    private var fontSize: CGFloat {
        Design.fonts.resultViewFontSize(userPrefrerence: Extension.SettingProvider.resultViewFontSize)
    }

    @MainActor
    fileprivate var itemWidth: CGFloat {
        fontSize * 1.05
    }

    @MainActor
    fileprivate var viewWidth: CGFloat {
        max((availableWidth > 0 ? availableWidth : variableStates.interfaceSize.width) - 88, itemWidth)
    }

    static func cursorOffset(at localX: CGFloat, width: CGFloat, itemWidth: CGFloat) -> Int {
        Int(((localX - width / 2) / itemWidth).rounded(.toNearestOrAwayFromZero))
    }

    @MainActor
    var swipeGesture: some Gesture {
        // 折り目を避けるとバーの位置が変わるので、タップ位置もバー内の座標で見ています。
        DragGesture(minimumDistance: 0, coordinateSpace: .local)
            .updating($isTouching) { _, isTouching, _ in
                isTouching = true
            }
            .onChanged { value in
                switch swipeGestureState {
                case .inactive:
                    KeyboardFeedback<Extension>.prepareSlideTick()
                    swipeGestureState = .tap
                case .tap:
                    if value.startLocation.distance(to: value.location) > CursorDrag.activationDistance {
                        swipeGestureState = .moving(CursorDrag(x: value.location.x))
                    }
                case var .moving(drag):
                    let steps = drag.advance(to: value.location.x)
                    swipeGestureState = .moving(drag)
                    move(steps)
                }
            }
            .onEnded { value in
                if swipeGestureState == .tap {
                    let offset = Self.cursorOffset(
                        at: value.startLocation.x,
                        width: availableWidth > 0 ? availableWidth : variableStates.interfaceSize.width,
                        itemWidth: itemWidth
                    )
                    withAnimation(.easeOut(duration: 0.1)) {
                        move(cursorBarState.distance(toTapped: cursorBarState.centerIndex + offset))
                    }
                }
                finishSwipe()
            }
    }

    private func finishSwipe() {
        let wasMoving = swipeGestureState.drag != nil
        withAnimation(.easeOut(duration: 0.1)) {
            swipeGestureState = .inactive
        }
        guard wasMoving else {
            return
        }
        Task {
            try await Task.sleep(for: .milliseconds(200))
            if swipeGestureState.drag == nil {
                showSurroundingText()
            }
        }
    }

    private func move(_ count: Int) {
        guard count != 0 else {
            return
        }
        let step: CursorBarState.Step
        if variableStates.surroundingText.centerText.isEmpty {
            step = cursorBarState.step(count)
        } else {
            step = .init(distance: count.signum(), leavesLine: true)
        }
        awaitsLineChange = step.leavesLine
        feelsLineChange = step.leavesLine
        if !step.leavesLine {
            KeyboardFeedback<Extension>.slideTick()
        }
        action.registerAction(.moveCursor(step.distance), variableStates: variableStates)
    }

    private func showSurroundingText() {
        let text = variableStates.surroundingText
        let changed = withAnimation(.easeOut(duration: 0.1)) {
            cursorBarState.updateLine(leftText: text.leftSideText + text.centerText, rightText: text.rightSideText)
        }
        if changed, feelsLineChange {
            feelsLineChange = false
            KeyboardFeedback<Extension>.slideTick()
        }
    }

    private func surroundingTextDidChange() {
        let text = variableStates.surroundingText
        let isOwnMove = swipeGestureState.drag != nil && !awaitsLineChange
            && cursorBarState.showsSameLine(leftText: text.leftSideText + text.centerText, rightText: text.rightSideText)
        if !isOwnMove {
            showSurroundingText()
        }
    }

    private var centerColor: Color {
        theme.pushedKeyFillColor.color
    }

    private var edgeColor: Color {
        theme.backgroundColor.color
    }

    private var symbolsFontWeight: Font.Weight {
        theme.textFont.weight
    }

    private var symbolsColor: Color {
        theme.resultTextColor.color
    }

    @MainActor
    private var background: some View {
        RadialGradient(gradient: Gradient(colors: [centerColor, edgeColor]), center: .center, startRadius: 1, endRadius: viewWidth / 2)
            .clipShape(.rect(cornerRadius: 20))
            .gesture(swipeGesture)
    }

    private func symbolFont(size: CGFloat) -> Font {
        .system(size: size, weight: symbolsFontWeight, design: .default)
    }

    @MainActor
    private var textView: some View {
        HStack(spacing: .zero) {
            // 多めに描画しておく
            ForEach(cursorBarState.displayLeftIndex - 4 ..< cursorBarState.displayRightIndex + 4, id: \.self) { i in
                Text(verbatim: cursorBarState.item(at: i))
                    .keyboardFont(Extension.SettingProvider.keyboardFont.textFont(size: fontSize, weight: .bold))
                    .fixedSize()
                    .frame(width: itemWidth)
            }
        }
        .offset(x: -(swipeGestureState.drag?.progress ?? 0) * itemWidth)
        .allowsHitTesting(false)
        .foregroundStyle(theme.resultTextColor.color.opacity(0.4))
        .frame(width: viewWidth)
        .clipped()
    }

    @MainActor
    private var foregroundButtons: some View {
        ZStack(alignment: .center) {
            textView
            HStack(spacing: .zero) {
                Image(systemName: "chevron.left.2")
                    .font(symbolFont(size: 18))
                    .foregroundStyle(symbolsColor)
                    .padding()
                    .accessibilityLabel("カーソルを左に移動")
                    .accessibilityAddTraits(.isButton)
                    .accessibilityAction {
                        move(-1)
                    }
                    .overlay {
                        TouchDownAndTouchUpGestureView {
                            self.startLongPress(offset: -1)
                        } touchMovedCallBack: { state in
                            if state.distance > 20 { // 20以上動いたらダメ
                                self.longPressTask?.cancel()
                            }
                        } touchUpCallBack: { gestureState in
                            self.longPressTask?.cancel()
                            if gestureState.time < 0.4 {
                                withAnimation(.linear(duration: 0.15)) {
                                    move(-1)
                                }
                                KeyboardFeedback<Extension>.cursorMoveSound()
                            }
                        } touchCancelCallBack: {
                            self.longPressTask?.cancel()
                        }
                    }
                Spacer()
                Text(verbatim: "│")
                    .font(.system(size: fontSize + 4))
                    .foregroundStyle(symbolsColor)
                    .allowsHitTesting(false)
                Spacer()
                Image(systemName: "chevron.right.2")
                    .font(symbolFont(size: 18))
                    .foregroundStyle(symbolsColor)
                    .padding()
                    .accessibilityLabel("カーソルを右に移動")
                    .accessibilityAddTraits(.isButton)
                    .accessibilityAction {
                        move(1)
                    }
                    .overlay {
                        TouchDownAndTouchUpGestureView {
                            self.startLongPress(offset: 1)
                        } touchMovedCallBack: { state in
                            if state.distance > 20 { // 20以上動いたらダメ
                                self.longPressTask?.cancel()
                            }
                        } touchUpCallBack: { gestureState in
                            self.longPressTask?.cancel()
                            if gestureState.time < 0.4 {
                                withAnimation(.linear(duration: 0.15)) {
                                    move(1)
                                }
                                KeyboardFeedback<Extension>.cursorMoveSound()
                            }
                        } touchCancelCallBack: {
                            self.longPressTask?.cancel()
                        }
                    }
            }
        }
        // バーが消えると指を離した通知が届かないことがある
        .onDisappear {
            self.longPressTask?.cancel()
        }
    }

    var body: some View {
        background
            .overlay {
                foregroundButtons
            }
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width in
                if width > 0 { availableWidth = width }
            }
            .onChange(of: viewWidth, initial: true) { _, _ in
                cursorBarState.updateItemCount(viewWidth: viewWidth, itemWidth: itemWidth)
                let surroundingText = variableStates.surroundingText
                cursorBarState.updateLine(leftText: surroundingText.leftSideText + surroundingText.centerText, rightText: surroundingText.rightSideText)
            }
            .onChange(of: variableStates.surroundingText) { _, _ in
                surroundingTextDidChange()
            }
            .onChange(of: isTouching) { _, isTouching in
                if !isTouching, swipeGestureState != .inactive {
                    finishSwipe()
                }
            }
    }

    @MainActor
    private func startLongPress(offset: Int) {
        self.longPressTask?.cancel()
        self.longPressTask = Task {
            // 0.4秒待つ
            try await Task.sleep(nanoseconds: 0_400_000_000)
            while !Task.isCancelled {
                withAnimation(.linear(duration: 0.05)) {
                    move(offset)
                }
                KeyboardFeedback<Extension>.cursorMoveSound()
                try await Task.sleep(nanoseconds: 0_100_000_000)
            }
        }
    }
}
