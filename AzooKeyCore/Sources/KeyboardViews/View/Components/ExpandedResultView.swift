//
//  ExpandedResultView.swift
//  Keyboard
//
//  Created by ensan on 2020/09/05.
//  Copyright © 2020 ensan. All rights reserved.
//

import Foundation
import SwiftUI
import SwiftUIUtils

@MainActor
struct ExpandedResultView<Extension: ApplicationSpecificKeyboardViewExtension>: View {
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

    @Environment(Extension.Theme.self) private var theme
    @Environment(\.userActionManager) private var action

    init(isResultViewExpanded: Binding<Bool>) {
        self._isResultViewExpanded = isResultViewExpanded
    }

    var body: some View {
        GeometryReader { geometry in
            let bounds = CGRect(origin: .zero, size: geometry.size)
            let frame = AvailableLayoutRegion.largest(
                in: bounds,
                avoiding: AvailableLayoutRegion.obstacles(in: geometry)
            )
            let rowWidth = frame == bounds ? variableStates.interfaceSize.width : max(0, frame.width - 30)
            content(availableWidth: rowWidth)
                .frame(width: frame.width, height: frame.height)
                .clipped()
                .allowsHitTesting(!frame.isEmpty)
                .accessibilityHidden(frame.isEmpty)
                .position(x: frame.midX, y: frame.midY)
        }
        .frame(height: variableStates.interfaceSize.height)
    }

    /// 候補の文字の書体
    private var candidateFont: KeyboardTextFont {
        Design.fonts.resultTextFont(Extension.SettingProvider.keyboardFont, theme: theme, userSizePrefrerence: Extension.SettingProvider.resultViewFontSize)
    }

    private func content(availableWidth: CGFloat) -> some View {
        let showsWidth = CandidateCharacterWidth.needsMarks(in: variableStates.resultModel.results)
        // 閉じるボタンの見た目の位置は変えずに、押せる範囲だけを上下に広げる
        let topPadding: CGFloat = 10
        let hitExtension: CGFloat = max(0, min(topPadding, 8, (44 - (buttonHeight + 10)) / 2))
        return VStack(spacing: 8 - hitExtension) {
            HStack(alignment: .center) {
                Spacer()
                    .frame(height: 18)
                // 候補をしまうボタン
                Button {
                    self.collapse()
                } label: {
                    ZStack {
                        Color(white: 1, opacity: 0.001)
                            .frame(width: buttonWidth)
                        Image(systemName: "chevron.up")
                            .font(Design.fonts.iconImageFont(theme: theme))
                            .frame(height: 18)
                    }
                }
                .buttonStyle(ResultButtonStyle<Extension>(height: buttonHeight, hitHeight: buttonHeight + 10 + hitExtension * 2, hitInsets: ResultButtonStyle<Extension>.toggleHitInsets(buttonWidth: buttonWidth)))
                .accessibilityLabel("変換候補を閉じる")
            }
            .padding(.top, topPadding - hitExtension)
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    ForEach(registerResults(results: variableStates.resultModel.results, interfaceWidth: availableWidth, showsWidth: showsWidth), id: \.id) {results in
                        Divider()
                            .padding(.leading, 4)
                        HStack(spacing: 0) {
                            ForEach(results.results, id: \.id) {datum in
                                Button {
                                    self.pressed(data: datum)
                                } label: {
                                    switch datum.candidate.label {
                                    case .text(let value):
                                        CandidateText(text: value, font: candidateFont, showsWidth: showsWidth)
                                    case .systemImage(let name, let accessibilityLabel):
                                        Image(systemName: name)
                                            .accessibilityLabel(accessibilityLabel ?? name)
                                    }
                                }
                                .buttonStyle(ResultButtonStyle<Extension>(height: 18, hitHeight: 44, hitInsets: .init(top: 0, leading: 4, bottom: 0, trailing: 4)) { variableStates.candidatePressDidChange($0, id: datum.id, action: action) })
                                .contextMenu {
                                    ResultContextMenuView(candidate: datum.candidate, displayResetLearningButton: Extension.SettingProvider.canResetLearningForCandidate)
                                }
                            }
                        }
                    }
                }
                .padding(.vertical, 3)
                .padding(.leading, 11)
            }
        }
        .frame(maxHeight: .infinity, alignment: .bottom)
    }

    private func pressed(data: ResultData) {
        self.action.prepareReportSuggestion(candidate: data.candidate, index: data.id, variableStates: variableStates)
        self.action.notifyComplete(data.candidate, variableStates: variableStates)
        self.collapse()
    }

    private func collapse() {
        isResultViewExpanded = false
    }

    private func registerResults(results: [ResultData], interfaceWidth: CGFloat, showsWidth: Bool) -> [SplitedResultData] {
        var curSum: CGFloat = .zero
        var splited: [SplitedResultData] = []
        var curResult: [ResultData] = []
        let fontSize: CGFloat = Design.fonts.resultViewFontSize(userPrefrerence: Extension.SettingProvider.resultViewFontSize) + 1
        let font: UIFont = Extension.SettingProvider.keyboardFont.measuringFont(size: fontSize, weight: theme.textFont)
        results.forEach {[unowned font] datum in
            let width: CGFloat
            switch datum.candidate.label {
            case .text(let value):
                width = value.size(withAttributes: [.font: font]).width + 20
                    + (showsWidth && CandidateCharacterWidth(value) != nil ? CandidateText.markWidth : 0)
            case .systemImage:
                width = 44
            }
            if curResult.isEmpty || (curSum + width) <= interfaceWidth {
                curResult.append(datum)
                curSum += width
            } else {
                splited.append(SplitedResultData(id: splited.count, results: curResult))
                curSum = width
                curResult = [datum]
            }
        }
        splited.append(SplitedResultData(id: splited.count, results: curResult))
        return splited
    }

}

private struct SplitedResultData: Identifiable {
    let id: Int
    let results: [ResultData]
}
