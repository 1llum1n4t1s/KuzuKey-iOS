//
//  ResultBar.swift
//  azooKey
//
//  Created by ensan on 2023/03/19.
//  Copyright © 2023 ensan. All rights reserved.
//

import SwiftUI
import SwiftUIUtils
import SwiftUtils

@MainActor
struct ResultBar<Extension: ApplicationSpecificKeyboardViewExtension>: View {
    @Environment(Extension.Theme.self) private var theme
    @Environment(\.userActionManager) private var action
    @Environment(VariableStates.self) private var variableStates
    @Binding private var isResultViewExpanded: Bool

    private var buttonWidth: CGFloat {
        Design.keyboardBarHeight(
            interfaceHeight: variableStates.interfaceSize.height,
            context: variableStates.layoutContext
        ) * 0.5
    }
    private var buttonHeight: CGFloat {
        Design.keyboardBarHeight(
            interfaceHeight: variableStates.interfaceSize.height,
            context: variableStates.layoutContext
        ) * 0.6
    }

    /// 候補の文字の書体
    private var candidateFont: KeyboardTextFont {
        Design.fonts.resultTextFont(Extension.SettingProvider.keyboardFont, theme: theme, userSizePrefrerence: Extension.SettingProvider.resultViewFontSize)
    }

    private var hitHeight: CGFloat {
        Design.keyboardBarAreaHeight(
            interfaceHeight: variableStates.interfaceSize.height,
            context: variableStates.layoutContext
        )
    }

    init(isResultViewExpanded: Binding<Bool>) {
        self._isResultViewExpanded = isResultViewExpanded
    }

    /// 予測候補を閉じて、タブバーに戻すボタン。候補を開くボタンと同じ右端に置く。
    private var closeButton: some View {
        Button {
            KeyboardFeedback<Extension>.tabOrOtherKey()
            variableStates.closePredictions()
        } label: {
            Image(systemName: "xmark.circle.fill")
                .font(.system(size: buttonWidth * 0.9))
                .foregroundStyle(theme.resultTextColor.color)
                .frame(width: 44, height: hitHeight)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .dynamicTypeSize(...Design.maximumDynamicTypeSize)
        .padding(.trailing, 4)
        .accessibilityLabel("予測候補を閉じる")
    }

    var body: some View {
        let showsWidth = CandidateCharacterWidth.needsMarks(in: variableStates.resultModel.resultData)
        Group {
            if variableStates.resultModel.displayState == .nothing {
                TabBarView<Extension>()
                    .frame(maxHeight: .infinity)
            } else {
                HStack {
                    ScrollView(.horizontal, showsIndicators: false) {
                        ScrollViewReader {scrollViewProxy in
                            LazyHStack(spacing: 0) {
                                ForEach(variableStates.resultModel.resultData, id: \.id) {(data: ResultData) in
                                    switch data.candidate.label {
                                    case .text(let value):
                                        if data.candidate.inputable {
                                            Button(action: {
                                                KeyboardFeedback<Extension>.click()
                                                self.pressed(data)
                                            }, label: {
                                                CandidateText(
                                                    text: value,
                                                    font: candidateFont,
                                                    showsWidth: showsWidth
                                                )
                                            })
                                            .buttonStyle(ResultButtonStyle<Extension>(height: buttonHeight, hitHeight: hitHeight, selected: .init(selection: variableStates.resultModel.selection, index: data.id)) { variableStates.candidatePressDidChange($0, id: data.id, action: action) })
                                            .accessibilityIdentifier("keyboard-candidate-\(data.id)")
                                            .accessibilityAddTraits(variableStates.resultModel.selection == data.id ? .isSelected : [])
                                            .contextMenu {
                                                ResultContextMenuView(candidate: data.candidate, displayResetLearningButton: Extension.SettingProvider.canResetLearningForCandidate, index: data.id)
                                            }
                                            .id(data.id)
                                        } else {
                                            Text(Design.fonts.forceJapaneseFont(text: value))
                                                .underline(true, color: theme.keyAccentColor ?? theme.resultTextColor.color)
                                                .keyboardFont(candidateFont)
                                        }
                                    case .systemImage(let name, let accessibilityLabel):
                                        Button {
                                            KeyboardFeedback<Extension>.click()
                                            self.pressed(data)
                                        } label: {
                                            Image(systemName: name)
                                                .accessibilityLabel(accessibilityLabel ?? name)
                                                .font(Design.fonts.resultViewFont(theme: theme, userSizePrefrerence: Extension.SettingProvider.resultViewFontSize))
                                        }
                                        .buttonStyle(ResultButtonStyle<Extension>(height: buttonHeight, hitHeight: hitHeight, selected: .init(selection: variableStates.resultModel.selection, index: data.id)) { variableStates.candidatePressDidChange($0, id: data.id, action: action) })
                                        .accessibilityIdentifier("keyboard-candidate-\(data.id)")
                                        .accessibilityAddTraits(variableStates.resultModel.selection == data.id ? .isSelected : [])
                                        .id(data.id)
                                    }
                                }
                            }
                            .onChange(of: variableStates.resultModel.updateResult) { (_, _) in
                                scrollViewProxy.scrollTo(0, anchor: .trailing)
                            }
                            .onChange(of: variableStates.resultModel.selection) { (_, newValue) in
                                if let newValue {
                                    withAnimation(.easeIn(duration: 0.05)) {
                                        scrollViewProxy.scrollTo(newValue, anchor: .center)
                                    }
                                }
                            }
                        }
                    }
                    if variableStates.resultModel.displayState == .predictions {
                        closeButton
                    }
                    if variableStates.resultModel.displayState == .results {
                        // 候補を展開するボタン
                        Button {
                            self.expand()
                        } label: {
                            ZStack {
                                Color(white: 1, opacity: 0.001)
                                    .frame(width: buttonWidth)
                                Image(systemName: "chevron.down")
                                    .font(Design.fonts.iconImageFont(theme: theme))
                                    .frame(height: 18)
                            }
                        }
                        .buttonStyle(ResultButtonStyle<Extension>(height: buttonHeight, hitHeight: hitHeight, hitInsets: ResultButtonStyle<Extension>.toggleHitInsets(buttonWidth: buttonWidth)))
                        .accessibilityLabel("変換候補を開く")
                    }
                }
            }
        }
        .animation(.easeIn(duration: 0.2), value: variableStates.resultModel.displayState == .nothing)
    }

    private func pressed(_ data: ResultData) {
        self.action.prepareReportSuggestion(candidate: data.candidate, index: data.id, variableStates: variableStates)
        self.action.notifyComplete(data.candidate, variableStates: variableStates)
    }

    private func expand() {
        self.isResultViewExpanded = true
    }
}

struct ResultContextMenuView: View {
    @Environment(VariableStates.self) private var variableStates
    @Environment(\.userActionManager) private var action
    private let candidate: any ResultViewItemData
    private let index: Int?
    private let displayResetLearningButton: Bool

    init(candidate: any ResultViewItemData, displayResetLearningButton: Bool, index: Int? = nil) {
        self.candidate = candidate
        self.index = index
        self.displayResetLearningButton = displayResetLearningButton
    }

    var body: some View {
        Button("大きな文字で表示", systemImage: "plus.magnifyingglass") {
            if let labelText = candidate.textualRepresentation {
                variableStates.magnifyingText = labelText
                variableStates.boolStates.isTextMagnifying = true
            }
        }
        if displayResetLearningButton {
            Button("この候補の学習をリセットする", systemImage: "clear") {
                action.notifyForgetCandidate(candidate, variableStates: variableStates)
            }
        }
        if ExternalSubmission.isEnabled {
            Section(SemiStaticStates.shared.hasFullAccess ? "フィードバックを送信" : "フルアクセスが必要です") {
                Button("意図した変換ではない", systemImage: "exclamationmark.bubble") {
                    Task { @MainActor in
                        await action.notifyReportWrongConversion(candidate, index: index, variableStates: variableStates)
                    }
                }
                .disabled(!SemiStaticStates.shared.hasFullAccess)
                Button("欲しい変換がない", systemImage: "questionmark.bubble") {
                    Task { @MainActor in
                        await action.notifyReportWrongConversion(candidate, index: index, variableStates: variableStates)
                    }
                }
                .disabled(!SemiStaticStates.shared.hasFullAccess)
            }
        }
        #if DEBUG
        Button("デバッグ情報を表示する", systemImage: "ladybug.fill") {
            debug(self.candidate.getDebugInformation())
        }
        #endif
    }
}

struct ResultButtonStyle<Extension: ApplicationSpecificKeyboardViewExtension>: ButtonStyle {
    enum SelectionState: Sendable {
        case nothing
        case this
        case other
        init(selection: Int?, index: Int) {
            if let selection {
                if selection == index {
                    self = .this
                } else {
                    self = .other
                }
            } else {
                self = .nothing
            }
        }
    }
    private let height: CGFloat
    private let hitHeight: CGFloat?
    private let hitInsets: EdgeInsets
    private let userSizePreference: Double
    private let selected: SelectionState
    private let pressChanged: ((Bool) -> Void)?

    @Environment(Extension.Theme.self) private var theme

    @MainActor init(height: CGFloat, hitHeight: CGFloat? = nil, hitInsets: EdgeInsets = .init(top: 0, leading: 5, bottom: 0, trailing: 5), selected: SelectionState = .nothing, pressChanged: ((Bool) -> Void)? = nil) {
        self.userSizePreference = Extension.SettingProvider.resultViewFontSize
        self.height = height
        self.hitHeight = hitHeight
        self.hitInsets = hitInsets
        self.selected = selected
        self.pressChanged = pressChanged
    }

    /// 候補の一覧を開閉するボタンの、見た目の外側で押せる範囲。右端の余白まで広げて、幅を44pt以上にする。
    static func toggleHitInsets(buttonWidth: CGFloat) -> EdgeInsets {
        EdgeInsets(top: 0, leading: max(0, 44 - (buttonWidth + 10) - 10), bottom: 0, trailing: 10)
    }

    /// 背景と同じ色は塗らない。塗ると、端の候補がキーボードの角の丸みからはみ出して見えるため。
    private var unselectedBackground: Color {
        theme.picture == .none && theme.resultBackgroundColor == theme.backgroundColor ? .clear : theme.resultBackgroundColor.color
    }

    private func background(configuration: Configuration) -> any ShapeStyle {
        if configuration.isPressed {
            theme.highlightFillColor
        } else {
            switch self.selected {
            case .nothing: unselectedBackground
            case .this:
                if let accentColor = theme.accentColor {
                    accentColor.color
                } else {
                    Material.thin
                }
            case .other: unselectedBackground.opacity(0.5)
            }
        }
    }

    private func foregroundColor(configuration: Configuration) -> Color {
        if !configuration.isPressed, case .this = self.selected, let accentTextColor = theme.accentTextColor {
            return accentTextColor.color
        }
        return theme.resultTextColor.color
    }

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Design.fonts.resultViewFont(theme: theme, userSizePrefrerence: self.userSizePreference))
            .frame(height: height)
            .padding(.all, 5)
            .foregroundStyle(foregroundColor(configuration: configuration)) // 文字色は常に不透明度1で描画する
            .background(AnyShapeStyle(background(configuration: configuration)))
            // 端の候補の地が、キーボードの角の丸みからはみ出さない大きさにする
            .clipShape(.rect(cornerRadius: 12))
            .compositingGroup()
            // 候補の見た目はそのままで、間の余白もタップできるようにしています。
            .padding(hitHeight == nil ? EdgeInsets() : hitInsets)
            .frame(minHeight: hitHeight)
            .contentShape(Rectangle())
            .animation(nil, value: configuration.isPressed)
            .onChange(of: configuration.isPressed) { _, isPressed in
                pressChanged?(isPressed)
            }
            .onDisappear {
                if configuration.isPressed {
                    pressChanged?(false)
                }
            }
    }
}
