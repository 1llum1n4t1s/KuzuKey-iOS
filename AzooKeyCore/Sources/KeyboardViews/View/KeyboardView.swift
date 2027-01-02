//
//  KeyboardView.swift
//  azooKey
//
//  Created by ensan on 2020/04/08.
//  Copyright © 2020 ensan. All rights reserved.
//

import CustardKit
import Foundation
import enum KanaKanjiConverterModule.ConverterBehaviorSemantics
import SwiftUI
import SwiftUIUtils

@MainActor
public struct KeyboardView<Extension: ApplicationSpecificKeyboardViewExtension>: View {
    @State private var messageManager = MessageManager(necessaryMessages: Extension.MessageProvider.messages, userDefaults: Extension.MessageProvider.userDefaults)
    @State private var isResultViewExpanded = false
    @State private var needsLayoutChoice = Extension.SettingProvider.needsLayoutChoice

    @Environment(Extension.Theme.self) private var theme
    @Environment(\.showMessage) private var showMessage
    @Environment(\.allowsLiquidGlass) private var allowsLiquidGlass
    @Environment(VariableStates.self) private var variableStates

    private let defaultTab: KeyboardTab.ExistentialTab?

    public init(defaultTab: KeyboardTab.ExistentialTab? = nil) {
        self.defaultTab = defaultTab
    }

    private var backgroundColor: Color {
        if theme.picture.image != nil {
            Color.white.opacity(0.001)
        } else {
            theme.backgroundColor.color
        }
    }

    private var usesLiquidGlass: Bool {
        // 設定が変わったら読み直す
        _ = variableStates.settingsRevision
        return allowsLiquidGlass && Extension.SettingProvider.usesLiquidGlass
    }

    private var resolvedInterfaceHeight: CGFloat {
        let current = variableStates.interfaceSize.height
        if current > 0 {
            return current
        }
        let baseHeight = Design.keyboardHeight(
            context: variableStates.layoutContext,
            upsideComponent: nil
        )
        let scaledHeight = baseHeight * variableStates.heightScaleFromKeyboardHeightSetting
        return scaledHeight
    }

    private var componentOverlayHeight: CGFloat {
        guard let component = variableStates.upsideComponent else {
            return 0
        }
        return Design.upsideComponentHeight(
            component,
            context: variableStates.layoutContext
        )
    }

    private var currentBodyHeight: CGFloat {
        // 大きさを変えている間は、広げられる分とボタンの段も含めて表示する
        variableStates.resizingState == .resizing
            ? variableStates.maximumHeight
            : resolvedInterfaceHeight + variableStates.interfaceBottomOffset
    }

    private var totalBackgroundHeight: CGFloat {
        let currentBodyHeight = currentBodyHeight
        let bodyHeight = if variableStates.boolStates.isTextMagnifying {
            max(
                currentBodyHeight,
                Design.keyboardHeight(context: variableStates.layoutContext)
            )
        } else {
            currentBodyHeight
        }
        return bodyHeight + Design.keyboardScreenBottomPadding(context: variableStates.layoutContext) + componentOverlayHeight
    }

    @ViewBuilder
    private var backgroundCore: some View {
        Rectangle()
            .foregroundStyle(self.backgroundColor)
            .frame(maxWidth: .infinity)
            .overlay {
                if let image = theme.picture.image {
                    image
                        .resizable()
                        .scaledToFill()
                }
            }
            .frame(
                width: variableStates.containerWidth,
                height: currentBodyHeight + Design.keyboardScreenBottomPadding(context: variableStates.layoutContext)
            )
    }

    @ViewBuilder
    private var extendedBackground: some View {
        if componentOverlayHeight > 0 {
            Rectangle()
                .fill(theme.backgroundColor.color)
                .blendMode(theme.backgroundColor.blendMode)
                .frame(width: variableStates.containerWidth, height: totalBackgroundHeight)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                .allowsHitTesting(false)
        }
    }

    @MainActor
    public var body: some View {
        @Bindable var variableStates = variableStates
        ZStack { [unowned variableStates] in
            ZStack(alignment: .bottom) {
                if #available(iOS 26, *), variableStates.keyboardOrientation == .vertical {
                    let shape = UnevenRoundedRectangle(topLeadingRadius: 28, topTrailingRadius: 28)
                    extendedBackground.clipShape(shape)
                    backgroundCore.clipShape(shape)
                } else {
                    extendedBackground.clipped()
                    backgroundCore.clipped()
                }
            }
            VStack(spacing: 0) {
                if let upsideComponent = variableStates.upsideComponent, componentOverlayHeight > 0 {
                    Group {
                        switch upsideComponent {
                        case .search:
                            // 候補バーの位置に出す
                            EmptyView()
                        case .supplementaryCandidates:
                            SupplementaryCandidateView<Extension>()
                        case let .reportSuggestion(content):
                            ReportSuggestionView<Extension>(content: content)
                        }
                    }
                    .frame(
                        height: Design.upsideComponentHeight(
                            upsideComponent,
                            context: variableStates.layoutContext
                        )
                    )
                }
                // キーボード本体部分を新しいVStackで囲み、モディファイアをこちらに移動
                VStack(spacing: 0) {
                    if let detailState = variableStates.reportDetailState {
                        ExpandedReportView<Extension>(state: detailState)
                    } else if isResultViewExpanded {
                        ExpandedResultView<Extension>(isResultViewExpanded: $isResultViewExpanded)
                    } else {
                        let tab = defaultTab ?? variableStates.tabManager.existentialTab()
                        let searchTarget = searchTarget(tab: tab)
                        ReservedRegionAvoidingContent {
                            if let searchTarget {
                                EmojiSearchView<Extension>(target: searchTarget)
                            } else {
                                KeyboardBarView<Extension>(isResultViewExpanded: $isResultViewExpanded)
                                    .id(variableStates.settingsRevision)
                            }
                        }
                            .frame(
                                height: Design.keyboardBarAreaHeight(
                                    interfaceHeight: variableStates.interfaceSize.height,
                                    context: variableStates.layoutContext
                                ) + (searchTarget == nil ? 0 : EmojiSearchLayout(variableStates).fieldRowHeight)
                            )
                            // 上下の余白もタップできるよう、候補バーに含めています。
                            .contentShape(Rectangle())
                        keyboardView(tab: tab)
                            .id(tab.isSpecial ? 0 : variableStates.settingsRevision)
                            .zIndex(1)
                    }
                }
                .resizingFrame(
                    size: $variableStates.interfaceSize,
                    position: $variableStates.interfacePosition,
                    bottomOffset: $variableStates.interfaceBottomOffset,
                    initialSize: CGSize(
                        width: variableStates.containerWidth,
                        height: Design.keyboardHeight(context: variableStates.layoutContext)
                    ),
                    extension: Extension.self
                )
                .padding(.bottom, Design.keyboardScreenBottomPadding(context: variableStates.layoutContext))
                .onChange(of: variableStates.resultModel.results.isEmpty) { (_, isEmpty) in
                    if isEmpty {
                        self.isResultViewExpanded = false
                    }
                }
            }

            if variableStates.boolStates.isTextMagnifying {
                LargeTextView(text: variableStates.magnifyingText, isViewOpen: $variableStates.boolStates.isTextMagnifying)
            }
            if showsLayoutChoice {
                LayoutChoiceView<Extension> {
                    self.needsLayoutChoice = false
                }
            } else if showMessage {
                ForEach(messageManager.necessaryMessages, id: \.id) {data in
                    if messageManager.requireShow(data.id) {
                        MessageView(data: data, manager: $messageManager)
                    }
                }
            }
            if showMessage, let message = variableStates.temporalMessage {
                let isPresented = Binding(
                    get: { variableStates.temporalMessage != nil },
                    set: { if !$0 {variableStates.temporalMessage = nil} }
                )
                TemporalMessageView(message: message, isPresented: isPresented)
            }
        }
        .frame(height: totalBackgroundHeight)
        .withoutScrollEdgeEffect()
        .environment(\.usesLiquidGlass, usesLiquidGlass)
        .onChange(of: variableStates.settingsRevision) {
            // 本体アプリで先に選んだときは、もう聞かない
            self.needsLayoutChoice = Extension.SettingProvider.needsLayoutChoice
        }
    }

    /// 検索の対象。検索していないときと、パネルを表示しているときは`nil`
    private func searchTarget(tab: KeyboardTab.ExistentialTab) -> [ConverterBehaviorSemantics.ReplacementTarget]? {
        guard case let .search(target) = variableStates.upsideComponent, !tab.isSpecial else {
            return nil
        }
        return target
    }

    /// 数字だけの入力欄では、入力方法が関わらないので聞かない。
    private var showsLayoutChoice: Bool {
        guard showMessage, needsLayoutChoice, let language = variableStates.tabManager.existentialTab().language else {
            return false
        }
        return language != .none
    }

    @MainActor @ViewBuilder
    func keyboardView(tab: KeyboardTab.ExistentialTab) -> some View {
        switch tab {
        case .flick_hira:
            CustomKeyboardView<Extension>(custard: settingAppliedFlickCustard(.japanese))
        case .flick_abc:
            CustomKeyboardView<Extension>(custard: settingAppliedFlickCustard(.english))
        case .flick_numbersymbols:
            CustomKeyboardView<Extension>(custard: settingAppliedFlickCustard(.numbers))
        case .qwerty_hira:
            CustomKeyboardView<Extension>(custard: variableStates.hasNumberRow ? .qwertyJapaneseWithNumberRow : .qwertyJapanese)
        case .qwerty_abc:
            CustomKeyboardView<Extension>(custard: variableStates.hasNumberRow ? .qwertyEnglishWithNumberRow : .qwertyEnglish)
        case .qwerty_numbers:
            CustomKeyboardView<Extension>(custard: .qwertyNumbers)
        case .qwerty_symbols:
            CustomKeyboardView<Extension>(custard: .qwertySymbols)
        case let .custard(custard):
            CustomKeyboardView<Extension>(custard: custard)
        case let .special(tab):
            switch tab {
            case .clipboard_history_tab:
                ClipboardHistoryTab<Extension>()
            case .emoji:
                EmojiTab<Extension>()
            case .symbol_list:
                SymbolListTab<Extension, SymbolListCategory>()
            case .kaomoji:
                SymbolListTab<Extension, KaomojiCategory>()
            case .quick_settings:
                QuickSettingsTab<Extension>()
            case .tab_bar_editor:
                TabBarEditorTab<Extension>()
            }
        }
    }

    private func settingAppliedFlickCustard(_ panel: FlickPanel) -> Custard {
        var custard = panel.custard(
            switchingBetween: Extension.SettingProvider.flickPanels,
            needsInputModeSwitchKey: SemiStaticStates.shared.needsInputModeSwitchKey
        )
        if Extension.SettingProvider.useFlickNextCandidateKey {
            var interface = custard.interface
            interface.keys[.gridFit(.init(x: 4, y: 1))] = .system(.nextCandidate)
            custard.interface = interface
        }
        return custard
    }
}

private extension View {
    /// iOS 26以降がスクロールの端に付けるぼかしを消す。
    /// キーボードの中は一覧もバーも低いので、一番上の段や候補までぼけてしまう。
    @ViewBuilder
    func withoutScrollEdgeEffect() -> some View {
        if #available(iOS 26, *) {
            self.scrollEdgeEffectHidden()
        } else {
            self
        }
    }
}
