//
//  ClipboardHistoryManager.swift
//  azooKey
//
//  Created by ensan on 2023/02/26.
//  Copyright © 2023 ensan. All rights reserved.
//

import Foundation
import SwiftUtils
import class UIKit.UIPasteboard

struct ClipboardHistoryItem: Equatable, Comparable, Hashable, Codable, Identifiable {
    var content: Content
    var createdData: Date
    var pinnedDate: Date?

    static func < (lhs: ClipboardHistoryItem, rhs: ClipboardHistoryItem) -> Bool {
        if let rPinnedDate = rhs.pinnedDate {
            if let lPinnedDate = lhs.pinnedDate {
                return lPinnedDate < rPinnedDate
            }
            return true
        }
        if lhs.pinnedDate != nil {
            return false
        }
        return lhs.createdData < rhs.createdData
    }

    var id: Int {
        self.createdData.hashValue
    }
    enum Content: Hashable, Codable {
        case text(String)
    }
}

public struct ClipboardHistoryManager {

    var items: [ClipboardHistoryItem] = []
    var config: any ClipboardHistoryManagerConfiguration
    /// 履歴を読み込めていない。中身を失わないよう、この間は保存しない。
    private(set) var collapsed = false
    /// 今の`items`に取り込み済みの`changeCount`。履歴を保存できたときに記録する。
    private var processedChangeCount: Int?
    /// 最後に読み書きしたとき、履歴のファイルがあったか
    private var hadStoredHistory = false
    /// 読み取っても本文を得られなかった`changeCount`。許可の確認を繰り返さないために持つ。
    private var unreadableChangeCount: Int?
    static let maxTextLength = 100_000
    private static let processedChangeCountKey = "clipboard_history_processed_change_count"
    private let userDefaults: UserDefaults
    /// `nil`のときは`UIPasteboard.general`を使う。
    private let pasteboard: (any ClipboardPasteboard)?

    @MainActor private var enabled: Bool {
        config.enabled
    }

    init(config: any ClipboardHistoryManagerConfiguration, userDefaults: UserDefaults = .standard, pasteboard: (any ClipboardPasteboard)? = nil) {
        self.config = config
        self.userDefaults = userDefaults
        self.pasteboard = pasteboard
        self.processedChangeCount = userDefaults.object(forKey: Self.processedChangeCountKey) as? Int
        self.hadStoredHistory = Self.hasStoredHistory(config: config)
        do {
            self.items = try Self.load(config: config)
            self.collapsed = false
        } catch {
            debug("ClipboardHistoryManager.init: load failed", error)
            self.items = []
            self.collapsed = true
        }
        self.sort()
    }

    @MainActor public mutating func reload() {
        guard self.enabled else {
            self.items = []
            return
        }
        self.hadStoredHistory = Self.hasStoredHistory(config: config)
        do {
            let newItems = try Self.load(config: config)
            self.items = newItems
            self.sort()
            self.collapsed = false
            // 保存できていない項目はここで失われるので、取り込み済みの記録も保存した時点へ戻す
            self.processedChangeCount = userDefaults.object(forKey: Self.processedChangeCountKey) as? Int
        } catch {
            debug("ClipboardHistoryManager.reload: load failed", error)
            self.collapsed = true
        }
    }

    @MainActor mutating func save() {
        // 読み込みに失敗している場合は上書きを行わない
        guard !self.collapsed else {
            return
        }
        // 有効化されていなければ上書きしない
        guard self.enabled else {
            return
        }
        // 本体アプリで設定をオフにして消した履歴を、手元の一覧で書き戻さない
        if self.hadStoredHistory, !Self.hasStoredHistory(config: config) {
            self.items = []
            self.hadStoredHistory = false
            return
        }
        do {
            try Self.save(self.items, config: config)
            self.hadStoredHistory = true
            // 保存できないまま記録すると、次の起動で取り込み直せない
            if let processedChangeCount {
                userDefaults.set(processedChangeCount, forKey: Self.processedChangeCountKey)
            }
        } catch {
            debug("ClipboardHistoryManager.init: save failed", error)
        }
    }

    @MainActor mutating func replaceItems(_ items: [ClipboardHistoryItem]) {
        self.items = items
        self.sort()
        self.save()
    }

    private mutating func sort() {
        self.items.sort(by: >)
    }

    @MainActor public mutating func checkUpdate() {
        guard self.enabled else {
            return
        }
        let pasteboard: any ClipboardPasteboard = self.pasteboard ?? UIPasteboard.general
        let changeCount = pasteboard.changeCount
        if changeCount == self.processedChangeCount || changeCount == self.unreadableChangeCount {
            return
        }
        if !pasteboard.hasStrings {
            return
        }
        let text = (pasteboard.strings ?? []).joined(separator: " ")
        guard !text.isEmpty else {
            self.unreadableChangeCount = changeCount
            return
        }
        self.processedChangeCount = changeCount
        guard text.utf16.count <= Self.maxTextLength else {
            return
        }
        var item = ClipboardHistoryItem(content: .text(text), createdData: Date())
            if let index = self.items.firstIndex(where: {item.content == $0.content}) {
                let oldItem = self.items.remove(at: index)
                if oldItem.pinnedDate != nil {
                    item.pinnedDate = Date()
                }
            }
            if self.items.isEmpty {
                self.items.append(item)
            } else if let index = self.items.firstIndex(where: { item > $0 }) {
                self.items.insert(item, at: index)
            } else {
                self.items.append(item)
        
        }
        // 増えすぎないように削除する
        while self.items.count > config.maxCount {
            self.items.removeLast()
        }
    }

    private static func historyFileURL(config: any ClipboardHistoryManagerConfiguration) -> URL? {
        config.saveDirectory?.appendingPathComponent("clipboard_history.json", isDirectory: false)
    }

    private static func hasStoredHistory(config: any ClipboardHistoryManagerConfiguration) -> Bool {
        historyFileURL(config: config).map { FileManager.default.fileExists(atPath: $0.path) } ?? false
    }

    /// 保存した履歴を消す。
    public static func removeStoredHistory(config: any ClipboardHistoryManagerConfiguration) {
        guard hasStoredHistory(config: config), let historyFileURL = historyFileURL(config: config) else {
            return
        }
        do {
            try FileManager.default.removeItem(at: historyFileURL)
        } catch {
            debug("ClipboardHistoryManager.removeStoredHistory: failed", error)
        }
    }

    static func load(config: any ClipboardHistoryManagerConfiguration) throws -> [ClipboardHistoryItem] {
        guard let historyFileURL = historyFileURL(config: config) else {
            throw IOError.sharedDirectoryInaccessible
        }
        let encoded: Data
        do {
            encoded = try Data(contentsOf: historyFileURL)
        } catch let error as NSError {
            // "No such file or directory"
            if error.code != 260 {
                throw error
            }
            return []
        }
        do {
            // 読めない項目があっても、残りの項目は失わないようにする
            return try JSONDecoder().decode([DecodedItem].self, from: encoded).compactMap(\.item)
        } catch {
            // 壊れたファイルは読み直しても直らないので、空から作り直す
            debug("ClipboardHistoryManager.load: broken history", error)
            return []
        }
    }

    private struct DecodedItem: Decodable {
        var item: ClipboardHistoryItem?

        init(from decoder: any Decoder) {
            self.item = try? ClipboardHistoryItem(from: decoder)
        }
    }

    enum IOError: Error {
        /// フルアクセスが存在しない
        case lackFullAccess
        /// 共有ディレクトリにアクセスできない
        case sharedDirectoryInaccessible
    }

    @MainActor static func save(_ items: [ClipboardHistoryItem], config: any ClipboardHistoryManagerConfiguration) throws {
        // jsonファイルとして共有空間に保存する
        // FullAccessがない場合は不可能なので`fail`にする
        guard SemiStaticStates.shared.hasFullAccess else {
            throw IOError.lackFullAccess
        }
        guard let historyFileURL = historyFileURL(config: config) else {
            throw IOError.sharedDirectoryInaccessible
        }
        let encoder = JSONEncoder()
        let encoded = try encoder.encode(items)

        try encoded.write(to: historyFileURL, options: .atomic)
    }
}

@MainActor
protocol ClipboardPasteboard {
    var changeCount: Int { get }
    var hasStrings: Bool { get }
    var strings: [String]? { get }
}

extension UIPasteboard: ClipboardPasteboard {}

#if DEBUG
extension ClipboardHistoryItem.Content: CustomDebugStringConvertible {
    var debugDescription: String {
        switch self {
        case .text(let string): return string
        }
    }
}
#endif

public protocol ClipboardHistoryManagerConfiguration {
    @MainActor var enabled: Bool { get }
    var saveDirectory: URL? { get }
    var maxCount: Int { get }
}
