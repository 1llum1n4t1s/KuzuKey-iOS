import AzooKeyUtils
import Foundation
import SwiftUI
import UIKit

/// 開いているユーザ辞書の画面。同期で変わった単語を、その場で受け取る
@MainActor
protocol OpenUserDictionary: AnyObject {
    var items: [UserDictionaryData] { get }
    /// 次に使う、ほかの単語と重ならない番号
    var nextID: Int { get }
    /// 同期で変わった一覧に入れ替える
    func replaceItems(_ items: [UserDictionaryData], nextID: Int)
}

/// 選んだフォルダーのファイルを使って、ユーザ辞書をほかの端末とそろえる。
///
/// 本体のアプリを開いている間だけ動く。キーボードは、そろえた後の変換用の辞書を読むだけ。
@MainActor
@Observable
final class DictionarySyncManager {
    enum Problem {
        case folderMissing, unreadFile, unwritableFolder, unreadableDictionary, saveFailure, newerVersion
    }

    static let shared = DictionarySyncManager()

    private static let bookmarkKey = "dictionary_sync_folder"
    private static let folderNameKey = "dictionary_sync_folder_name"
    private static let lastSyncKey = "dictionary_sync_last_date"
    private static let minimumInterval: TimeInterval = 60

    private(set) var folderName = UserDefaults.standard.string(forKey: folderNameKey)
    private(set) var lastSyncDate = UserDefaults.standard.object(forKey: lastSyncKey) as? Date
    private(set) var isSyncing = false
    private(set) var deviceCount: Int?
    private(set) var problem: Problem?

    @ObservationIgnored weak var openDictionary: (any OpenUserDictionary)?
    @ObservationIgnored private var bookmark = UserDefaults.standard.data(forKey: bookmarkKey)
    /// 起動時の辞書の移行が済むまでは、同期しない
    @ObservationIgnored private var isReady = false
    @ObservationIgnored private var hasPendingEdit = false
    @ObservationIgnored private var needsAnotherSync = false
    /// 同期の計算の間に、記録が変わったかどうかを見分ける番号
    @ObservationIgnored private var recordRevision = 0
    @ObservationIgnored private var lastAttempt = Date.distantPast
    @ObservationIgnored private var delayedSync: Task<Void, Never>?

    var isEnabled: Bool { folderName != nil }

    private init() {}

    // MARK: フォルダー

    func chooseFolder(_ url: URL) {
        guard let bookmark = try? DictionarySyncFolder.bookmark(for: url) else {
            problem = .folderMissing
            return
        }
        self.bookmark = bookmark
        folderName = (try? url.resourceValues(forKeys: [.localizedNameKey]).localizedName) ?? url.lastPathComponent
        deviceCount = nil
        lastSyncDate = nil
        saveSettings()
        sync(force: true)
    }

    /// 同期をやめる。記録は残し、また始めたときに、その間に消した単語が戻らないようにする
    func stop() {
        bookmark = nil
        folderName = nil
        deviceCount = nil
        lastSyncDate = nil
        problem = nil
        saveSettings()
    }

    private func saveSettings() {
        UserDefaults.standard.set(bookmark, forKey: Self.bookmarkKey)
        UserDefaults.standard.set(folderName, forKey: Self.folderNameKey)
        UserDefaults.standard.set(lastSyncDate, forKey: Self.lastSyncKey)
    }

    // MARK: 同期の時機

    func start() {
        isReady = true
        sync()
    }

    /// 一覧での編集を記録する。ユーザ辞書を保存する前に呼ぶ
    /// - returns: 編集を保存してよいか。記録できないまま保存すると、消した単語が次の同期で戻る
    func recordEdit(to items: [UserDictionaryData]) -> Bool {
        do {
            let stored = try Self.loadRecord()
            guard case var .found(record) = stored else {
                // 記録が壊れていたら、同期で作り直すまで、削除を伝えられない
                return !(stored == .damaged && isEnabled)
            }
            let before = record
            record.recordEdit(from: (UserDictionary.get()?.items ?? []).map(\.core), to: items.map(\.core), now: Self.now)
            guard record != before else {
                return true
            }
            try Self.save(Self.encoded(record))
            recordRevision += 1
        } catch {
            guard isEnabled else {
                return true
            }
            problem = Self.problem(for: error)
            return false
        }
        guard isEnabled else {
            return true
        }
        hasPendingEdit = true
        delayedSync?.cancel()
        delayedSync = Task {
            // 続けて編集する間は待つ
            try? await Task.sleep(for: .seconds(2))
            if !Task.isCancelled {
                sync(force: true)
            }
        }
        return true
    }

    /// アプリを離れる前に、まだ書いていない編集を書く
    func flush() {
        if hasPendingEdit {
            sync(force: true)
        }
    }

    /// - Parameter force: 直前に同期していても行う
    func sync(force: Bool = false) {
        guard isReady, isEnabled else {
            return
        }
        guard !isSyncing else {
            needsAnotherSync = needsAnotherSync || force
            return
        }
        guard force || hasPendingEdit || Date().timeIntervalSince(lastAttempt) >= Self.minimumInterval else {
            return
        }
        isSyncing = true
        var backgroundTask = UIBackgroundTaskIdentifier.invalid
        backgroundTask = UIApplication.shared.beginBackgroundTask {
            UIApplication.shared.endBackgroundTask(backgroundTask)
            backgroundTask = .invalid
        }
        Task {
            repeat {
                needsAnotherSync = false
                await syncOnce()
            } while needsAnotherSync && isEnabled
            isSyncing = false
            UIApplication.shared.endBackgroundTask(backgroundTask)
            backgroundTask = .invalid
        }
    }

    private func syncOnce() async {
        guard let bookmark else {
            return
        }
        lastAttempt = Date()
        delayedSync?.cancel()
        let folder = DictionarySyncFolder(bookmark: bookmark)
        do {
            let contents = try await folder.load()
            guard self.bookmark == bookmark else {
                // 待つ間に、フォルダーを変えたか、同期をやめた
                needsAnotherSync = true
                return
            }
            guard let result = try await merge(contents.files, bookmark: bookmark) else {
                needsAnotherSync = true
                return
            }
            if let publication = result.publication {
                do {
                    try await folder.publish(name: publication.name, data: publication.data)
                } catch {
                    hasPendingEdit = true
                    throw error
                }
            }
            guard self.bookmark == bookmark else {
                needsAnotherSync = true
                return
            }
            if let renewed = contents.renewedBookmark {
                self.bookmark = renewed
            }
            deviceCount = result.deviceCount
            problem = result.hasNewerVersion ? .newerVersion : result.hasUnreadFile ? .unreadFile : nil
            if !result.hasUnreadFile {
                lastSyncDate = Date()
            }
            saveSettings()
        } catch {
            if self.bookmark == bookmark {
                problem = Self.problem(for: error)
            }
        }
    }

    // MARK: 合わせる

    private enum Failure: Error {
        case unreadableDictionary
    }

    /// - returns: 計算の間に、フォルダーを変えたか、同期をやめたときは`nil`
    private func merge(_ files: [DictionarySyncFile], bookmark: Data) async throws -> DictionarySyncResult? {
        while self.bookmark == bookmark {
            let stored = UserDictionary.get()
            if stored == nil, UserDefaults.standard.data(forKey: "user_dict") != nil {
                // 壊れた辞書を空とみなして上書きしない
                throw Failure.unreadableDictionary
            }
            let screen = openDictionary
            let items = screen?.items ?? stored?.items ?? []
            let firstID = screen?.nextID ?? (items.map(\.id).max() ?? -1) + 1
            let revision = recordRevision
            hasPendingEdit = false
            let entries = items.map(\.core)
            let computer = UIDevice.current.model
            let appVersion = SharedStore.currentAppVersion?.description ?? ""
            // 単語が多いと時間がかかるので、画面の外で計算する
            let (result, record, nextID) = try await Task.detached(priority: .userInitiated) {
                let stored = try Self.loadRecord()
                var nextID = firstID
                let result = try DictionarySyncRecord.merge(
                    record: stored.record,
                    isRecordDamaged: stored == .damaged,
                    files: files,
                    entries: entries,
                    computer: computer,
                    appVersion: appVersion,
                    now: Self.now
                ) {
                    defer { nextID += 1 }
                    return nextID
                }
                return (result, result.record == stored.record ? nil : try Self.encoded(result.record), nextID)
            }.value

            // ここからは待たないので、一覧での編集は間に入らない。計算の間に編集していたら、やり直す
            guard self.bookmark == bookmark else {
                return nil
            }
            let current = openDictionary
            guard revision == recordRevision, current === screen,
                  (current?.items ?? UserDictionary.get()?.items ?? []) == items,
                  current.map({ $0.nextID == firstID }) ?? true else {
                continue
            }
            // 記録を先に保存する。途中で止まっても、次の同期で辞書を記録に合わせられる
            if let record {
                try Self.save(record)
            }
            if result.entries != entries {
                let shared = Dictionary(items.map { ($0.id, $0.shared) }) { first, _ in first }
                let updated = result.entries.map { UserDictionaryData($0, shared: shared[$0.id] ?? false) }
                current?.replaceItems(updated, nextID: nextID)
                UserDictionary(items: updated).save()
                // 失敗しても、次に起動したときに作り直す
                AdditionalDictManager().userDictUpdate()
            }
            return result
        }
        return nil
    }

    private nonisolated static var now: UInt64 {
        UInt64(max(0, Date().timeIntervalSince1970 * 1000))
    }

    private static func problem(for error: any Error) -> Problem {
        switch error {
        case DictionarySyncFolder.Failure.missing: .folderMissing
        case DictionarySyncFolder.Failure.unwritable: .unwritableFolder
        case DictionarySyncRecord.Failure.newerVersion: .newerVersion
        case DictionarySyncRecord.Failure.unreadFile: .unreadFile
        case Failure.unreadableDictionary: .unreadableDictionary
        case is RecordSaveFailure: .saveFailure
        default: .unreadFile
        }
    }

    // MARK: 記録

    private struct RecordSaveFailure: Error {}

    private enum StoredRecord: Equatable {
        case missing
        case damaged
        case found(DictionarySyncRecord)

        var record: DictionarySyncRecord? {
            if case let .found(record) = self { record } else { nil }
        }
    }

    private nonisolated static func recordURL() throws -> URL {
        try FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
            .appendingPathComponent("dictionary_sync.json", isDirectory: false)
    }

    private nonisolated static func loadRecord() throws -> StoredRecord {
        do {
            return try DictionarySyncRecord.load(from: Data(contentsOf: recordURL())).map(StoredRecord.found) ?? .damaged
        } catch CocoaError.fileReadNoSuchFile {
            return .missing
        }
    }

    private nonisolated static func encoded(_ record: DictionarySyncRecord) throws -> Data {
        do {
            return try record.encoded()
        } catch {
            throw RecordSaveFailure()
        }
    }

    private static func save(_ record: Data) throws {
        do {
            try record.write(to: recordURL(), options: .atomic)
        } catch {
            throw RecordSaveFailure()
        }
    }
}

extension UserDictionaryData {
    var core: UserDictionaryEntryCore {
        .init(
            ruby: ruby,
            word: word,
            isVerb: isVerb,
            isPersonName: isPersonName,
            isPlaceName: isPlaceName,
            id: id,
            isTemplateMode: isTemplateMode,
            formatLiteral: formatLiteral
        )
    }

    init(_ core: UserDictionaryEntryCore, shared: Bool?) {
        self.init(
            ruby: core.ruby,
            word: core.word,
            isVerb: core.isVerb,
            isPersonName: core.isPersonName,
            isPlaceName: core.isPlaceName,
            id: core.id,
            shared: shared,
            isTemplateMode: core.isTemplateMode,
            formatLiteral: core.formatLiteral
        )
    }
}
