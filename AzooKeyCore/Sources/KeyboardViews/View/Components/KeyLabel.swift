//
//  KeyLabel.swift
//  Keyboard
//
//  Created by ensan on 2020/10/20.
//  Copyright © 2020 ensan. All rights reserved.
//

import struct CustardKit.CustardKeyDirectionalLabel
import Foundation
import SwiftUI

public enum KeyLabelType: Sendable, Equatable {
    case text(String)
    case symbols([String])
    case mainAndDirections(String, CustardKeyDirectionalLabel)
    case image(String)
    case customImage(String)
    case changeKeyboard
    case kuzuKeyMark
}

public struct DirectionalKeyLabel: View {
    public init(main: String, directions: CustardKeyDirectionalLabel, font: KeyboardTextFont, subFont: KeyboardTextFont) {
        self.main = main
        self.directions = directions
        self.font = font
        self.subFont = subFont
    }

    let main: String
    let directions: CustardKeyDirectionalLabel
    let font: KeyboardTextFont
    let subFont: KeyboardTextFont

    @ViewBuilder
    private func optionalLabel(_ label: String?, font: KeyboardTextFont) -> some View {
        if let label {
            Text(label)
                .keyboardFont(font)
                .opacity(0.6)
                .accessibilityHidden(true)
        }
    }

    public var body: some View {
        ZStack {
            HStack {
                self.optionalLabel(directions.left, font: subFont)
                Spacer(minLength: 0)
                self.optionalLabel(directions.right, font: subFont)
            }
            .padding(.horizontal, 5)
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            VStack {
                self.optionalLabel(directions.top, font: subFont)
                Spacer(minLength: 0)
                self.optionalLabel(directions.bottom, font: subFont)
            }
            .padding(.vertical, 1)
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            Text(main)
                .keyboardFont(font)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

@MainActor
public struct KeyLabel<Extension: ApplicationSpecificKeyboardViewExtension>: View {
    private(set) var labelType: KeyLabelType
    private let width: CGFloat
    private var textColor: Color?
    private var textSize: Design.Fonts.LabelFontSizeStrategy
    private var isOnAccent = false
    private var lamps: [KeyLamp] = []
    private var accessibilityName: LocalizedStringKey?
    @Environment(Extension.Theme.self) private var theme
    @Environment(\.userActionManager) private var action
    @Environment(VariableStates.self) private var variableStates

    private var mainKeyColor: Color {
        if let textColor {
            return textColor
        }
        if isOnAccent, theme.keyAccentColor != nil {
            return theme.keyAccentTextColor
        }
        return theme.textColor.color
    }

    init(_ type: KeyLabelType, width: CGFloat, textSize: Design.Fonts.LabelFontSizeStrategy = .large, textColor: Color? = nil) {
        self.labelType = type
        self.width = width
        self.textColor = textColor
        self.textSize = textSize
    }

    private var orientation: KeyboardOrientation {
        // 小さい文字を使うのは、キーが低くなるiPhoneの横向きだけ
        Design.usesPhoneLayout(context: variableStates.layoutContext) ? variableStates.keyboardOrientation : .vertical
    }

    private var scale: CGFloat {
        Design.keyLabelScale(interfaceSize: variableStates.interfaceSize, context: variableStates.layoutContext)
    }

    private var keyboardFont: KeyboardFont {
        Extension.SettingProvider.keyboardFont
    }

    public var body: some View {
        if lamps.isEmpty {
            content
        } else {
            VStack(spacing: 8 * scale) {
                KeyLampRow(lamps: lamps, scale: scale, unlitColor: mainKeyColor)
                content
            }
        }
    }

    @ViewBuilder private var content: some View {
        switch self.labelType {
        case let .text(text):
            let font = Design.fonts.keyLabelFont(text: text, width: width, fontSize: self.textSize, orientation: orientation, scale: scale, theme: theme, font: keyboardFont)
            Text(text)
                .keyboardFont(font)
                .foregroundStyle(mainKeyColor)
                .allowsHitTesting(false)

        case let .symbols(symbols):
            let mainText = symbols.first!
            // 下に添える文字があるので、主の文字を一段小さくする
            let font = Design.fonts.keyLabelFont(text: mainText, width: width, fontSize: self.textSize == .large ? .medium : self.textSize, orientation: orientation, scale: scale, theme: theme, font: keyboardFont)
            let subText = symbols.dropFirst().joined()
            let subFont = Design.fonts.keyLabelFont(text: subText, width: width, fontSize: .xsmall, orientation: orientation, scale: scale, theme: theme, font: keyboardFont)
            VStack {
                Text(mainText)
                    .keyboardFont(font)
                Text(subText)
                    .keyboardFont(subFont)
                    .accessibilityHidden(true)
            }
            .foregroundStyle(mainKeyColor)
            .allowsHitTesting(false)

        case let .mainAndDirections(mainText, directions):
            let font = Design.fonts.keyLabelFont(text: mainText, width: width, fontSize: self.textSize, orientation: orientation, scale: scale, theme: theme, font: keyboardFont)
            let directionLabels = [
                directions.top,
                directions.left,
                directions.right,
                directions.bottom,
            ]
            .compactMap { $0 }
            .filter { !$0.isEmpty }
            let subFontText = directionLabels.max(by: { $0.count < $1.count }) ?? ""
            let subFont = Design.fonts.keyLabelFont(text: subFontText, width: width, fontSize: .xsmall, orientation: orientation, scale: scale, theme: theme, font: keyboardFont)
            if let top = directions.top, directionLabels == [top] {
                // 上フリックの文字だけを添えるキー。高さが足りないときは主の文字だけを表示する。
                ViewThatFits(in: .vertical) {
                    VStack(spacing: -2) {
                        Text(top)
                            .keyboardFont(subFont)
                            .opacity(0.6)
                            .accessibilityHidden(true)
                        Text(mainText)
                            .keyboardFont(font)
                    }
                    Text(mainText)
                        .keyboardFont(font)
                }
                .foregroundStyle(mainKeyColor)
                .allowsHitTesting(false)
            } else {
                GeometryReader { geometry in
                    self.flickGuideLabel(main: mainText, directions: directions, longestSub: subFontText, keyHeight: geometry.size.height)
                }
                .foregroundStyle(mainKeyColor)
                .allowsHitTesting(false)
            }
        case let .image(imageName):
            let image = Image(systemName: imageName)
            Group {
                if let label = accessibilityName ?? Self.accessibilityName(forSystemImage: imageName) {
                    image.accessibilityLabel(label)
                } else {
                    image
                }
            }
            .font(Design.fonts.iconImageFont(self.textSize, scale: scale, theme: theme))
            .foregroundStyle(mainKeyColor)
            .allowsHitTesting(false)

        case let .customImage(imageName):
            Image(imageName)
                .resizable()
                .frame(width: 30 * scale, height: 30 * scale, alignment: .leading)
                .allowsHitTesting(false)

        case .kuzuKeyMark:
            KuzuKeyMark(size: Design.fonts.iconFontSize(self.textSize, scale: scale) * 1.35)
                .accessibilityLabel(accessibilityName ?? "KuzuKey")
                .foregroundStyle(mainKeyColor)
                .allowsHitTesting(false)

        case .changeKeyboard:
            (self.action.makeChangeKeyboardButtonView(size: Design.fonts.iconFontSize(scale: scale)) as ChangeKeyboardButtonView<Extension>)
                .foregroundStyle(mainKeyColor)
        }
    }

    /// 横向きの iPhone のような低いキーでも、縦に並ぶ3文字が重ならない大きさにする。
    private func flickGuideLabel(main: String, directions: CustardKeyDirectionalLabel, longestSub: String, keyHeight: CGFloat) -> some View {
        let mainMaximum: CGFloat = Design.fonts.standardKeyFontSize(for: main, strategy: .medium, orientation: orientation, scale: scale)
        let subMaximum: CGFloat = Design.fonts.standardKeyFontSize(for: longestSub, strategy: .xsmall, orientation: orientation, scale: scale)
        let mainSize: CGFloat = min(mainMaximum, keyHeight * 0.42)
        let subSize: CGFloat = min(subMaximum, keyHeight * 0.22)
        return DirectionalKeyLabel(
            main: main,
            directions: directions,
            font: Design.fonts.keyLabelFont(text: main, width: width, maxFontSize: mainSize, theme: theme, font: keyboardFont),
            subFont: Design.fonts.keyLabelFont(text: longestSub, width: width, maxFontSize: subSize, theme: theme, font: keyboardFont)
        )
    }

    /// 押したときに出る拡大表示では、添えた文字を除いて主の文字だけを見せる。
    consuming func mainLabelOnly() -> Self {
        if case let .mainAndDirections(main, _) = self.labelType {
            self.labelType = .text(main)
        }
        return self
    }

    /// 確定キーのように、アクセントの色で塗ったキーに置く。
    consuming func onAccent() -> Self {
        self.isOnAccent = true
        return self
    }

    /// 画像だけのキーの読み上げ名を、用途に合わせて指定する。
    consuming func accessibilityName(_ name: LocalizedStringKey) -> Self {
        self.accessibilityName = name
        return self
    }

    private static func accessibilityName(forSystemImage name: String) -> LocalizedStringKey? {
        switch name {
        case "delete.left": "削除"
        case "shift", "shift.fill": "シフト"
        case "capslock", "capslock.fill": "大文字固定"
        case "textformat.123": "数字と記号"
        case "arrow.left": "カーソルを左に移動"
        case "arrow.right": "カーソルを右に移動"
        case "arrowtriangle.left.and.line.vertical.and.arrowtriangle.right": "カーソル移動"
        case "arrow.uturn.backward": "戻る"
        case "doc.on.clipboard": "ペースト"
        default: nil
        }
    }

    consuming func lamps(_ lamps: [KeyLamp]) -> Self {
        self.lamps = lamps
        return self
    }

    consuming func textColor(_ color: Color?) -> Self {
        self.textColor = color
        return self
    }
    consuming func textSize(_ textSize: Design.Fonts.LabelFontSizeStrategy) -> Self {
        self.textSize = textSize
        return self
    }
}
