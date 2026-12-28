//
//  UpsideSearchView.swift
//  Keyboard
//
//  Created by ensan on 2023/03/17.
//  Copyright © 2023 ensan. All rights reserved.
//

import enum KanaKanjiConverterModule.ConverterBehaviorSemantics
import SwiftUI

@MainActor
struct UpsideSearchView<Extension: ApplicationSpecificKeyboardViewExtension>: View {
    @Environment(\.userActionManager) private var action
    @Environment(Extension.Theme.self) private var theme
    @Environment(VariableStates.self) private var variableStates
    @State private var searchQuery = ""
    private let target: [ConverterBehaviorSemantics.ReplacementTarget]
    private var buttonHeight: CGFloat {
        Design.keyboardBarHeight(
            interfaceHeight: variableStates.interfaceSize.height,
            context: variableStates.layoutContext
        ) * 0.9
    }
    private var searchBarHeight: CGFloat {
        Design.keyboardBarHeight(
            interfaceHeight: variableStates.interfaceSize.height,
            context: variableStates.layoutContext
        ) * 0.8
    }

    init(target: [ConverterBehaviorSemantics.ReplacementTarget]) {
        self.target = target
    }

    private var searchBarDesign: InKeyboardSearchBar<Extension>.Configuration {
        .init(placeholder: String(localized: "絵文字を検索"), clearButtonMode: .always, theme: theme)
    }

    var body: some View {
        VStack {
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: 10) {
                    ForEach(variableStates.resultModel.searchResults, id: \.id) {(data: ResultData) in
                        switch data.candidate.label {
                        case .text(let value):
                            if data.candidate.inputable {
                                Button(value) {
                                    KeyboardFeedback<Extension>.click()
                                    self.pressed(candidate: data.candidate)
                                }
                                .buttonStyle(SearchResultButtonStyle<Extension>(height: buttonHeight))
                                .contextMenu {
                                    ResultContextMenuView(candidate: data.candidate, displayResetLearningButton: false)
                                }
                            } else {
                                Text(value)
                                    .font(Design.fonts.resultViewFont(theme: theme, userSizePrefrerence: Extension.SettingProvider.resultViewFontSize))
                                    .underline(true, color: theme.keyAccentColor ?? theme.resultTextColor.color)
                            }
                        case .systemImage(let name, let accessibilityLabel):
                            Button {
                                KeyboardFeedback<Extension>.click()
                                self.pressed(candidate: data.candidate)
                            } label: {
                                Image(systemName: name)
                                    .accessibilityLabel(accessibilityLabel ?? name)
                                    .font(Design.fonts.resultViewFont(theme: theme, userSizePrefrerence: Extension.SettingProvider.resultViewFontSize))
                            }
                            .buttonStyle(SearchResultButtonStyle<Extension>(height: buttonHeight))
                        }
                    }
                }
                .padding(.horizontal, 5)
            }
            HStack {
                InKeyboardSearchBar<Extension>(text: $searchQuery, configuration: searchBarDesign, initiallyFocused: true)
                    .frame(height: searchBarHeight)
                    .clipShape(.rect(cornerRadius: 10))
                    .padding(.trailing, 5)
                    .onChange(of: searchQuery) { (_, _) in
                        self.action.registerAction(.setSearchQuery(searchQuery, target), variableStates: variableStates)
                    }
                KeyboardBarButton<Extension>(label: .systemImage("face.smiling"), accessibilityLabel: "絵文字キーボードを開く") {
                    self.action.finishComposition()
                    self.action.setTextDocumentProxy(.preference(.main))
                    self.variableStates.returnToTabBeforeSearch()
                    self.action.registerActions([.moveTab(.system(.emoji_tab)), .setUpsideComponent(nil)], variableStates: variableStates)
                }
                KeyboardBarButton<Extension>(label: .systemImage("arrowtriangle.down.fill"), accessibilityLabel: "検索を閉じる") {
                    self.action.finishComposition()
                    self.action.setTextDocumentProxy(.preference(.main))
                    self.action.registerAction(.setUpsideComponent(nil), variableStates: variableStates)
                }
            }
        }
        .onAppear {
            self.action.setTextDocumentProxy(.preference(.ikTextField))
        }
        .onDisappear {
            self.variableStates.resultModel.setSearchResults([])
        }
    }
    private func pressed(candidate: any ResultViewItemData) {
        if case .text(let value) = candidate.label {
            if target == [.emoji] {
                variableStates.keyboardInternalSettingManager.update(\.tabCharacterPreference) {
                    $0.setUsed(base: value, for: .system(.emoji))
                }
            }
            self.action.registerAction(.insertMainDisplay(value), variableStates: variableStates)
        }
    }
}

private struct SearchResultButtonStyle<Extension: ApplicationSpecificKeyboardViewExtension>: ButtonStyle {
    private let height: CGFloat
    private let userSizePrefrerence: CGFloat
    @Environment(Extension.Theme.self) private var theme

    @MainActor init(height: CGFloat) {
        self.userSizePrefrerence = Extension.SettingProvider.resultViewFontSize
        self.height = height
    }

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Design.fonts.resultViewFont(theme: theme, userSizePrefrerence: self.userSizePrefrerence, fontSize: height * 0.9))
            .frame(height: height)
            .foregroundStyle(theme.resultTextColor.color) // 文字色は常に不透明度1で描画する
            .background(
                configuration.isPressed ?
                    theme.pushedKeyFillColor.color.opacity(0.5) :
                    theme.resultBackgroundColor.color
            )
            .clipShape(.rect(cornerRadius: 5.0))
    }
}
