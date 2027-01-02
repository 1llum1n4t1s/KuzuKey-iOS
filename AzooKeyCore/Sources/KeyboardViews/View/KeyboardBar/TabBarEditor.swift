import KeyboardThemes
import SwiftUI

struct TabBarEditorBar<Extension: ApplicationSpecificKeyboardViewExtension>: View {
    let kinds: [TabBarItemKind]
    let height: CGFloat

    private struct Drag: Equatable {
        var kind: TabBarItemKind
        var x: CGFloat
        var hasMoved = false
    }

    private static var coordinateSpace: String { "TabBarEditorBar" }
    private static var horizontalPadding: CGFloat { 4 }
    private static var dragThreshold: CGFloat { 8 }

    @Environment(Extension.Theme.self) private var theme
    @Environment(VariableStates.self) private var variableStates
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var drag: Drag?
    @State private var availableWidth: CGFloat = 0
    @GestureState private var isPressing = false

    private var slotWidth: CGFloat {
        let width: CGFloat = availableWidth > 0 ? availableWidth : variableStates.interfaceSize.width
        return max(1, (width - Self.horizontalPadding * 2) / CGFloat(max(1, kinds.count)))
    }

    private var iconSize: CGFloat {
        min(height * 0.4, slotWidth * 0.5)
    }

    private func index(at x: CGFloat) -> Int {
        min(max(0, Int((x - Self.horizontalPadding) / slotWidth)), kinds.count - 1)
    }

    private func dragOffset(_ kind: TabBarItemKind, index: Int) -> CGFloat {
        guard let drag, drag.kind == kind, drag.hasMoved else {
            return 0
        }
        return drag.x - (Self.horizontalPadding + slotWidth * (CGFloat(index) + 0.5))
    }

    private func update(_ change: (inout TabBarPreference) -> Void) {
        KeyboardFeedback<Extension>.tabOrOtherKey()
        withAnimation(reduceMotion ? nil : .snappy(duration: 0.2)) {
            variableStates.keyboardInternalSettingManager.update(\.tabBarPreference, process: change)
        }
    }

    private func canRemove(_ kind: TabBarItemKind) -> Bool {
        variableStates.keyboardInternalSettingManager.tabBarPreference.canRemove(kind)
    }

    private func remove(_ kind: TabBarItemKind) {
        guard canRemove(kind) else {
            return
        }
        self.update { $0.remove(kind) }
    }

    private func move(_ kind: TabBarItemKind, to index: Int) {
        guard kinds.indices.contains(index), kinds[index] != kind else {
            return
        }
        let target = kinds[index]
        self.update { $0.move(kind, to: target) }
    }

    private func gesture(_ kind: TabBarItemKind) -> some Gesture {
        DragGesture(minimumDistance: 0, coordinateSpace: .named(Self.coordinateSpace))
            .updating($isPressing) { _, isPressing, _ in
                isPressing = true
            }
            .onChanged { value in
                var current = drag ?? Drag(kind: kind, x: value.location.x)
                guard current.kind == kind else {
                    return
                }
                current.x = value.location.x
                current.hasMoved = current.hasMoved || hypot(value.translation.width, value.translation.height) >= Self.dragThreshold
                self.drag = current
                if current.hasMoved {
                    self.move(kind, to: index(at: current.x))
                }
            }
            .onEnded { _ in
                guard let drag, drag.kind == kind else {
                    return
                }
                self.endDrag()
                if !drag.hasMoved {
                    self.remove(kind)
                }
            }
    }

    private func endDrag() {
        withAnimation(reduceMotion ? nil : .snappy(duration: 0.2)) {
            self.drag = nil
        }
    }

    private func item(_ kind: TabBarItemKind, index: Int) -> some View {
        let isDragged = drag?.kind == kind && drag?.hasMoved == true
        return TabBarItemLabelView(label: kind.label, size: iconSize, barHeight: height)
            .lineLimit(1)
            .minimumScaleFactor(0.5)
            .foregroundStyle(theme.textColor.color)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(PanelButtonBackground<Extension>(isPressed: isDragged))
            .overlay(alignment: .topTrailing) {
                if canRemove(kind) {
                    Image(systemName: "minus.circle.fill")
                        .font(.system(size: 14))
                        .symbolRenderingMode(.palette)
                        .foregroundStyle(.white, .red)
                        .offset(x: 2, y: -2)
                }
            }
            .padding(.horizontal, 3)
            .padding(.vertical, 5)
            .contentShape(Rectangle())
            .scaleEffect(isDragged ? 1.08 : 1)
            .offset(x: dragOffset(kind, index: index))
            .zIndex(isDragged ? 1 : 0)
            .gesture(gesture(kind))
            .accessibilityElement()
            .accessibilityLabel(Text(kind.title))
            .accessibilityAddTraits(.isButton)
            .accessibilityHint(canRemove(kind) ? Text("押すとタブバーから外します") : Text(verbatim: ""))
            .accessibilityAction { self.remove(kind) }
            .accessibilityActions {
                if index > 0 {
                    Button("左へ移動") { self.move(kind, to: index - 1) }
                }
                if index < kinds.count - 1 {
                    Button("右へ移動") { self.move(kind, to: index + 1) }
                }
            }
    }

    var body: some View {
        HStack(spacing: 0) {
            ForEach(Array(kinds.enumerated()), id: \.element) { index, kind in
                item(kind, index: index)
            }
        }
        .padding(.horizontal, Self.horizontalPadding)
        .frame(height: height)
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width in
            availableWidth = width
        }
        .coordinateSpace(.named(Self.coordinateSpace))
        .onChange(of: isPressing) { _, isPressing in
            if !isPressing {
                self.endDrag()
            }
        }
    }
}

@MainActor
struct TabBarEditorTab<Extension: ApplicationSpecificKeyboardViewExtension>: View {
    @Environment(VariableStates.self) private var variableStates
    @Environment(Extension.Theme.self) private var theme
    @Environment(\.userActionManager) private var action
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var metrics: PaletteMetrics {
        .init(variableStates)
    }

    private var preference: TabBarPreference {
        variableStates.keyboardInternalSettingManager.tabBarPreference
    }

    private var addableKinds: [TabBarItemKind] {
        preference.addableKinds(includesClipboardHistory: variableStates.showsClipboardHistoryInTabBar)
    }

    private var columnCount: Int {
        max(1, min(3, Int(metrics.gridWidth / 160)))
    }

    private func update(_ change: (inout TabBarPreference) -> Void) {
        KeyboardFeedback<Extension>.tabOrOtherKey()
        withAnimation(reduceMotion ? nil : .snappy(duration: 0.2)) {
            variableStates.keyboardInternalSettingManager.update(\.tabBarPreference, process: change)
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            ScrollView(.vertical) {
                VStack(spacing: 8) {
                    Text("上のボタンは、ドラッグで並べ替え、タップで外せます。")
                        .font(.subheadline)
                        .multilineTextAlignment(.center)
                        .padding(.vertical, 4)
                    Text(addableKinds.isEmpty ? "すべてのボタンを並べています" : "追加できるボタン")
                        .font(.caption.weight(.semibold))
                        .frame(maxWidth: .infinity, alignment: addableKinds.isEmpty ? .center : .leading)
                        .accessibilityAddTraits(.isHeader)
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: columnCount), spacing: 6) {
                        ForEach(addableKinds, id: \.self) { kind in
                            addButton(kind)
                        }
                    }
                }
                .padding(.horizontal, Design.panelHorizontalPadding)
                .padding(.vertical, 4)
            }
            .frame(maxHeight: .infinity)
            footer
        }
        .foregroundStyle(theme.resultTextColor.color)
        .frame(width: variableStates.interfaceSize.width, height: metrics.keysHeight)
        .dynamicTypeSize(...Design.maximumDynamicTypeSize)
    }

    private func addButton(_ kind: TabBarItemKind) -> some View {
        Button {
            self.update { $0.add(kind) }
        } label: {
            HStack(spacing: 8) {
                TabBarItemLabelView(label: kind.label, size: 17, barHeight: 0)
                    .frame(width: 36)
                Text(kind.title)
                    .font(.subheadline)
                Spacer(minLength: 0)
                Image(systemName: "plus.circle.fill")
                    .symbolRenderingMode(.palette)
                    .foregroundStyle(.white, .green)
            }
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .foregroundStyle(theme.textColor.color)
            .padding(.horizontal, 8)
            .frame(height: 44)
            .background(PanelButtonBackground<Extension>())
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(kind.title))
        .accessibilityHint("押すとタブバーに追加します")
    }

    private var footer: some View {
        HStack(spacing: 6) {
            footerButton("最初の並びに戻す") {
                self.update { $0 = .initialValue }
            }
            .disabled(preference == .initialValue)
            .opacity(preference == .initialValue ? 0.5 : 1)
            footerButton("完了", isSelected: true) {
                KeyboardFeedback<Extension>.tabOrOtherKey()
                self.action.registerActions([.setTabBar(.off), .moveTab(.system(.last_tab))], variableStates: variableStates)
            }
        }
        .padding(.horizontal, Design.panelHorizontalPadding)
        .padding(.vertical, 2)
        .frame(height: max(44, metrics.categoryBarHeight))
    }

    private func footerButton(_ title: LocalizedStringKey, isSelected: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.subheadline.weight(isSelected ? .bold : .regular))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .foregroundStyle(theme.textColor.color)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(PanelButtonBackground<Extension>(isSelected: isSelected))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
