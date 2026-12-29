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

    private var hitHeight: CGFloat {
        Design.keyboardBarAreaHeight(
            interfaceHeight: variableStates.interfaceSize.height,
            context: variableStates.layoutContext
        )
    }

    init(isResultViewExpanded: Binding<Bool>) {
        self._isResultViewExpanded = isResultViewExpanded
    }

    private var tabBarButton: some View {
        TabBarButton<Extension>()
            .offset(y: variableStates.barContentOffset)
            .zIndex(10)
    }

    var body: some View {
        let showsWidth = CandidateCharacterWidth.needsMarks(in: variableStates.resultModel.resultData)
        Group {
            if variableStates.resultModel.displayState == .nothing {
                TabBarView<Extension>()
                    .frame(maxHeight: .infinity)
            } else {
                HStack {
                    if variableStates.resultModel.displayState == .predictions {
                        tabBarButton
                        Spacer()
                    }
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
                                                    attributedText: Design.fonts.forceJapaneseFont(
                                                        text: value,
                                                        theme: theme,
                                                        userSizePrefrerence: Extension.SettingProvider.resultViewFontSize
                                                    ),
                                                    showsWidth: showsWidth
                                                )
                                            })
                                            .buttonStyle(ResultButtonStyle<Extension>(height: buttonHeight, hitHeight: hitHeight, contentOffset: variableStates.barContentOffset, selected: .init(selection: variableStates.resultModel.selection, index: data.id)))
                                            .accessibilityIdentifier("keyboard-candidate-\(data.id)")
                                            .accessibilityAddTraits(variableStates.resultModel.selection == data.id ? .isSelected : [])
                                            .contextMenu {
                                                ResultContextMenuView(candidate: data.candidate, displayResetLearningButton: Extension.SettingProvider.canResetLearningForCandidate, index: data.id)
                                            }
                                            .id(data.id)
                                        } else {
                                            Text(Design.fonts.forceJapaneseFont(text: value, theme: theme, userSizePrefrerence: Extension.SettingProvider.resultViewFontSize))
                                                .underline(true, color: theme.keyAccentColor ?? theme.resultTextColor.color)
                                                .offset(y: variableStates.barContentOffset)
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
                                        .buttonStyle(ResultButtonStyle<Extension>(height: buttonHeight, hitHeight: hitHeight, contentOffset: variableStates.barContentOffset, selected: .init(selection: variableStates.resultModel.selection, index: data.id)))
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
                    .zIndex(0)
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
                        .buttonStyle(ResultButtonStyle<Extension>(height: buttonHeight))
                        .accessibilityLabel("変換候補を開く")
                        .padding(.trailing, 10)
                        .offset(y: variableStates.barContentOffset)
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
    private let contentOffset: CGFloat
    private let userSizePreference: Double
    private let selected: SelectionState

    @Environment(Extension.Theme.self) private var theme

    @MainActor init(height: CGFloat, hitHeight: CGFloat? = nil, contentOffset: CGFloat = 0, selected: SelectionState = .nothing) {
        self.userSizePreference = Extension.SettingProvider.resultViewFontSize
        self.height = height
        self.hitHeight = hitHeight
        self.contentOffset = contentOffset
        self.selected = selected
    }

    private func background(configuration: Configuration) -> any ShapeStyle {
        if configuration.isPressed {
            theme.pushedKeyFillColor.color.opacity(0.5)
        } else {
            switch self.selected {
            case .nothing: theme.resultBackgroundColor.color
            case .this:
                if let accentColor = theme.accentColor {
                    accentColor.color
                } else {
                    Material.thin
                }
            case .other: theme.resultBackgroundColor.color.opacity(0.5)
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
            .clipShape(.rect(cornerRadius: 5.0))
            .compositingGroup()
            .offset(y: contentOffset)
            // 候補の見た目はそのままで、間の余白もタップできるようにしています。
            .padding(.horizontal, hitHeight == nil ? 0 : 5)
            .frame(minHeight: hitHeight)
            .contentShape(Rectangle())
            .animation(nil, value: configuration.isPressed)
    }
}
