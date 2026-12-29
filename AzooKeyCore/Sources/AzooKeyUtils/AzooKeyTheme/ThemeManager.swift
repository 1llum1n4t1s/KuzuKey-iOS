//
//  ThemeIndex.swift
//  azooKey
//
//  Created by ensan on 2021/02/09.
//  Copyright © 2021 ensan. All rights reserved.
//

import Foundation
import ImageIO
import KeyboardThemes
import SwiftUI
import SwiftUtils
import UIKit

struct ThemeIndices: Codable, Equatable {
    static var defaultThemeIndex: Int { 0 }
    /// 以前の「Classic」と「ライト」の番号と、引き継ぎ先。別の着せ替えに使い回さない。
    private static let replacedThemeIndices = [-1: defaultThemeIndex, -2: KuzuKeyTheme.light.rawValue]
    var currentIndices: [Int] = [0]
    var selectedIndex: Int = 0
    var selectedIndex_dark: Int = 0

    internal init(currentIndices: [Int] = [0], selectedIndex: Int = 0, selectedIndex_dark: Int = 0) {
        self.currentIndices = currentIndices
        self.selectedIndex = selectedIndex
        self.selectedIndex_dark = selectedIndex_dark
    }

    enum CodingKeys: CodingKey {
        case currentIndices
        case selectedIndex
        case selectedIndex_dark
    }

    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.currentIndices = try container.decode([Int].self, forKey: .currentIndices)
        let selectedIndex = try container.decode(Int.self, forKey: .selectedIndex)
        let selectedIndex_dark = (try? container.decode(Int.self, forKey: .selectedIndex_dark)) ?? selectedIndex
        self.selectedIndex = Self.resolvingReplaced(selectedIndex)
        self.selectedIndex_dark = Self.resolvingReplaced(selectedIndex_dark)
    }

    private static func resolvingReplaced(_ index: Int) -> Int {
        replacedThemeIndices[index] ?? index
    }
}

public struct ThemeIndexManager: Equatable {
    static let selectionKey = "theme_selection"

    private var index: ThemeIndices
    /// ファイルに保存されている選択。キーボード側の控えが今も有効かどうかを見分けるために使う。
    private var savedSelection: [Int]

    private init(index: ThemeIndices) {
        self.index = index
        self.savedSelection = [index.selectedIndex, index.selectedIndex_dark]
    }

    private static func fileURL(name: String) -> URL {
        let directoryPath = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: SharedStore.appGroupKey)!
        let url = directoryPath.appendingPathComponent(name)
        return url
    }

    private static func directoryExistCheck() {
        let directoryPath = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: SharedStore.appGroupKey)!
        let filePath = directoryPath.appendingPathComponent("themes/").path
        // try! FileManager.default.removeItem(atPath: filePath)
        if !FileManager.default.fileExists(atPath: filePath) {
            do {
                debug("ファイルを新規作成")
                try FileManager.default.createDirectory(atPath: filePath, withIntermediateDirectories: true)
            } catch {
                debug(error)
            }
        }
    }

    @MainActor public static func load() -> Self {
        var manager = loadFile()
        // 選んだあとに本体アプリで削除された着せ替えは使わない
        if let selection = SharedStore.settings.resolve(manager.savedSelection, forKey: selectionKey) as? [Int],
           selection.count == 2, selection.allSatisfy(manager.indices.contains) {
            manager.index.selectedIndex = selection[0]
            manager.index.selectedIndex_dark = selection[1]
        }
        return manager
    }

    @MainActor static func shareLocalSelection() {
        var manager = load()
        if manager.savedSelection != manager.selection {
            do {
                try manager.saveSelection()
            } catch {
                debug(error)
            }
        }
    }

    private static func loadFile() -> Self {
        directoryExistCheck()
        let themeIndexURL = fileURL(name: "themes/index.json")
        do {
            let data = try Data(contentsOf: themeIndexURL)
            let themeIndex = try JSONDecoder().decode(ThemeIndices.self, from: data)
            return self.init(index: themeIndex)
        } catch {
            debug(error)
            // 一覧を失うと、次に作る着せ替えが今あるファイルを上書きするので、残っているファイルから作り直す
            return self.init(index: ThemeIndices(currentIndices: [ThemeIndices.defaultThemeIndex] + savedThemeIndices()))
        }
    }

    private static func savedThemeIndices() -> [Int] {
        let names = (try? FileManager.default.contentsOfDirectory(atPath: fileURL(name: "themes").path)) ?? []
        return names.compactMap { name in
            guard name.hasPrefix("theme_"), name.hasSuffix(".theme") else { return nil }
            return Int(name.dropFirst(6).dropLast(6))
        }.sorted()
    }

    private var selection: [Int] {
        [index.selectedIndex, index.selectedIndex_dark]
    }

    @MainActor private mutating func saveSelection() throws {
        do {
            try SharedStore.settings.store(selection, over: savedSelection, forKey: Self.selectionKey) {
                try self.writeIndex()
                self.savedSelection = self.selection
            }
        } catch {
            // 保存できなかった選択を、選んだように見せない
            self = Self.load()
            throw error
        }
    }

    private func writeIndex() throws {
        let data = try JSONEncoder().encode(self.index)
        try data.write(to: Self.fileURL(name: "themes/index.json"), options: .atomic)
    }

    public func themeTitle(at index: Int) -> LocalizedStringKey? {
        switch index {
        case ThemeIndices.defaultThemeIndex:
            "自動（ライト／ダーク）"
        default:
            KuzuKeyTheme(rawValue: index)?.title
        }
    }

    /// - Parameter maxPictureSize: 背景画像の長辺の上限（ピクセル）。一覧のように多くの着せ替えを同時に読むときに指定する。
    public func theme(at index: Int, maxPictureSize: Int? = nil) throws -> AzooKeyTheme {
        // 特殊ケース
        if index == ThemeIndices.defaultThemeIndex {
            return AzooKeySpecificTheme.native
        }
        if let theme = KuzuKeyTheme(rawValue: index) {
            return theme.theme
        }
        let themeFileURL = Self.fileURL(name: "themes/theme_\(index).theme")
        let data = try Data(contentsOf: themeFileURL)
        var themeData = try JSONDecoder().decode(AzooKeyTheme.self, from: data)

        // 背景画像を設定する
        if case let .path(path) = themeData.picture,
           let uiImage = Self.picture(at: Self.fileURL(name: path), maxSize: maxPictureSize) {
            themeData.picture = .uiImage(uiImage)
        }

        return themeData
    }

    private static func picture(at url: URL, maxSize: Int?) -> UIImage? {
        guard let maxSize else {
            return (try? Data(contentsOf: url)).flatMap(UIImage.init(data:))
        }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceThumbnailMaxPixelSize: maxSize,
        ]
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else {
            return nil
        }
        return UIImage(cgImage: image)
    }

    @MainActor public mutating func saveTheme(theme: AzooKeyTheme) throws -> Int {
        // キーボードの中で変えた選択を、古い値で上書きしない
        self = Self.load()
        var saveData = theme
        let id: Int
        if let _id = saveData.id {
            id = _id
        } else {
            // この場合idを決定する
            id = self.nextIndex
            saveData.id = id
        }

        // 背景画像を設定する。着せ替えを書けなかったときに背景だけが変わらないよう、別名で書いて最後に置き換える
        let imagePath = "themes/theme_\(id)_bg.png"
        let pendingImageURL = Self.fileURL(name: "themes/theme_\(id)_bg_new.png")
        defer {
            try? FileManager.default.removeItem(at: pendingImageURL)
        }
        var hasPendingImage = false
        if case let .uiImage(image) = saveData.picture, let pngImageData = image.pngData() {
            try pngImageData.write(to: pendingImageURL, options: .atomic)
            hasPendingImage = true
            saveData.picture = .path(imagePath)
        }

        // テーマを保存する
        do {
            let encoder = JSONEncoder()
            let data = try encoder.encode(saveData)
            let fileURL = Self.fileURL(name: "themes/theme_\(id).theme")
            try data.write(to: fileURL, options: .atomic)
        }
        if hasPendingImage, rename(pendingImageURL.path, Self.fileURL(name: imagePath).path) != 0 {
            throw CocoaError(.fileWriteUnknown)
        }
        // 外した画像を残さない。画像を読めなかっただけのときは`path`のままなので、消さない
        if case .none = saveData.picture {
            try? FileManager.default.removeItem(at: Self.fileURL(name: imagePath))
        }

        // 一覧にある着せ替えの編集では、一覧は変わらない
        if self.index.currentIndices.contains(id) {
            return id
        }
        self.index.currentIndices.append(id)
        // 一覧に載らなければ保存できていないので、失敗を呼び出し元に伝える
        do {
            try self.writeIndex()
        } catch {
            self = Self.load()
            throw error
        }
        return id
    }

    @MainActor public mutating func select(at index: Int) throws {
        self = Self.load()
        self.index.selectedIndex = index
        self.index.selectedIndex_dark = index
        try self.saveSelection()
    }

    @MainActor public mutating func selectForLightMode(at index: Int) throws {
        self = Self.load()
        self.index.selectedIndex = index
        try self.saveSelection()
    }

    @MainActor public mutating func selectForDarkMode(at index: Int) throws {
        self = Self.load()
        self.index.selectedIndex_dark = index
        try self.saveSelection()
    }

    @MainActor public mutating func remove(index: Int) throws {
        // アプリに付属する着せ替えは削除しない
        if index <= 0 {
            return
        }
        self = Self.load()
        self.index.currentIndices = self.index.currentIndices.filter {$0 != index}
        if index == self.index.selectedIndex {
            self.index.selectedIndex = ThemeIndices.defaultThemeIndex
        }
        if index == self.index.selectedIndex_dark {
            self.index.selectedIndex_dark = ThemeIndices.defaultThemeIndex
        }
        do {
            try self.writeIndex()
        } catch {
            // 一覧に残っている着せ替えのファイルを消さない
            self = Self.load()
            throw error
        }
        // 背景画像のない着せ替えもあるので、あるファイルだけを消す
        for name in ["themes/theme_\(index).theme", "themes/theme_\(index)_bg.png"] {
            let path = Self.fileURL(name: name).path
            guard FileManager.default.fileExists(atPath: path) else {
                continue
            }
            do {
                try FileManager.default.removeItem(atPath: path)
            } catch {
                debug(error)
            }
        }
    }

    /// 選ぶ画面に出す順番。利用者が作ったものを新しい順に並べ、そのあとに付属の着せ替えを続ける。
    public var indices: [Int] {
        index.currentIndices.filter {$0 > 0}.sorted(by: >)
            + [ThemeIndices.defaultThemeIndex]
            + KuzuKeyTheme.allCases.map(\.rawValue)
    }

    public var selectedIndex: Int {
        index.selectedIndex
    }

    public var selectedIndexInDarkMode: Int {
        index.selectedIndex_dark
    }

    var nextIndex: Int {
        (index.currentIndices.max() ?? 0) + 1
    }

}
