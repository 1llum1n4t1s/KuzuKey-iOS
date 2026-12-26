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
    /// 二つの言語を決まった順で並べ、今の言語だけを目立たせる。
    case languageSwitch(String, String, selected: Int?)
}

public struct DirectionalKeyLabel: View {
    public init(main: String, directions: CustardKeyDirectionalLabel, font: Font = .body, subFont: Font = .caption) {
        self.main = main
        self.directions = directions
        self.font = font
        self.subFont = subFont
    }

    let main: String
    let directions: CustardKeyDirectionalLabel
    let font: Font
    let subFont: Font

    @ViewBuilder
    private func optionalLabel(_ label: String?, font: Font) -> some View {
        if let label {
            Text(label)
                .font(font)
        }
    }

    public var body: some View {
        ZStack {
            HStack {
                self.optionalLabel(directions.left, font: subFont)
                Spacer(minLength: 0)
                self.optionalLabel(directions.right, font: subFont)
            }
            .padding(.horizontal, 4)
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            VStack {
                self.optionalLabel(directions.top, font: subFont)
                Spacer(minLength: 0)
                self.optionalLabel(directions.bottom, font: subFont)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            Text(main)
                .font(font)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

@MainActor
public struct KeyLabel<Extension: ApplicationSpecificKeyboardViewExtension>: View {
    private var labelType: KeyLabelType
    private let width: CGFloat
    private var textColor: Color?
    private var textSize: Design.Fonts.LabelFontSizeStrategy
    private var isOnAccent = false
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

    public var body: some View {
        switch self.labelType {
        case let .text(text):
            let font = Design.fonts.keyLabelFont(text: text, width: width, fontSize: self.textSize, orientation: orientation, theme: theme)
            Text(text)
                .font(font)
                .foregroundStyle(mainKeyColor)
                .allowsHitTesting(false)

        case let .symbols(symbols):
            let mainText = symbols.first!
            // 下に添える文字があるので、主の文字を一段小さくする
            let font = Design.fonts.keyLabelFont(text: mainText, width: width, fontSize: self.textSize == .large ? .medium : self.textSize, orientation: orientation, theme: theme)
            let subText = symbols.dropFirst().joined()
            let subFont = Design.fonts.keyLabelFont(text: subText, width: width, fontSize: .xsmall, orientation: orientation, theme: theme)
            VStack {
                Text(mainText)
                    .font(font)
                Text(subText)
                    .font(subFont)
            }
            .foregroundStyle(mainKeyColor)
            .allowsHitTesting(false)

        case let .mainAndDirections(mainText, directions):
            let font = Design.fonts.keyLabelFont(text: mainText, width: width, fontSize: self.textSize, orientation: orientation, theme: theme)
            let directionLabels = [
                directions.top,
                directions.left,
                directions.right,
                directions.bottom,
            ]
            .compactMap { $0 }
            .filter { !$0.isEmpty }
            let subFontText = directionLabels.max(by: { $0.count < $1.count }) ?? ""
            let subFont = Design.fonts.keyLabelFont(text: subFontText, width: width, fontSize: .xsmall, orientation: orientation, theme: theme)
            if let top = directions.top, directionLabels == [top] {
                // 上フリックの文字だけを添えるキー。高さが足りないときは主の文字だけを表示する。
                ViewThatFits(in: .vertical) {
                    VStack(spacing: -2) {
                        Text(top)
                            .font(subFont)
                            .opacity(0.6)
                        Text(mainText)
                            .font(font)
                    }
                    Text(mainText)
                        .font(font)
                }
                .foregroundStyle(mainKeyColor)
                .allowsHitTesting(false)
            } else {
                DirectionalKeyLabel(main: mainText, directions: directions, font: font, subFont: subFont)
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
            .font(Design.fonts.iconImageFont(self.textSize, theme: theme))
            .foregroundStyle(mainKeyColor)
            .allowsHitTesting(false)

        case let .customImage(imageName):
            Image(imageName)
                .resizable()
                .frame(width: 30, height: 30, alignment: .leading)
                .allowsHitTesting(false)

        case .changeKeyboard:
            (self.action.makeChangeKeyboardButtonView() as ChangeKeyboardButtonView<Extension>)
                .foregroundStyle(mainKeyColor)

        case let .languageSwitch(first, second, selected):
            HStack(alignment: .lastTextBaseline, spacing: 0) {
                languageLabel(first, isSelected: selected.map { $0 == 0 })
                languageLabel(second, isSelected: selected.map { $0 == 1 })
            }
            .allowsHitTesting(false)
        }
    }

    /// `isSelected`が`nil`のときは、どちらの言語も選ばれていない。
    private func languageLabel(_ text: String, isSelected: Bool?) -> some View {
        let size: CGFloat = switch isSelected {
        case true: 22
        case false: 15
        case nil: 17
        }
        let font = Design.fonts.keyLabelFont(text: text + text, width: width, maxFontSize: size, theme: theme)
        return Text(text)
            .font(isSelected == true ? font.bold() : font)
            .foregroundStyle(isSelected == true ? theme.keyAccentLabelColor ?? mainKeyColor : mainKeyColor)
    }

    /// 押したときに出る拡大表示では、添えた文字を除いて主の文字だけを見せる。
    consuming func mainLabelOnly() -> Self {
        if case let .mainAndDirections(main, directions) = self.labelType,
           directions.left == nil, directions.right == nil, directions.bottom == nil {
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
        case "ellipsis.bubble": "記号一覧"
        case "arrow.left": "カーソルを左に移動"
        case "arrow.right": "カーソルを右に移動"
        case "arrowtriangle.left.and.line.vertical.and.arrowtriangle.right": "カーソル移動"
        case "arrow.uturn.backward": "戻る"
        case "face.smiling": "絵文字"
        case "doc.on.clipboard": "ペースト"
        case "arrow.up.left.and.arrow.down.right", "arrow.down.right.and.arrow.up.left": "絵文字の大きさを変える"
        default: nil
        }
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
