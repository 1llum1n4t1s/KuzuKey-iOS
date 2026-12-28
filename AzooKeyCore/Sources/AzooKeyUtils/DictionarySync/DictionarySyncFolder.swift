import Foundation

/// 利用者が選んだ同期フォルダー。クラウドストレージのアプリを待つことがあるので、読み書きは画面の外で行う。
public struct DictionarySyncFolder: Sendable {
    public enum Failure: Error {
        /// フォルダーが無いか、開けない
        case missing
        case unwritable
    }

    public struct Contents: Sendable {
        public var files: [DictionarySyncFile]
        /// 作り直した、フォルダーを覚えておくためのデータ
        public var renewedBookmark: Data?
    }

    private static let timeout: TimeInterval = 60

    private let bookmark: Data

    public init(bookmark: Data) {
        self.bookmark = bookmark
    }

    public static func bookmark(for url: URL) throws -> Data {
        let isAccessing = url.startAccessingSecurityScopedResource()
        defer {
            if isAccessing {
                url.stopAccessingSecurityScopedResource()
            }
        }
        return try url.bookmarkData()
    }

    public func load() async throws -> Contents {
        try await access { base, renewedBookmark, session in
            .init(files: try Self.files(for: base, session: session), renewedBookmark: renewedBookmark)
        }
    }

    public func publish(name: String, data: Data) async throws {
        try await access { base, _, session in
            do {
                let directory = try Self.directory(for: base) { try session.hasDirectory(base.appendingPathComponent($0, isDirectory: true)) }
                try session.write(directory) {
                    try FileManager.default.createDirectory(at: $0, withIntermediateDirectories: true)
                }
                try session.write(directory.appendingPathComponent(name, isDirectory: false), options: .forReplacing) { url in
                    do {
                        try data.write(to: url, options: .atomic)
                    } catch {
                        // 入れ替えに対応しない保存先では、直接書く
                        try data.write(to: url)
                    }
                }
            } catch let error as CocoaError where error.isTemporary {
                throw error
            } catch {
                throw Failure.unwritable
            }
        }
    }

    /// Windows 版と同じ置き場。置き場の中を選んだときも、同じ場所を使う
    /// - Parameter contains: 選んだフォルダーに、この名前のものがあるか
    static func directory(for base: URL, contains: (String) throws -> Bool) rethrows -> URL {
        let parent = base.deletingLastPathComponent().lastPathComponent
        if base.lastPathComponent.lowercased() == "userdictionary", parent.lowercased() == "kuzukey" {
            return base
        }
        let inside = base.appendingPathComponent("UserDictionary", isDirectory: true)
        if base.lastPathComponent.lowercased() == "kuzukey", try contains("UserDictionary") {
            return inside
        }
        return base.appendingPathComponent("KuzuKey", isDirectory: true).appendingPathComponent("UserDictionary", isDirectory: true)
    }

    /// 置き場にある名前から、読むファイルの名前を求める。同期アプリが作る競合のコピーも読む
    static func deviceFileName(for name: String) -> String? {
        var name = name
        if name.hasPrefix("."), name.hasSuffix(".icloud") {
            // まだ端末に届いていない iCloud Drive のファイル
            name = String(name.dropFirst().dropLast(".icloud".count))
        }
        guard name.count > ".json".count, name.lowercased().hasSuffix(".json"), !name.hasPrefix("."), !name.hasPrefix("~") else {
            return nil
        }
        return name
    }

    private static func files(for base: URL, session: Session) throws -> [DictionarySyncFile] {
        let directory = try directory(for: base) { try session.hasDirectory(base.appendingPathComponent($0, isDirectory: true)) }
        // まだ端末に届いていないフォルダーを、無いとみなさないように、上から順に確かめる
        var parent = base
        for component in directory.pathComponents.dropFirst(base.pathComponents.count) {
            parent.appendPathComponent(component, isDirectory: true)
            guard try session.hasDirectory(parent) else {
                return []
            }
        }
        let names = try session.read(directory) {
            try FileManager.default.contentsOfDirectory(atPath: $0.path)
        }
        return Set(names.compactMap(deviceFileName)).sorted().compactMap { name in
            do {
                return try session.read(directory.appendingPathComponent(name, isDirectory: false)) { url in
                    let values = try url.resourceValues(forKeys: [.fileSizeKey, .isDirectoryKey])
                    guard values.isDirectory != true else {
                        return nil
                    }
                    guard values.fileSize ?? 0 <= DictionarySyncFormat.maxFileBytes else {
                        return .init(name: name, content: .unusable)
                    }
                    return .init(name: name, data: try Data(contentsOf: url))
                }
            } catch {
                return .init(name: name, content: .unread)
            }
        }
    }

    private func access<T: Sendable>(_ body: @escaping @Sendable (URL, Data?, Session) throws -> T) async throws -> T {
        try await withCheckedThrowingContinuation { continuation in
            DispatchQueue.global(qos: .utility).async {
                continuation.resume(with: Result {
                    var isStale = false
                    guard let base = try? URL(resolvingBookmarkData: bookmark, bookmarkDataIsStale: &isStale) else {
                        throw Failure.missing
                    }
                    let isAccessing = base.startAccessingSecurityScopedResource()
                    defer {
                        if isAccessing {
                            base.stopAccessingSecurityScopedResource()
                        }
                    }
                    let session = Session(timeout: Self.timeout)
                    defer { session.finish() }
                    do {
                        guard try session.hasDirectory(base) else {
                            throw Failure.missing
                        }
                    } catch let error as CocoaError where error.isTemporary {
                        // 応答を待ち切れなかっただけのフォルダーを、選び直させない
                        throw error
                    } catch {
                        throw Failure.missing
                    }
                    return try body(base, isStale ? try? base.bookmarkData() : nil, session)
                })
            }
        }
    }

    /// クラウドストレージのアプリと調整しながらの読み書き。応答がなければ、決めた時間で諦める
    private final class Session {
        private let coordinator: NSFileCoordinator
        private let deadline: Date
        private let cancellation: DispatchWorkItem

        init(timeout: TimeInterval) {
            nonisolated(unsafe) let coordinator = NSFileCoordinator()
            self.coordinator = coordinator
            self.deadline = Date(timeIntervalSinceNow: timeout)
            // `cancel`は、ほかのスレッドから呼べる
            self.cancellation = DispatchWorkItem { coordinator.cancel() }
            DispatchQueue.global(qos: .utility).asyncAfter(deadline: .now() + timeout, execute: cancellation)
        }

        func finish() {
            cancellation.cancel()
        }

        /// フォルダーがあるか。中身のダウンロードは待たない。確かめられないときは失敗にする
        func hasDirectory(_ url: URL) throws -> Bool {
            do {
                return try read(url, options: .immediatelyAvailableMetadataOnly) {
                    try $0.resourceValues(forKeys: [.isDirectoryKey]).isDirectory == true
                }
            } catch CocoaError.fileReadNoSuchFile, CocoaError.fileNoSuchFile {
                return false
            }
        }

        func read<T>(_ url: URL, options: NSFileCoordinator.ReadingOptions = .withoutChanges, _ body: (URL) throws -> T) throws -> T {
            try checkDeadline()
            var error: NSError?
            var result: Result<T, any Error>?
            coordinator.coordinate(readingItemAt: url, options: options, error: &error) { url in
                result = Result { try body(url) }
            }
            return try Self.value(result, error)
        }

        func write<T>(_ url: URL, options: NSFileCoordinator.WritingOptions = [], _ body: (URL) throws -> T) throws -> T {
            try checkDeadline()
            var error: NSError?
            var result: Result<T, any Error>?
            coordinator.coordinate(writingItemAt: url, options: options, error: &error) { url in
                result = Result { try body(url) }
            }
            return try Self.value(result, error)
        }

        private func checkDeadline() throws {
            guard Date() < deadline else {
                throw CocoaError(.userCancelled)
            }
        }

        private static func value<T>(_ result: Result<T, any Error>?, _ error: NSError?) throws -> T {
            if let error {
                throw error
            }
            guard let result else {
                throw CocoaError(.userCancelled)
            }
            return try result.get()
        }
    }
}

private extension CocoaError {
    /// 時間切れか、クラウドストレージにつながらないだけで、後で成功することがあるか
    var isTemporary: Bool {
        code == .userCancelled || code == .ubiquitousFileUbiquityServerNotAvailable
    }
}
