import AuthenticationServices
import AzooKeyUtils
import Contacts
import Foundation
import KeyboardViews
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

/// 選んだフォルダーか Google ドライブのファイルを使って、ユーザ辞書をほかの端末とそろえる。
///
/// 本体のアプリを開いている間だけ動く。キーボードは、そろえた後の変換用の辞書を読むだけ。
@MainActor
@Observable
final class DictionarySyncManager {
    enum Problem {
        case folderMissing, unreadFile, unwritableFolder, unreadableDictionary, saveFailure, newerVersion
        case signInRequired, signInFailure, driveUnavailable, driveFull
    }

    /// 同期の置き場。待つ間に変わったかどうかを見分けられるように、つなぐたびに別のものにする
    private enum Destination: Equatable {
        case folder(bookmark: Data)
        case drive(connection: UUID)
    }

    /// 前に Google ドライブに書いた、自分のファイル。検索にまだ出てこなくても、同じファイルを書き直すために覚えておく
    private struct DriveFile: Codable {
        var name: String
        var id: String
    }

    static let shared = DictionarySyncManager()

    private static let bookmarkKey = "dictionary_sync_folder"
    private static let folderNameKey = "dictionary_sync_folder_name"
    private static let driveAccountKey = "dictionary_sync_drive_account"
    private static let driveFileKey = "dictionary_sync_drive_file"
    private static let lastSyncKey = "dictionary_sync_last_date"
    private static let minimumInterval: TimeInterval = 60

    private(set) var folderName = UserDefaults.standard.string(forKey: folderNameKey)
    /// つないでいる Google アカウント。名前を得られなかったときは空
    private(set) var driveAccount = UserDefaults.standard.string(forKey: driveAccountKey)
    private(set) var lastSyncDate = UserDefaults.standard.object(forKey: lastSyncKey) as? Date
    private(set) var isSyncing = false
    private(set) var deviceCount: Int?
    private(set) var problem: Problem?
    /// 進行中のログイン。待つ間に同期を止めたか、置き場を選び直したら、結果を使わないように外す
    private var signInID: UUID?

    @ObservationIgnored weak var openDictionary: (any OpenUserDictionary)?
    @ObservationIgnored private var destination: Destination?
    @ObservationIgnored private var drive: DictionarySyncDrive?
    @ObservationIgnored private var driveFile: DriveFile?
    /// 起動時の辞書の移行が済むまでは、同期しない
    @ObservationIgnored private var isReady = false
    @ObservationIgnored private var hasPendingEdit = false
    @ObservationIgnored private var needsAnotherSync = false
    /// 同期の計算の間に、記録が変わったかどうかを見分ける番号
    @ObservationIgnored private var recordRevision = 0
    @ObservationIgnored private var lastAttempt = Date.distantPast
    @ObservationIgnored private var delayedSync: Task<Void, Never>?
    /// アプリを離れても同期を続けるための時間。時間切れになると、同期中でも`.invalid`に戻る
    @ObservationIgnored private var backgroundTask = UIBackgroundTaskIdentifier.invalid

    var isEnabled: Bool { folderName != nil || driveAccount != nil }
    var isSigningIn: Bool { signInID != nil }

    private init() {
        if driveAccount != nil {
            destination = .drive(connection: UUID())
            driveFile = UserDefaults.standard.data(forKey: Self.driveFileKey).flatMap { try? JSONDecoder().decode(DriveFile.self, from: $0) }
        } else {
            destination = UserDefaults.standard.data(forKey: Self.bookmarkKey).map(Destination.folder)
            // アプリを入れ直しても、キーチェーンには前の許可が残る
            GoogleDriveCredential.delete()
        }
    }

    // MARK: 置き場

    /// フォルダーを選ぶ画面が、選んだフォルダーを渡せなかった
    func folderSelectionFailed() {
        problem = .folderMissing
    }

    func chooseFolder(_ url: URL) {
        guard let bookmark = try? DictionarySyncFolder.bookmark(for: url) else {
            problem = .folderMissing
            return
        }
        disconnect()
        destination = .folder(bookmark: bookmark)
        folderName = (try? url.resourceValues(forKeys: [.localizedNameKey]).localizedName) ?? url.lastPathComponent
        saveSettings()
        sync(force: true)
    }

    /// Google にログインして、Google ドライブで同期を始める
    /// - Parameter authenticate: ログインの画面を開き、戻った結果を返す
    func signIn(authenticate: (URL) async throws -> URL) async {
        let attempt = GoogleDriveAuthorization.Attempt()
        let id = UUID()
        signInID = id
        defer {
            if signInID == id {
                signInID = nil
            }
        }
        do {
            let callback = try await authenticate(attempt.url)
            let token = try await attempt.finish(callback: callback)
            let drive = DictionarySyncDrive(refreshToken: token)
            let account = (try? await drive.accountName()) ?? ""
            guard signInID == id else {
                return
            }
            try GoogleDriveCredential.save(token)
            // 前の許可を消した後に、新しい許可を消さないように、ここでは置き場だけを外す
            clearDestination()
            self.drive = drive
            destination = .drive(connection: UUID())
            driveAccount = account
            saveSettings()
            sync(force: true)
        } catch ASWebAuthenticationSessionError.canceledLogin, GoogleDriveAuthorization.Failure.denied {
            // 利用者がやめた
        } catch {
            if signInID == id {
                problem = error is GoogleDriveCredential.Failure ? .saveFailure : .signInFailure
            }
        }
    }

    private func disconnect() {
        signInID = nil
        GoogleDriveCredential.delete()
        clearDestination()
    }

    private func clearDestination() {
        destination = nil
        drive = nil
        driveFile = nil
        folderName = nil
        driveAccount = nil
        deviceCount = nil
        lastSyncDate = nil
        problem = nil
    }

    /// 同期をやめる。記録は残し、また始めたときに、その間に消した単語が戻らないようにする
    ///
    /// Google の許可は取り消さない。取り消すと、同じアカウントのほかの端末の同期も止まる
    ///
    /// 流す設定もオフにする。次に別の置き場を選んだとき、確かめないまま連絡先の名前を書かないようにする
    func stop() {
        disconnect()
        SyncsContacts.value = false
        SyncsSystemDictionary.value = false
        SystemLexiconFile.remove()
        saveSettings()
    }

    private func saveSettings() {
        let bookmark: Data? = if case let .folder(bookmark) = destination { bookmark } else { nil }
        UserDefaults.standard.set(bookmark, forKey: Self.bookmarkKey)
        UserDefaults.standard.set(driveAccount, forKey: Self.driveAccountKey)
        UserDefaults.standard.set(driveFile.flatMap { try? JSONEncoder().encode($0) }, forKey: Self.driveFileKey)
        UserDefaults.standard.set(folderName, forKey: Self.folderNameKey)
        UserDefaults.standard.set(lastSyncDate, forKey: Self.lastSyncKey)
    }

    // MARK: 同期の時機

    func start() {
        isReady = true
        sync()
    }

    /// 流す設定を利用者が変えた
    func sourceChanged(_ source: DictionarySyncSource, isOn: Bool) {
        if isOn {
            do {
                // オフにした後に同期していなくても入れ直しとして扱い、ほかの端末で消した単語を戻す
                if case var .found(record) = try Self.loadRecord(), record.restartImport(from: source) {
                    try Self.save(Self.encoded(record))
                    recordRevision += 1
                }
            } catch {
                problem = Self.problem(for: error)
            }
        } else if source == .systemDictionary {
            // 同期できない間も、使わない単語を残さない
            SystemLexiconFile.remove()
        }
        sync(force: true)
    }

    /// 一覧での編集を記録する。ユーザ辞書を保存する前に呼ぶ
    /// - returns: 編集を保存してよいか。記録できないまま保存すると、消した単語が次の同期で戻る
    func recordEdit(to items: [UserDictionaryData]) -> Bool {
        do {
            let old = (UserDictionary.get()?.items ?? []).map(\.core)
            let new = items.map(\.core)
            switch try Self.loadRecord() {
            case .damaged:
                // 記録が壊れていたら、同期で作り直すまで、削除を伝えられない
                return !isEnabled
            case .missing:
                // 最初の同期がまだ済んでいない。伝える削除は無いので、次の同期だけを予約する
                guard old != new else {
                    return true
                }
            case var .found(record):
                let before = record
                record.recordEdit(from: old, to: new, now: Self.now)
                guard record != before else {
                    return true
                }
                try Self.save(Self.encoded(record))
                recordRevision += 1
            }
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
        if UIApplication.shared.applicationState == .background {
            // 待つ間に止められるので、すぐに始める。同期は、この後に続く辞書の保存より後に動く
            sync(force: true)
            return true
        }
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
            // 離れている間に時間切れで止まっていた同期は、古い内容で終わるので、やり直す
            needsAnotherSync = needsAnotherSync || force || backgroundTask == .invalid
            return
        }
        guard force || hasPendingEdit || Date().timeIntervalSince(lastAttempt) >= Self.minimumInterval else {
            return
        }
        isSyncing = true
        beginBackgroundTask()
        Task {
            repeat {
                if backgroundTask == .invalid {
                    beginBackgroundTask()
                }
                needsAnotherSync = false
                await syncOnce()
                endBackgroundTask()
            } while needsAnotherSync && isEnabled
            isSyncing = false
        }
    }

    private func beginBackgroundTask() {
        backgroundTask = UIApplication.shared.beginBackgroundTask { [weak self] in
            self?.endBackgroundTask()
        }
    }

    private func endBackgroundTask() {
        guard backgroundTask != .invalid else {
            return
        }
        UIApplication.shared.endBackgroundTask(backgroundTask)
        backgroundTask = .invalid
    }

    private func syncOnce() async {
        guard let destination else {
            return
        }
        lastAttempt = Date()
        delayedSync?.cancel()
        do {
            let contents = try await load(from: destination)
            guard self.destination == destination else {
                // 待つ間に、置き場を変えたか、同期をやめた
                needsAnotherSync = true
                return
            }
            guard let result = try await merge(contents.files, destination: destination) else {
                needsAnotherSync = true
                return
            }
            if let publication = result.publication {
                do {
                    try await contents.publish(publication.name, publication.data)
                } catch {
                    hasPendingEdit = true
                    throw error
                }
            }
            guard self.destination == destination else {
                needsAnotherSync = true
                return
            }
            if let renewed = contents.renewedBookmark {
                self.destination = .folder(bookmark: renewed)
            }
            deviceCount = result.deviceCount
            problem = result.hasNewerVersion ? .newerVersion : result.hasUnreadFile ? .unreadFile : nil
            if !result.hasUnreadFile {
                lastSyncDate = Date()
            }
            saveSettings()
        } catch {
            if self.destination == destination {
                problem = Self.problem(for: error)
            }
        }
    }

    private struct Contents {
        var files: [DictionarySyncFile]
        var renewedBookmark: Data?
        var publish: (_ name: String, _ data: Data) async throws -> Void
    }

    private func load(from destination: Destination) async throws -> Contents {
        switch destination {
        case let .folder(bookmark):
            let folder = DictionarySyncFolder(bookmark: bookmark)
            let contents = try await folder.load()
            return .init(files: contents.files, renewedBookmark: contents.renewedBookmark) { name, data in
                try await folder.publish(name: name, data: data)
            }
        case .drive:
            let drive = try connectedDrive()
            let contents = try await drive.load()
            // ログインのときに得られなかった名前を取り直す
            if driveAccount?.isEmpty == true, let account = try? await drive.accountName(), self.destination == destination {
                driveAccount = account
            }
            return .init(files: contents.files) { name, data in
                let known = self.driveFile.flatMap { $0.name == name ? $0.id : nil }
                let id = try await drive.publish(name: name, data: data, fileID: contents.fileIDs[name] ?? known)
                if self.destination == destination {
                    self.driveFile = .init(name: name, id: id)
                    self.saveSettings()
                }
            }
        }
    }

    private func connectedDrive() throws -> DictionarySyncDrive {
        if let drive {
            return drive
        }
        guard let token = try GoogleDriveCredential.load() else {
            throw GoogleDriveAuthorization.Failure.signInRequired
        }
        let drive = DictionarySyncDrive(refreshToken: token)
        self.drive = drive
        return drive
    }

    // MARK: 合わせる

    private enum Failure: Error {
        case unreadableDictionary
    }

    /// - returns: 計算の間に、置き場を変えたか、同期をやめたときは`nil`
    private func merge(_ files: [DictionarySyncFile], destination: Destination) async throws -> DictionarySyncResult? {
        while self.destination == destination {
            // 待つ間の編集を見落とさないように、一覧より先に読む
            let imports = await Self.imports()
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
                    imports: imports,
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
            guard self.destination == destination else {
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

    static var canReadContacts: Bool {
        [.authorized, .limited].contains(CNContactStore.authorizationStatus(for: .contacts))
    }

    private static func imports() async -> [DictionarySyncSource: DictionarySyncSource.Content] {
        // 許可を取り消されたときも、流した単語を消す
        let syncsSystemDictionary = SyncsSystemDictionary.value && SemiStaticStates.shared.hasFullAccess
        let syncsContacts = SyncsContacts.value && canReadContacts
        return await Task.detached(priority: .userInitiated) {
            var imports: [DictionarySyncSource: DictionarySyncSource.Content] = [:]
            if syncsSystemDictionary {
                imports[.systemDictionary] = SystemLexiconFile.load().map { .words($0) } ?? .unavailable
            } else {
                SystemLexiconFile.remove()
            }
            if syncsContacts {
                imports[.contacts] = (try? ContactNames.load()).map { .words(Array($0)) } ?? .unavailable
            }
            return imports
        }.value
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
        case GoogleDriveAuthorization.Failure.signInRequired: .signInRequired
        case DictionarySyncDrive.Failure.storageFull: .driveFull
        case is DictionarySyncDrive.Failure, is GoogleDriveAuthorization.Failure, is GoogleDriveCredential.Failure, is URLError: .driveUnavailable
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
