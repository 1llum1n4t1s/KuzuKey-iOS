//
//  ThemeEditView.swift
//  MainApp
//
//  Created by ensan on 2021/02/07.
//  Copyright © 2021 ensan. All rights reserved.
//

import AzooKeyUtils
import Foundation
import KeyboardThemes
import KeyboardViews
import PhotosUI
import SwiftUI
import SwiftUIUtils
import SwiftUtils

private struct ThemeColorTranslator: Intertranslator {
    typealias First = AzooKeyTheme.ColorData
    typealias Second = Color

    func convert(_ first: AzooKeyTheme.ColorData) -> Color {
        first.color
    }

    func convert(_ second: Color) -> AzooKeyTheme.ColorData {
        .color(second)
    }
}

private struct ThemeSpecialKeyColorTranslator: Intertranslator {
    typealias First = AzooKeyTheme.ColorData
    typealias Second = Color

    func convert(_ first: AzooKeyTheme.ColorData) -> Color {
        ThemeColorTranslator().convert(first)
    }

    func convert(_ second: Color) -> AzooKeyTheme.ColorData {
        if let keyColor = ColorTools.rgba(second, process: {r, g, b, opacity in
            Color(.displayP3, red: r, green: g, blue: b, opacity: max(0.001, opacity))
        }) {
            return .color(keyColor)
        }
        return .color(second)
    }
}

private struct ThemeNormalKeyColorTranslator: Intertranslator {
    typealias First = AzooKeyTheme.ColorData
    typealias Second = Color

    func convert(_ first: AzooKeyTheme.ColorData) -> Color {
        ThemeColorTranslator().convert(first)
    }

    func convert(_ second: Color) -> AzooKeyTheme.ColorData {
        if let keyColor = ColorTools.rgba(second, process: {r, g, b, opacity in
            Color(.displayP3, red: r, green: g, blue: b, opacity: max(0.001, opacity))
        }) {
            return .color(keyColor)
        }
        return .color(second)
    }
}

private struct ThemeFontDoubleTranslator: Intertranslator {
    typealias First = ThemeFontWeight
    typealias Second = Double

    func convert(_ first: First) -> Second {
        Double(first.rawValue)
    }

    func convert(_ second: Second) -> First {
        ThemeFontWeight(rawValue: Int(second)) ?? .regular
    }
}

struct ThemeEditView: CancelableEditor {
    @Environment(KeyboardConfigurationState.self) private var keyboardConfiguration
    @Environment(RequestReviewManager.self) private var reviewPrompt

    let base: AzooKeyTheme
    @State private var theme: AzooKeyTheme = .base
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dismiss) private var dismiss

    @Binding private var manager: ThemeIndexManager

    @State private var photosPickerItem: PhotosPickerItem?
    @State private var trimmedImage: UIImage?
    @State private var isTrimmingViewPresented = false
    @State private var pickedImage: UIImage?
    @State private var viewType = ViewType.editor
    @State private var containerWidth: CGFloat = 320
    @State private var isSaveErrorPresented = false
    @State private var isImageErrorPresented = false
    @State private var saveErrorTitle: LocalizedStringKey = "着せ替えを保存できませんでした"
    @Environment(\.verticalSizeClass) private var verticalSizeClass

    private let colorConverter = ThemeColorTranslator()
    private let normalColorConverter = ThemeNormalKeyColorTranslator()
    private let specialColorConverter = ThemeSpecialKeyColorTranslator()

    private enum ViewType {
        case editor
        case themeShareView
    }

    private let title: LocalizedStringKey
    private var shareImage = ShareImage()

    init(index: Int?, manager: Binding<ThemeIndexManager>) {
        self._manager = manager
        if let index {
            do {
                var theme = try manager.wrappedValue.theme(at: index)
                theme.id = index
                self._theme = State(initialValue: theme)
                self.base = theme
            } catch {
                debug(error)
                self.base = .base
            }
            self.title = "着せ替えを編集"
        } else {
            self.base = .base
            self.title = "着せ替えを作成"
        }
        self.theme.suggestKeyFillColor = .color(.init(white: 1))
    }

    var body: some View {
        switch viewType {
        case .editor:
            VStack {
                Form {
                    Section(header: Text("背景")) {
                        if theme.picture != ThemePicture.none {
                            PhotosPicker(selection: $photosPickerItem) {
                                Label("画像を選び直す", systemImage: "photo")
                            }
                            Button("画像を削除") {
                                photosPickerItem = nil
                                pickedImage = nil
                                theme.picture = .none
                                trimmedImage = nil
                            }
                            .foregroundStyle(.red)
                        } else {
                            PhotosPicker(selection: $photosPickerItem) {
                                Label("画像を選ぶ", systemImage: "photo")
                            }
                            ColorPicker("背景の色", selection: $theme.backgroundColor.converted(colorConverter))
                        }
                    }
                    Section(header: Text("文字")) {
                        HStack {
                            Text("文字の太さ")
                                .accessibilityHidden(true)
                            Slider(value: $theme.textFont.converted(ThemeFontDoubleTranslator()), in: 1...9.9) {
                                Text("文字の太さ")
                            }
                        }
                    }

                    Section(header: Text("変換候補")) {
                        ColorPicker("変換候補の文字の色", selection: $theme.resultTextColor.converted(colorConverter))
                        ColorPicker("変換候補の背景色", selection: $theme.resultBackgroundColor.converted(colorConverter))
                    }

                    Section(header: Text("キー")) {
                        ColorPicker("キーの文字の色", selection: $theme.textColor.converted(colorConverter))
                        ColorPicker("通常キーの背景色", selection: $theme.normalKeyFillColor.converted(normalColorConverter))
                        ColorPicker("特殊キーの背景色", selection: $theme.specialKeyFillColor.converted(specialColorConverter))
                        ColorPicker("枠線の色", selection: $theme.borderColor.converted(colorConverter))
                        HStack {
                            Text("枠線の太さ")
                                .accessibilityHidden(true)
                            Slider(value: $theme.borderWidth, in: 0...10) {
                                Text("枠線の太さ")
                            }
                        }
                    }

                    Section {
                        Button("リセットする") {
                            // 同じ写真を選び直せるように、選択も戻す
                            self.photosPickerItem = nil
                            self.pickedImage = nil
                            self.trimmedImage = nil
                            self.theme = self.base
                        }
                        .foregroundStyle(.red)
                    }
                }
                let tab: KeyboardTab.ExistentialTab = {
                    switch keyboardConfiguration.japaneseLayout {
                    case .flick:
                        return .flick_hira
                    case .qwerty:
                        return .qwerty_hira
                    }
                }()
                KeyboardPreview(
                    theme: self.theme,
                    sizing: .fitToExtension,
                    defaultTab: tab
                )
            }
            .background(Color.secondarySystemBackground)
            .onChange(of: trimmedImage) { (_, value) in
                if let value {
                    self.theme.picture = .uiImage(value)
                    self.theme.backgroundColor = .color(.white.opacity(0))
                    self.theme.resultBackgroundColor = .color(.white.opacity(0))
                }
            }
            .onChange(of: theme.normalKeyFillColor) {
                self.theme.pushedKeyFillColor = self.theme.suitablePushedKeyFillColor(base: self.base)
            }
            .onChange(of: self.photosPickerItem) { (_, item) in
                guard let item else {
                    return
                }
                Task {
                    let data = try? await item.loadTransferable(type: Data.self)
                    // 読み込む間に、別の画像を選んだか取り消した
                    guard item == self.photosPickerItem else {
                        return
                    }
                    // 読み込めたかどうかによらず、同じ写真を選び直せるように選択を戻す
                    self.photosPickerItem = nil
                    guard let uiImage = data.flatMap(UIImage.init(data:)) else {
                        self.isImageErrorPresented = true
                        return
                    }
                    self.pickedImage = uiImage.fixedOrientation()
                    self.isTrimmingViewPresented = true
                }
            }
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width in
                if width > 0 { containerWidth = width }
            }
            .navigationTitle(Text(self.title))
            .navigationBarTitleDisplayMode(.inline)
            .navigationBarBackButtonHidden(true)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    EditCancelButton(confirmationRequired: true)
                }
                ToolbarItem(placement: .confirmationAction) {
                    EditConfirmButton {
                        do {
                            try self.save()
                            self.viewType = .themeShareView
                        } catch {
                            debug(error)
                            self.isSaveErrorPresented = true
                        }
                    }
                }
            }
            .alert(saveErrorTitle, isPresented: $isSaveErrorPresented) {
                Button("OK", role: .cancel) {}
            } message: {
                Text("端末の空き容量を確認して、もう一度お試しください。")
            }
            .alert("画像を読み込めませんでした", isPresented: $isImageErrorPresented) {
                Button("OK", role: .cancel) {}
            } message: {
                Text("別の画像を選ぶか、通信できる場所でもう一度お試しください。")
            }
            .navigationDestination(isPresented: $isTrimmingViewPresented) {
                let context = MainAppDesign.keyboardLayoutContext(
                    containerWidth: containerWidth,
                    orientation: verticalSizeClass == .compact ? .horizontal : MainAppDesign.keyboardOrientation
                )
                Group {
                    TrimmingView(
                        uiImage: $pickedImage,
                        resultImage: $trimmedImage,
                        maxSize: CGSize(width: 1280, height: 720),
                        aspectRatio: CGSize(
                            width: context.containerWidth,
                            height: Design.keyboardScreenHeight(
                                context: context,
                                upsideComponent: nil
                            )
                        )
                    )
                }
            }
        case .themeShareView:
            ThemeShareView(theme: self.theme, shareImage: shareImage) {
                self.dismiss()
                reviewPrompt.shouldTryRequestReview = true
            }
            .navigationTitle(Text("完了"))
            .navigationBarTitleDisplayMode(.inline)

        }
    }

    func cancel() {
        // only for conformance
    }

    private func save() throws {
        // テーマを保存する
        saveErrorTitle = "着せ替えを保存できませんでした"
        let id = try manager.saveTheme(theme: self.theme)
        self.theme.id = id
        saveErrorTitle = "着せ替えは保存しましたが、使用中にできませんでした"
        try manager.select(at: id)
    }
}

extension UIImage {
    fileprivate func fixedOrientation() -> UIImage {
        if self.imageOrientation == .up {
            return self
        }
        UIGraphicsBeginImageContextWithOptions(self.size, false, self.scale)
        self.draw(in: CGRect(origin: .zero, size: self.size))
        let image = UIGraphicsGetImageFromCurrentImageContext()
        UIGraphicsEndImageContext()
        return image ?? self
    }
}
