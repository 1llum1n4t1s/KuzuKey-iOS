//
//  ResizingRect.swift
//  SwiftUI-Playground
//
//  Created by ensan on 2021/03/11.
//

import KeyboardThemes
import SwiftUI

/// キーボードの大きさと位置を変える画面。実際のキーボードを枠で囲み、枠を直接つまんで動かす。
@MainActor
private struct ResizingEditor<Extension: ApplicationSpecificKeyboardViewExtension, Content: View>: View {
    @Binding var size: CGSize
    @Binding var position: CGPoint
    @Binding var bottomOffset: CGFloat
    let defaultSize: CGSize
    let content: Content

    private struct Drag {
        let handle: KeyboardResizeBounds.Handle
        let start: KeyboardResizeFrame
        let startTranslation: CGSize
    }

    /// つまみを押せる範囲
    private static var hitThickness: CGFloat { 44 }

    @Environment(VariableStates.self) private var variableStates
    @Environment(Extension.Theme.self) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @GestureState private var isDragging = false
    @State private var drag: Drag?

    private var bounds: KeyboardResizeBounds {
        .init(
            containerWidth: defaultSize.width,
            defaultHeight: defaultSize.height,
            maximumHeight: variableStates.maximumHeight - KeyboardResizeBounds.toolbarHeight
        )
    }

    private var frame: KeyboardResizeFrame {
        .init(size: size, x: position.x, bottomOffset: bottomOffset)
    }

    private var origin: CGPoint {
        .init(
            x: (defaultSize.width - size.width) / 2 + position.x,
            y: variableStates.maximumHeight - bottomOffset - size.height
        )
    }

    private var accentColor: Color {
        theme.keyAccentColor ?? theme.resultTextColor.color
    }

    var body: some View {
        ZStack(alignment: .topLeading) {
            hint
            content
                .frame(width: size.width, height: size.height)
                .disabled(true)
                .accessibilityHidden(true)
                // 今は入力できないことを示し、枠とつまみを目立たせる
                .opacity(0.6)
                .offset(x: origin.x, y: origin.y)
            frameOverlay
                .frame(width: size.width, height: size.height)
                .offset(x: origin.x, y: origin.y)
            toolbar
                .frame(width: defaultSize.width)
        }
        .frame(width: defaultSize.width, height: variableStates.maximumHeight, alignment: .topLeading)
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        // 指を離したときのほか、操作が途中で打ち切られたときにも呼ばれる
        .onChange(of: isDragging) { (_, isDragging) in
            if !isDragging {
                self.drag = nil
                self.store()
            }
        }
    }

    // MARK: 上に並べるボタン

    private var toolbar: some View {
        HStack(spacing: 8) {
            Button {
                KeyboardFeedback<Extension>.reset()
                self.applyAndStore(bounds.defaultFrame)
            } label: {
                Text("リセット")
                    .padding(.horizontal, 12)
                    .frame(height: 36)
                    .background(PanelButtonBackground<Extension>(isSelected: false))
                    .foregroundStyle(theme.textColor.color)
                    .frame(height: 44)
                    .contentShape(Rectangle())
            }
            .disabled(bounds.isDefault(frame))
            .opacity(bounds.isDefault(frame) ? 0.4 : 1)
            Spacer(minLength: 0)
            HStack(spacing: 4) {
                alignmentButton(.left, title: "左に寄せる", systemImage: "keyboard.onehanded.left")
                alignmentButton(.full, title: "幅いっぱいにする", systemImage: "keyboard")
                alignmentButton(.right, title: "右に寄せる", systemImage: "keyboard.onehanded.right")
            }
            Spacer(minLength: 0)
            Button(action: finish) {
                Text("完了")
                    .bold()
                    .padding(.horizontal, 16)
                    .frame(height: 36)
                    .foregroundStyle(theme.keyAccentColor == nil ? theme.textColor.color : theme.keyAccentTextColor)
                    .background(theme.keyAccentColor ?? theme.specialKeyFillColor.color, in: RoundedRectangle(cornerRadius: 8))
                    .frame(height: 44)
                    .contentShape(Rectangle())
            }
        }
        .font(.subheadline)
        .lineLimit(1)
        .minimumScaleFactor(0.7)
        .buttonStyle(.plain)
        .padding(.horizontal, 7.5)
    }

    private func alignmentButton(_ alignment: KeyboardResizeBounds.Alignment, title: LocalizedStringKey, systemImage: String) -> some View {
        let isSelected = bounds.alignment(of: frame) == alignment
        return Button {
            KeyboardFeedback<Extension>.tabOrOtherKey()
            self.applyAndStore(bounds.frame(frame, aligned: alignment))
        } label: {
            Image(systemName: systemImage)
                .font(.system(size: 18))
                .frame(width: 44, height: 36)
                .foregroundStyle(theme.textColor.color)
                .background(PanelButtonBackground<Extension>(isSelected: isSelected))
                .frame(height: 44)
                .contentShape(Rectangle())
        }
        .accessibilityLabel(Text(title))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    /// ボタンと枠の間が空いているときだけ、操作の説明を出す。
    @ViewBuilder
    private var hint: some View {
        let space = origin.y - KeyboardResizeBounds.toolbarHeight
        if space >= 32 {
            Text("枠の端をドラッグして大きさを、中をドラッグして位置を変えます")
                .font(.footnote)
                .multilineTextAlignment(.center)
                .minimumScaleFactor(0.7)
                .foregroundStyle(theme.resultTextColor.color)
                .padding(.horizontal, 16)
                .frame(width: defaultSize.width, height: space)
                .offset(y: KeyboardResizeBounds.toolbarHeight)
        }
    }

    // MARK: 枠とつまみ

    private var frameOverlay: some View {
        // 枠が画面の端に付いているときも、押せる幅が減らないようにする
        let leftOutside = max(0, min(12, origin.x))
        let rightOutside = max(0, min(12, defaultSize.width - origin.x - size.width))
        let topOutside: CGFloat = 8
        let sideHeight = max(0, size.height - Self.hitThickness + topOutside)
        return ZStack {
            Color.clear
                .contentShape(Rectangle())
                .gesture(dragGesture(.body))
                .accessibilityHidden(true)
            RoundedRectangle(cornerRadius: 10)
                .strokeBorder(accentColor, lineWidth: 2)
                // 一番下の段のキーに線を重ねない
                .padding(.bottom, -Design.keyboardScreenBottomPadding)
                .allowsHitTesting(false)
            grip(width: 6, height: 48)
                .padding(.leading, leftOutside)
                // 上のつまみを避けた範囲の中で、枠の縦の中央に描く
                .offset(y: -(Self.hitThickness - topOutside) / 2)
                .frame(width: Self.hitThickness, height: sideHeight, alignment: .leading)
                .contentShape(Rectangle())
                .gesture(dragGesture(.left))
                .resizeAccessibility("キーボードの左端", percent: widthPercent) { self.adjust(.left, wider: $0) }
                .offset(x: -leftOutside)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
            grip(width: 6, height: 48)
                .padding(.trailing, rightOutside)
                .offset(y: -(Self.hitThickness - topOutside) / 2)
                .frame(width: Self.hitThickness, height: sideHeight, alignment: .trailing)
                .contentShape(Rectangle())
                .gesture(dragGesture(.right))
                .resizeAccessibility("キーボードの右端", percent: widthPercent) { self.adjust(.right, wider: $0) }
                .offset(x: rightOutside)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
            grip(width: 64, height: 6)
                .padding(.top, topOutside)
                .frame(width: size.width, height: Self.hitThickness, alignment: .top)
                .contentShape(Rectangle())
                .gesture(dragGesture(.top))
                .resizeAccessibility("キーボードの高さ", percent: Int((size.height / defaultSize.height * 100).rounded())) { self.adjust(.top, wider: $0) }
                .offset(y: -topOutside)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        }
    }

    private func grip(width: CGFloat, height: CGFloat) -> some View {
        Capsule()
            .fill(accentColor)
            .frame(width: width, height: height)
    }

    private var widthPercent: Int {
        Int((size.width / defaultSize.width * 100).rounded())
    }

    private func dragGesture(_ handle: KeyboardResizeBounds.Handle) -> some Gesture {
        // 枠と一緒に動く座標で測ると、動かした分だけずれる
        DragGesture(minimumDistance: 0, coordinateSpace: .global)
            .updating($isDragging) { (_, state, _) in
                state = true
            }
            .onChanged { value in
                let drag = self.drag ?? .init(handle: handle, start: frame, startTranslation: value.translation)
                self.drag = drag
                // 二本の指で別のつまみを同時に動かさない
                guard drag.handle == handle else {
                    return
                }
                let translation = CGSize(
                    width: value.translation.width - drag.startTranslation.width,
                    height: value.translation.height - drag.startTranslation.height
                )
                let newFrame = bounds.frame(dragging: handle, from: drag.start, by: translation)
                if !bounds.snaps(of: newFrame).subtracting(bounds.snaps(of: frame)).isEmpty {
                    KeyboardFeedback<Extension>.impactOnMainActor(intensity: 0.6)
                }
                self.apply(newFrame)
            }
    }

    /// 読み上げの上下スワイプで、少しずつ大きさを変える。
    private func adjust(_ handle: KeyboardResizeBounds.Handle, wider: Bool) {
        // 吸い付く幅より大きく動かさないと、同じ大きさから動けない
        let step: CGFloat = wider ? 12 : -12
        let translation: CGSize = switch handle {
        case .top: .init(width: 0, height: -step)
        case .left: .init(width: -step, height: 0)
        case .right, .body: .init(width: step, height: 0)
        }
        self.apply(bounds.frame(dragging: handle, from: frame, by: translation))
        self.store()
    }

    // MARK: 反映と保存

    private func apply(_ frame: KeyboardResizeFrame) {
        self.size = frame.size
        self.position = CGPoint(x: frame.x, y: 0)
        self.bottomOffset = frame.bottomOffset
    }

    private func applyAndStore(_ frame: KeyboardResizeFrame) {
        withAnimation(reduceMotion ? nil : .snappy(duration: 0.25)) {
            self.apply(frame)
        }
        self.store()
    }

    private func store() {
        // 今の大きさには以前の「高さ」の設定も掛かっているので、保存した後は掛けない
        variableStates.heightScaleFromKeyboardHeightSetting = 1
        guard !variableStates.ignoresStoredSize else {
            return
        }
        variableStates.keyboardInternalSettingManager.update(\.oneHandedModeSetting) { value in
            value.set(
                orientation: variableStates.keyboardOrientation,
                size: size,
                position: position,
                bottomOffset: bottomOffset
            )
        }
    }

    private func finish() {
        KeyboardFeedback<Extension>.tabOrOtherKey()
        self.store()
        variableStates.setResizingMode(bounds.isDefault(frame) ? .fullwidth : .onehanded)
    }
}

private extension View {
    func resizeAccessibility(_ label: LocalizedStringKey, percent: Int, adjust: @escaping (_ wider: Bool) -> Void) -> some View {
        self
            .accessibilityElement()
            .accessibilityLabel(Text(label))
            .accessibilityValue(Text(verbatim: "\(percent)%"))
            .accessibilityAdjustableAction { direction in
                switch direction {
                case .increment: adjust(true)
                case .decrement: adjust(false)
                @unknown default: break
                }
            }
    }
}

@MainActor
struct ResizingBindingFrame<Extension: ApplicationSpecificKeyboardViewExtension>: ViewModifier {
    private let initialSize: CGSize
    @Binding private var position: CGPoint
    @Binding private var size: CGSize
    @Binding private var bottomOffset: CGFloat
    @Environment(VariableStates.self) private var variableStates
    @Environment(Extension.Theme.self) private var theme
    @Environment(\.userActionManager) private var action
    private var hideResetButtonInOneHandedMode: Bool {
        Extension.SettingProvider.hideResetButtonInOneHandedMode
    }
    init(
        size: Binding<CGSize>,
        position: Binding<CGPoint>,
        bottomOffset: Binding<CGFloat>,
        initialSize: CGSize
    ) {
        self.initialSize = initialSize
        self._size = size
        self._position = position
        self._bottomOffset = bottomOffset
    }

    private var isAtDefaultWidth: Bool {
        // 浮動小数点数の計算誤差を考慮し、0.1ポイント未満の差は「同じ」と見なします
        abs(self.size.width - self.initialSize.width) <= 0.1
    }

    private func editButton(_ title: LocalizedStringKey, systemImage: String, size: CGFloat, action: @escaping () -> Void) -> some View {
        Button {
            KeyboardFeedback<Extension>.tabOrOtherKey()
            action()
        } label: {
            Image(systemName: systemImage)
                .font(.system(size: size * 0.42))
                .foregroundStyle(theme.textColor.color)
                .frame(width: size, height: size)
                .background(PanelButtonBackground<Extension>(isSelected: false))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(title))
    }

    /// 片側に寄せたときに空く余白へ置くボタン
    @ViewBuilder
    private func editButtons(availableWidth: CGFloat) -> some View {
        let buttonSize = min(44, availableWidth - 8)
        // 押せる大きさを取れないときは表示しない
        if buttonSize >= 16 {
            VStack(spacing: 8) {
                editButton("サイズ調整", systemImage: "aspectratio", size: buttonSize) {
                    action.registerAction(.enableResizingMode, variableStates: variableStates)
                }
                editButton("全幅に戻す", systemImage: "arrow.up.backward.and.arrow.down.forward", size: buttonSize) {
                    variableStates.setResizingMode(.fullwidth)
                    variableStates.heightScaleFromKeyboardHeightSetting = 1
                }
            }
            .frame(width: availableWidth)
            .frame(maxHeight: .infinity)
        }
    }

    func body(content: Content) -> some View {
        switch variableStates.resizingState {
        case .onehanded:
            // 親Viewに対して、そのサイズを教えてくれるGeometryReaderを重ねる
            VStack(spacing: 0) {
                content
                    .frame(width: size.width, height: size.height)
                Color.clear
                    .frame(height: bottomOffset)
                    .allowsHitTesting(false)
            }
            .frame(width: size.width, height: size.height + bottomOffset, alignment: .top)
            .offset(x: position.x, y: 0)
            .overlay {
                if !hideResetButtonInOneHandedMode && !isAtDefaultWidth {
                    let margin = (initialSize.width - size.width) / 2
                    let leftMargin = margin + position.x
                    let rightMargin = margin - position.x
                    // 左右の広い方の余白にボタンを置く
                    editButtons(availableWidth: max(leftMargin, rightMargin))
                        .frame(width: initialSize.width, alignment: leftMargin >= rightMargin ? .leading : .trailing)
                }
            }

        case .fullwidth:
            content
        case .resizing:
            ResizingEditor<Extension, Content>(
                size: $size,
                position: $position,
                bottomOffset: $bottomOffset,
                defaultSize: initialSize,
                content: content
            )
        }
    }
}

extension View {
    @MainActor func resizingFrame<Extension: ApplicationSpecificKeyboardViewExtension>(
        size: Binding<CGSize>,
        position: Binding<CGPoint>,
        bottomOffset: Binding<CGFloat>,
        initialSize: CGSize,
        extension: Extension.Type
    ) -> some View {
        self.modifier(
            ResizingBindingFrame<Extension>(
                size: size,
                position: position,
                bottomOffset: bottomOffset,
                initialSize: initialSize
            )
        )
    }
}
