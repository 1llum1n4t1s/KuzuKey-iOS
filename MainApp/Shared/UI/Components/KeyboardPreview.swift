//
//  KeyboardPreview.swift
//  MainApp
//
//  Created by ensan on 2021/02/06.
//  Copyright © 2021 ensan. All rights reserved.
//

import AzooKeyUtils
import Foundation
import KeyboardViews
import SwiftUI

private struct CandidateMock: ResultViewItemData {
    let inputable: Bool = true
    var text: String
    var label: ResultViewItemLabelStyle {
        .text(text)
    }
    #if DEBUG
    func getDebugInformation() -> String {
        "CandidateMock: \(text)"
    }
    #endif
}

enum KeyboardPreviewSizing: Equatable {
    case fitToExtension
    case render(resolvedSize: CGSize, scale: CGFloat)

    fileprivate var initialResolvedSize: CGSize? {
        switch self {
        case .fitToExtension:
            nil
        case let .render(resolvedSize, _):
            resolvedSize
        }
    }

    fileprivate var staticScale: CGFloat? {
        switch self {
        case .fitToExtension:
            nil
        case let .render(_, scale):
            max(scale, 0.01)
        }
    }

    fileprivate var measuresAvailableWidth: Bool {
        switch self {
        case .fitToExtension:
            true
        case .render:
            false
        }
    }

    @MainActor
    static func resolvedExtensionSize(
        fallbackWidth: CGFloat,
        orientation: KeyboardOrientation? = nil
    ) -> CGSize {
        let orientation = orientation ?? MainAppDesign.keyboardOrientation
        // プレビューは小さく表示することもあるので、表示幅が違っても保存したサイズを使っています。
        if let size = SharedStore.resolvedKeyboardSize(
            orientation: orientation
        ) {
            let context = MainAppDesign.keyboardLayoutContext(containerWidth: size.width, orientation: orientation)
            let bottomPadding = Design.keyboardScreenBottomPadding(context: context)
            let height = Design.heightAddingNumberRow(size.height - bottomPadding, context: context)
            return CGSize(width: size.width, height: height + bottomPadding)
        }
        // キーボードを一度も開いていない間は保存したサイズがないので、画面の幅で組んでから縮めます。
        let width = MainAppDesign.screenWidth(orientation: orientation) ?? fallbackWidth
        let context = MainAppDesign.keyboardLayoutContext(
            containerWidth: width, orientation: orientation
        )
        return CGSize(
            width: width,
            height: Design.keyboardHeight(
                context: context,
                upsideComponent: nil
            ) * CGFloat(AzooKeySettingProvider.keyboardHeight)
            + Design.keyboardScreenBottomPadding(context: context)
        )
    }

    @MainActor
    fileprivate func resolvedContainerSize(
        for measuredWidth: CGFloat,
        orientation: KeyboardOrientation
    ) -> CGSize {
        switch self {
        case .fitToExtension:
            Self.resolvedExtensionSize(
                fallbackWidth: measuredWidth, orientation: orientation
            )
        case let .render(resolvedSize, _):
            resolvedSize
        }
    }
}

@MainActor
struct KeyboardPreview: View {
    private let theme: AzooKeyTheme

    @Environment(\.verticalSizeClass) private var verticalSizeClass
    @Environment(\.scenePhase) private var scenePhase
    private let sizing: KeyboardPreviewSizing
    private let defaultTab: KeyboardTab.ExistentialTab?
    private let orientationOverride: KeyboardOrientation?
    @State private var availableWidth: CGFloat
    @State private var measuredDisplayWidth: CGFloat = 0
    @State private var variableStates: VariableStates
    @State private var showsFlickGuide = AzooKeySettingProvider.showsFlickGuide
    @State private var showsFlickPanelLamps = AzooKeySettingProvider.showsFlickPanelLamps
    @State private var usesSlideCursorMode = AzooKeySettingProvider.usesSlideCursorMode
    @State private var keyboardFont = AzooKeySettingProvider.keyboardFont
    @State private var usesLiquidGlass = AzooKeySettingProvider.usesLiquidGlass

    init(
        theme: AzooKeyTheme? = nil,
        sizing: KeyboardPreviewSizing = .fitToExtension,
        defaultTab: KeyboardTab.ExistentialTab? = nil,
        orientation: KeyboardOrientation? = nil
    ) {
        self.theme = theme ?? AzooKeySpecificTheme.default
        self.sizing = sizing
        self.defaultTab = defaultTab
        self.orientationOverride = orientation
        self._availableWidth = State(
            initialValue: sizing.initialResolvedSize?.width ?? 0
        )

        let variableStates = VariableStates(
            interfaceWidth: sizing.initialResolvedSize?.width,
            orientation: orientation ?? MainAppDesign.keyboardOrientation,
            clipboardHistoryManagerConfig: ClipboardHistoryManagerConfig(),
            tabManagerConfig: TabManagerConfig(),
            userDefaults: UserDefaults.standard
        )
        if let defaultTab {
            variableStates.setTabForPreview(defaultTab)
        }
        if let resolvedHeight = sizing.initialResolvedSize?.height {
            variableStates.interfaceSize.height = max(
                0,
                resolvedHeight - Design.keyboardScreenBottomPadding(context: variableStates.layoutContext)
            )
        }
        variableStates.resultModel.setResults([
            CandidateMock(text: "KuzuKey"),
            CandidateMock(text: "くずきー"),
            CandidateMock(text: "クズキー"),
        ])
        self._variableStates = State(initialValue: variableStates)
    }

    var body: some View {
        Color.clear
            .frame(
                width: sizing.measuresAvailableWidth ? nil : displaySize.width,
                height: displaySize.height
            )
            .frame(maxWidth: sizing.measuresAvailableWidth ? .infinity : nil)
            .overlay(alignment: .top) {
                if availableWidth > 0 {
                    KeyboardView<AzooKeyKeyboardViewExtension>(defaultTab: defaultTab)
                        .environment(variableStates)
                        .themeEnvironment(theme)
                        .environment(\.showMessage, false)
                        .environment(\.allowsLiquidGlass, sizing.measuresAvailableWidth)
                        .frame(
                            width: availableWidth,
                            height: keyboardHeight
                        )
                        .scaleEffect(displayScale, anchor: .topLeading)
                        .frame(
                            width: displaySize.width,
                            height: displaySize.height,
                            alignment: .topLeading
                        )
                }
            }
            .onGeometryChange(for: CGFloat.self) { proxy in
                sizing.measuresAvailableWidth ? proxy.size.width : 0
            } action: { displayWidth in
                guard sizing.measuresAvailableWidth, displayWidth > 0 else {
                    return
                }
                measuredDisplayWidth = displayWidth
                updateLayout(for: displayWidth)
            }
            .onChange(of: sizing) { _, sizing in
                if sizing.measuresAvailableWidth, measuredDisplayWidth > 0 {
                    updateLayout(for: measuredDisplayWidth)
                    return
                }
                guard let resolvedSize = sizing.initialResolvedSize else {
                    return
                }
                updateContainerWidth(
                    resolvedSize.width,
                    resolvedKeyboardHeight: resolvedSize.height
                )
            }
            .onReceive(NotificationCenter.default.publisher(for: UIDevice.orientationDidChangeNotification)) { _ in
                updateCurrentLayout()
            }
            .onChange(of: verticalSizeClass) { _, _ in
                updateCurrentLayout()
            }
            .onReceive(NotificationCenter.default.publisher(for: UserDefaults.didChangeNotification).receive(on: DispatchQueue.main)) { _ in
                let showsFlickGuide = AzooKeySettingProvider.showsFlickGuide
                let showsFlickPanelLamps = AzooKeySettingProvider.showsFlickPanelLamps
                let usesSlideCursorMode = AzooKeySettingProvider.usesSlideCursorMode
                let keyboardFont = AzooKeySettingProvider.keyboardFont
                let usesLiquidGlass = AzooKeySettingProvider.usesLiquidGlass
                guard variableStates.hasNumberRow != AzooKeySettingProvider.showsNumberRow
                    || self.showsFlickGuide != showsFlickGuide
                    || self.showsFlickPanelLamps != showsFlickPanelLamps
                    || self.usesSlideCursorMode != usesSlideCursorMode
                    || self.keyboardFont != keyboardFont
                    || self.usesLiquidGlass != usesLiquidGlass else {
                    return
                }
                self.showsFlickGuide = showsFlickGuide
                self.showsFlickPanelLamps = showsFlickPanelLamps
                self.usesSlideCursorMode = usesSlideCursorMode
                self.keyboardFont = keyboardFont
                self.usesLiquidGlass = usesLiquidGlass
                variableStates.settingsDidChange()
                updateCurrentLayout()
            }
            .onChange(of: scenePhase) { _, scenePhase in
                guard scenePhase == .active else {
                    return
                }
                variableStates.settingsDidChange()
                updateCurrentLayout()
            }
    }

    private var previewOrientation: KeyboardOrientation {
        orientationOverride ?? (verticalSizeClass == .compact ? .horizontal : MainAppDesign.keyboardOrientation)
    }

    private var keyboardHeight: CGFloat {
        variableStates.interfaceSize.height + Design.keyboardScreenBottomPadding(context: variableStates.layoutContext)
    }

    private var displaySize: CGSize {
        CGSize(
            width: availableWidth * displayScale,
            height: keyboardHeight * displayScale
        )
    }

    private var displayScale: CGFloat {
        if let staticScale = sizing.staticScale {
            return staticScale
        }
        guard availableWidth > 0 else {
            return 0
        }
        return measuredDisplayWidth / availableWidth
    }

    private func updateLayout(for displayWidth: CGFloat) {
        let resolvedSize = sizing.resolvedContainerSize(
            for: displayWidth, orientation: previewOrientation
        )
        updateContainerWidth(
            resolvedSize.width,
            resolvedKeyboardHeight: resolvedSize.height > 0
                ? resolvedSize.height
                : nil
        )
    }

    private func updateCurrentLayout() {
        if sizing.measuresAvailableWidth, measuredDisplayWidth > 0 {
            updateLayout(for: measuredDisplayWidth)
        } else if let resolvedSize = sizing.initialResolvedSize {
            updateContainerWidth(
                resolvedSize.width,
                resolvedKeyboardHeight: resolvedSize.height
            )
        }
    }

    private func updateContainerWidth(
        _ width: CGFloat,
        resolvedKeyboardHeight: CGFloat? = nil
    ) {
        guard width > 0 else {
            return
        }
        if availableWidth != width {
            availableWidth = width
        }
        variableStates.setContainerWidth(
            width,
            orientation: previewOrientation
        )
        if let resolvedKeyboardHeight {
            variableStates.interfaceSize.height = max(
                0,
                resolvedKeyboardHeight - Design.keyboardScreenBottomPadding(context: variableStates.layoutContext)
            )
        }
    }
}
