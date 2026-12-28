//
//  Design.swift
//  Keyboard
//
//  Created by ensan on 2020/12/25.
//  Copyright © 2020 ensan. All rights reserved.
//

import Foundation
import KeyboardThemes
import SwiftUI
import SwiftUIUtils

/// タブに依存するデザイン上の数値を計算する構造体
public struct TabDependentDesign {
    let horizontalKeyCount: CGFloat
    let verticalKeyCount: CGFloat
    let orientation: KeyboardOrientation
    let layoutContext: KeyboardLayoutContext

    private var interfaceWidth: CGFloat
    private var interfaceHeight: CGFloat

    /// Keep the total key and spacing ratios at the standard QWERTY layout once
    /// the layout has more than ten horizontal keys.
    private var horizontalKeyCountForSizing: CGFloat {
        min(horizontalKeyCount, 10)
    }

    public init(
        width: Int,
        height: Int,
        interfaceSize: CGSize,
        layoutContext: KeyboardLayoutContext
    ) {
        self.horizontalKeyCount = CGFloat(width)
        self.verticalKeyCount = CGFloat(height)
        self.orientation = layoutContext.orientation
        self.layoutContext = layoutContext
        self.interfaceWidth = interfaceSize.width
        self.interfaceHeight = interfaceSize.height
    }

    public init(
        width: CGFloat,
        height: CGFloat,
        interfaceSize: CGSize,
        layoutContext: KeyboardLayoutContext
    ) {
        self.horizontalKeyCount = width
        self.verticalKeyCount = height
        self.orientation = layoutContext.orientation
        self.layoutContext = layoutContext
        self.interfaceWidth = interfaceSize.width
        self.interfaceHeight = interfaceSize.height
    }

    /// iPhoneでは、キー同士のすき間と左右の余白をiOS標準のキーボードに合わせる。
    /// 値はiOS 26の標準キーボードをiPhone 17 Proで測ったもの。端末の幅が変わっても一定にする。
    private var usesStandardSpacing: Bool {
        Design.usesPhoneLayout(context: layoutContext)
    }

    /// 片手モードなどで幅を縮めたときだけ、すき間も同じ割合で縮める。
    private var standardSpacingScale: CGFloat {
        min(1, interfaceWidth / 320)
    }

    private var isQwertySizing: Bool {
        horizontalKeyCount >= 10
    }

    private var standardHorizontalMargin: CGFloat {
        (isQwertySizing ? 20 / 3 : 7.5) * standardSpacingScale
    }

    private var standardTotalHorizontalSpacing: CGFloat {
        max(0, horizontalKeyCountForSizing - 1) * 6 * standardSpacingScale
    }

    /// screenWidthとhorizontalKeyCountに依存
    var keyViewWidth: CGFloat {
        if usesStandardSpacing {
            return (interfaceWidth - standardHorizontalMargin * 2 - standardTotalHorizontalSpacing) / horizontalKeyCount
        }
        let horizontalKeyCountForSizing = self.horizontalKeyCountForSizing
        let coefficient: CGFloat
        switch orientation {
        case .vertical:
            coefficient = 5 / (5.1 + horizontalKeyCountForSizing / 10)
        case .horizontal:
            coefficient = 10 / (10.2 + horizontalKeyCountForSizing * 0.28)
        }
        return interfaceWidth / horizontalKeyCount * coefficient
    }

    /// This property calculate suitable height for normal keyView.
    @MainActor var keyViewHeight: CGFloat {
        let keyHeight = (keysHeight - (verticalKeyCount - 1) * verticalSpacing) / verticalKeyCount
        return keyHeight
    }

    var keysWidth: CGFloat {
        keyViewWidth * horizontalKeyCount + horizontalSpacing * (horizontalKeyCount - 1)
    }

    /// キーを押せる範囲。すき間は隣のキーと半分ずつ分け、左右の端のキーは外側の余白まで広げる。
    @MainActor func hitFrame(keyFrame: CGRect, position: UnifiedPositionSpecifier) -> CGRect {
        let margin = horizontalMargin
        var minX = keyFrame.minX - horizontalSpacing / 2
        var maxX = keyFrame.maxX + horizontalSpacing / 2
        if position.x <= 0 {
            minX = -margin
        }
        if position.x + position.width >= horizontalKeyCount - 0.001 {
            maxX = keysWidth + margin
        }
        // 上の候補バーにはみ出さないように、上下はキーの並びの範囲で区切る。
        let gridBounds = CGRect(x: -margin, y: 0, width: keysWidth + margin * 2, height: keysHeight)
        return CGRect(x: minX, y: keyFrame.minY - verticalSpacing / 2, width: maxX - minX, height: keyFrame.height + verticalSpacing)
            .intersection(gridBounds)
    }

    /// 押したキーの上に出す拡大表示を、キーボードの上端で切れないように下げる量。
    /// - Parameters:
    ///   - extent: 拡大表示が、キーの上端から上へ出る高さ
    ///   - keyMinY: キーの並びの中での、キーの上端の位置
    @MainActor func suggestInset(extent: CGFloat, keyMinY: CGFloat) -> CGFloat {
        max(0, extent - (interfaceHeight - keysHeight) - keyMinY)
    }

    /// キーの並びの左右に残る余白。
    var horizontalMargin: CGFloat {
        max(0, (interfaceWidth - keysWidth) / 2)
    }

    // resultViewの幅を全体から引いたもの。キーを配置して良い部分の高さ。
    @MainActor var keysHeight: CGFloat {
        interfaceHeight - Design.keyboardBarAreaHeight(interfaceHeight: interfaceHeight, context: layoutContext)
    }

    /// This property is equivarent to `CGSize(width: keyViewWidth, height: keyViewHeight)`. if you want to use only either of two, call `keyViewWidth` or `keyViewHeight` directly.
    @MainActor var keyViewSize: CGSize {
        CGSize(width: keyViewWidth, height: keyViewHeight)
    }

    var verticalSpacing: CGFloat {
        let spacing: CGFloat = if usesStandardSpacing {
            // 高さを縮めたときに、キーがつぶれないようにする
            min(isQwertySizing && orientation == .vertical ? 11 : 7, interfaceHeight * 0.05)
        } else {
            switch orientation {
            case .vertical:
                interfaceWidth / 50
            case .horizontal:
                interfaceWidth / 107
            }
        }
        guard verticalKeyCount > 4 else {
            return spacing
        }
        return spacing * 3 / (verticalKeyCount - 1)
    }

    /// screenWidthとhorizontalKeyCountとkeyViewWidthに依存
    var horizontalSpacing: CGFloat {
        if horizontalKeyCount <= 1 {
            return 0
        }
        if usesStandardSpacing {
            return standardTotalHorizontalSpacing / (horizontalKeyCount - 1)
        }
        let horizontalKeyCountForSizing = self.horizontalKeyCountForSizing
        let coefficient: CGFloat
        switch orientation {
        case .vertical:
            coefficient = (5 + horizontalKeyCountForSizing) / (7.5 + horizontalKeyCountForSizing)
        case .horizontal:
            coefficient = (8 + horizontalKeyCountForSizing) / (10 + horizontalKeyCountForSizing * 1.3)
        }
        return (interfaceWidth - keyViewWidth * horizontalKeyCount) / (horizontalKeyCount - 1) * coefficient
    }

    func keyViewWidth(widthCount: CGFloat) -> CGFloat {
        keyViewWidth * widthCount + horizontalSpacing * (widthCount - 1)
    }

    @MainActor func keyViewHeight(heightCount: CGFloat) -> CGFloat {
        keyViewHeight * heightCount + verticalSpacing * (heightCount - 1)
    }
}

/// タブに依存せず、キーボード全体で共通するデザイン上の数値を切り出した構造体。
public enum Design {
    public static let colors = Colors.default
    public static let fonts = Fonts.default
    public static let language = Language.default

    /// レイアウトのモード
    private enum LayoutMode {
        case phoneVertical
        case phoneHorizontal
        case padVertical
        case padHorizontal
    }

    /// レイアウトモードを決定する
    /// 特に、iPadでフローティングキーボードを利用する場合は`phoneVertical`になる。
    private static func layoutMode(context: KeyboardLayoutContext) -> LayoutMode {
        if context.idiom == .pad, context.containerWidth < 400 {
            return .phoneVertical
        }
        switch (context.orientation, context.idiom) {
        case (.vertical, .phone):
            return .phoneVertical
        case (.vertical, .pad):
            return .padVertical
        case (.horizontal, .phone):
            return .phoneHorizontal
        case (.horizontal, .pad):
            return .padHorizontal
        }
    }

    static func usesPhoneLayout(context: KeyboardLayoutContext) -> Bool {
        switch layoutMode(context: context) {
        case .phoneVertical, .phoneHorizontal: true
        case .padVertical, .padHorizontal: false
        }
    }

    /// iOS 26以降の縦向きのiPhoneでは、キーボードの表示域の上に、iOSが約18ptの余白を足す。
    /// 標準のキーボードと全体の高さをそろえるため、その分だけバーのまわりを詰める。
    /// iPhone 17 Pro（幅402pt）の画面で測ったもの。横向きとiPadは測っていないので変えない。
    private static func isBelowSystemTopMargin(context: KeyboardLayoutContext) -> Bool {
        guard #available(iOS 26, *), context.idiom == .phone else {
            return false
        }
        return layoutMode(context: context) == .phoneVertical
    }

    /// 一番下の段のキーの下に空ける余白
    public static func keyboardScreenBottomPadding(context: KeyboardLayoutContext) -> CGFloat {
        isBelowSystemTopMargin(context: context) ? 0 : 2
    }

    /// バーの上下に空ける余白の合計
    private static func barVerticalMargin(context: KeyboardLayoutContext) -> CGFloat {
        isBelowSystemTopMargin(context: context) ? 0 : 12
    }

    /// This property calculate suitable width for normal keyView.
    public static func keyboardScreenHeight(
        context: KeyboardLayoutContext,
        upsideComponent: UpsideComponent?
    ) -> CGFloat {
        keyboardHeight(context: context, upsideComponent: upsideComponent) + keyboardScreenBottomPadding(context: context)
    }

    /// screenWidthに依存して決定する
    public static func keyboardHeight(
        context: KeyboardLayoutContext,
        upsideComponent: UpsideComponent? = nil
    ) -> CGFloat {
        let scale: CGFloat
        if let upsideComponent {
            switch context.orientation {
            case .vertical:
                scale = min(2.2, 1.0 + upsideComponentScale(upsideComponent).vertical)
            case .horizontal:
                scale = min(2.2, 1.0 + upsideComponentScale(upsideComponent).horizontal)
            }
        } else {
            scale = 1
        }
        let width = max(0, context.containerWidth)
        let contentHeight: CGFloat = switch layoutMode(context: context) {
        case .phoneVertical: phoneVerticalContentHeight(context: context)
        case .padVertical: 15 / 31 * width
        case .phoneHorizontal: phoneHorizontalContentHeight
        case .padHorizontal: 5 / 18 * width
        }
        // 上に出す部品の高さは、数字の段で変えない
        return contentHeight * (scale + numberRowScale(context: context) - 1) + barVerticalMargin(context: context)
    }

    /// 数字の段を出したときに、バーの上下の余白を除いた高さを何倍にするか。キーの並びだけを4段分から5段分に広げる。
    private static func numberRowScale(context: KeyboardLayoutContext) -> CGFloat {
        context.hasNumberRow ? 1 + (1 - barHeightRatio(context: context)) / 4 : 1
    }

    /// 数字の段が無いときの高さを、今の表示での高さに直す。保存する高さは、数字の段が無いときの値にそろえる。
    public static func heightAddingNumberRow(_ height: CGFloat, context: KeyboardLayoutContext) -> CGFloat {
        let margin = barVerticalMargin(context: context)
        return (height - margin) * numberRowScale(context: context) + margin
    }

    public static func heightRemovingNumberRow(_ height: CGFloat, context: KeyboardLayoutContext) -> CGFloat {
        let margin = barVerticalMargin(context: context)
        return (height - margin) / numberRowScale(context: context) + margin
    }

    /// 予測候補を出したiOS標準のキーボードと、下の地球儀の段までの高さをそろえる。
    /// 幅402ptのiPhoneで測ると、キーの並びは209pt、このキーボードの表示域にあたる高さは262pt。
    /// iOS 26以降は、iOSが上に足す余白の18ptを引いて244ptにする。
    /// 標準の高さは幅に比例せず、幅414pt以上のiPhoneでだけ10pt高くなる。
    private static func phoneVerticalContentHeight(context: KeyboardLayoutContext) -> CGFloat {
        // iPadのフローティング表示は、標準のキーボードも幅に合わせて縮む
        if context.idiom == .pad {
            return 51 / 74 * max(0, context.containerWidth)
        }
        let height: CGFloat = isBelowSystemTopMargin(context: context) ? 244 : 248
        return context.containerWidth < 414 ? height : height + 10
    }

    /// 横向きの標準の高さは、予測候補の段を含めて188pt。
    private static let phoneHorizontalContentHeight: CGFloat = 174

    /// 1.0.0の既定の高さ。保存した高さが、利用者の決めたものかを見分けるために使う。
    static func legacyKeyboardHeight(context: KeyboardLayoutContext) -> CGFloat {
        switch layoutMode(context: context) {
        case .phoneVertical: 51 / 74 * max(0, context.containerWidth) + 12
        case .phoneHorizontal: 17 / 56 * max(0, context.containerWidth) + 12
        case .padVertical, .padHorizontal: heightRemovingNumberRow(keyboardHeight(context: context), context: context)
        }
    }

    private static func upsideComponentScale(_ component: UpsideComponent) -> (vertical: CGFloat, horizontal: CGFloat) {
        switch component {
        case .search:
            return (vertical: 0.5, horizontal: 0.5)
        case .supplementaryCandidates:
            return (vertical: 0.15, horizontal: 0.15)
        case .reportSuggestion:
            return (vertical: 0.2, horizontal: 0.2)
        }
    }

    public static func upsideComponentHeight(
        _ component: UpsideComponent,
        context: KeyboardLayoutContext
    ) -> CGFloat {
        Design.keyboardHeight(context: context, upsideComponent: component)
            - Design.keyboardHeight(context: context, upsideComponent: nil)
    }
    /// バー部分の高さは`interfaceHeight`に基づいて決定する
    static func keyboardBarHeight(
        interfaceHeight: CGFloat,
        context: KeyboardLayoutContext
    ) -> CGFloat {
        (heightRemovingNumberRow(interfaceHeight, context: context) - barVerticalMargin(context: context)) * barHeightRatio(context: context)
    }

    /// バーと、その上下の余白を合わせた高さ。この全体を、候補を押せる範囲にする。
    static func keyboardBarAreaHeight(
        interfaceHeight: CGFloat,
        context: KeyboardLayoutContext
    ) -> CGFloat {
        keyboardBarHeight(interfaceHeight: interfaceHeight, context: context) + barVerticalMargin(context: context)
    }

    /// 数字の段が無いときの、バーの上下の余白を除いた高さに占めるバーの割合
    private static func barHeightRatio(context: KeyboardLayoutContext) -> CGFloat {
        switch layoutMode(context: context) {
        case .phoneVertical:
            if context.idiom == .pad {
                37 / 204
            } else if isBelowSystemTopMargin(context: context) {
                35 / 244
            } else {
                39 / 248
            }
        case .padVertical: 31 / 180
        case .phoneHorizontal: 28 / 153
        case .padHorizontal: 9 / 55
        }
    }

    @MainActor static func largeTextViewFontSize(
        _ text: String,
        upsideComponent: UpsideComponent?,
        context: KeyboardLayoutContext
    ) -> CGFloat {
        let font = UIFont.systemFont(ofSize: 10)
        let size = text.size(withAttributes: [.font: font])
        // 閉じるボタンの高さの分
        return (self.keyboardScreenHeight(context: context, upsideComponent: upsideComponent) * 0.85) / size.height * 10
    }

    public enum Fonts: Sendable {
        case `default`

        /// 標準のキーボードと同じく、システムの文字サイズが変わっても同じ大きさにする。
        public func iconFontSize(_ strategy: LabelFontSizeStrategy = .large) -> CGFloat {
            strategy == .small ? 16.5 : 18.5
        }

        @MainActor func iconImageFont(_ strategy: LabelFontSizeStrategy = .large, theme: ThemeData<some ApplicationSpecificTheme>) -> Font {
            Font.system(size: self.iconFontSize(strategy), weight: theme.textFont.weight)
        }

        func resultViewFontSize(userPrefrerence: CGFloat) -> CGFloat {
            userPrefrerence == -1 ? 18 : userPrefrerence
        }

        func resultViewFont(theme: ThemeData<some ApplicationSpecificTheme>, userSizePrefrerence: CGFloat, fontSize: CGFloat? = nil) -> Font {
            Font.system(size: fontSize ?? resultViewFontSize(userPrefrerence: userSizePrefrerence)).weight(theme.textFont.weight)
        }

        func forceJapaneseFont(text: String) -> AttributedString {
            var attributedString = AttributedString(text)
            attributedString.languageIdentifier = "ja"
            return attributedString
        }

        func forceJapaneseFont(text: String, theme: ThemeData<some ApplicationSpecificTheme>, userSizePrefrerence: CGFloat) -> AttributedString {
            let baseFont = self.resultViewFont(theme: theme, userSizePrefrerence: userSizePrefrerence)

            var attributedString = AttributedString(text)
            attributedString.languageIdentifier = "ja"
            attributedString.font = baseFont

            return attributedString
        }

        public enum LabelFontSizeStrategy: Sendable {
            /// キーの幅いっぱいまで大きくする
            case max
            /// 押したときに出る拡大表示
            case xlarge
            case large
            /// 下に別の文字を添える文字
            case medium
            /// QWERTYの機能キー
            case small
            /// 主の文字に添える文字
            case xsmall
        }

        /// iOS 26の標準キーボードをiPhone 17 Proで測った、キーの文字の大きさ。
        /// 標準と同じく、システムの文字サイズが変わっても同じ大きさにする。
        func standardKeyFontSize(for text: String, strategy: LabelFontSizeStrategy, orientation: KeyboardOrientation) -> CGFloat {
            let base: CGFloat = if text.count <= 1 {
                if text.unicodeScalars.allSatisfy({ (0x3040 ... 0x30FF).contains($0.value) }) {
                    // かな
                    23
                } else if text.allSatisfy(\.isLowercase) {
                    orientation == .vertical ? 25 : 22
                } else {
                    // 英大文字、数字、記号
                    orientation == .vertical ? 22 : 19
                }
            } else if text.hasPrefix("、") {
                // かなのキーに並ぶ句読点
                23
            } else if text.unicodeScalars.contains(where: { $0.properties.isIdeographic || (0x3040 ... 0x30FF).contains($0.value) }) {
                16
            } else {
                17
            }
            return switch strategy {
            case .max: 100
            case .xlarge: base * 1.2
            case .large: base
            case .medium: min(base, 20)
            case .small: min(base, orientation == .vertical ? 18 : 16)
            case .xsmall: 12
            }
        }

        private func fittingFontSize(for text: String, width: CGFloat, maxFontSize: CGFloat) -> CGFloat {
            func fits(_ size: CGFloat) -> Bool {
                text.size(withAttributes: [.font: UIFont.systemFont(ofSize: size, weight: .regular)]).width < width * 0.95
            }
            if fits(maxFontSize) {
                return maxFontSize
            }
            var lowerBound = 9
            var upperBound = max(9, Int(maxFontSize))
            while lowerBound < upperBound {
                let mid = (lowerBound + upperBound + 1) / 2
                if fits(CGFloat(mid)) {
                    lowerBound = mid
                } else {
                    upperBound = mid - 1
                }
            }
            return CGFloat(lowerBound)
        }

        @MainActor func keyLabelFont(text: String, width: CGFloat, fontSize: LabelFontSizeStrategy, orientation: KeyboardOrientation, theme: ThemeData<some ApplicationSpecificTheme>) -> Font {
            let maxFontSize = standardKeyFontSize(for: text, strategy: fontSize, orientation: orientation)
            return keyLabelFont(text: text, width: width, maxFontSize: maxFontSize, theme: theme)
        }

        @MainActor func keyLabelFont(text: String, width: CGFloat, maxFontSize: CGFloat, theme: ThemeData<some ApplicationSpecificTheme>) -> Font {
            Font.system(size: fittingFontSize(for: text, width: width, maxFontSize: maxFontSize), weight: theme.textFont.weight, design: .default)
        }
    }

    public enum Colors: Sendable {
        case `default`

        public var backGroundColor: Color {
            Color("BackGroundColor_iOS15")
        }

        public var nativeSpecialKeyColor: Color {
            Color("NativeSpecialKeyColor")
        }

        public var keyAccentColor: Color {
            .blue
        }

        public var normalKeyColor: Color {
            Color("NormalKeyColor")
        }

        public var specialKeyColor: Color {
            Color("TabKeyColor_iOS15")
        }

        public var highlightedKeyColor: Color {
            Color("HighlightedKeyColor")
        }

        public var suggestKeyColor: Color {
            .white
        }
    }

    public enum Language: Sendable {
        case `default`

        func getEnterKeyText(_ state: EnterKeyState) -> String {
            switch state {
            case .complete:
                return "確定"
            case let .return(type):
                switch type {
                case .default:
                    return "改行"
                case .go:
                    return "開く"
                case .google:
                    return "ググる"
                case .join:
                    return "参加"
                case .next:
                    return "次へ"
                case .route:
                    return "経路"
                case .search:
                    return "検索"
                case .send:
                    return "送信"
                case .yahoo:
                    return "Yahoo!"
                case .done:
                    return "完了"
                case .emergencyCall:
                    return "緊急連絡"
                case .continue:
                    return "続行"
                @unknown default:
                    return "改行"
                }
            }
        }
    }
}
