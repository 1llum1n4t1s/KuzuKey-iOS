import Foundation

/// Google ドライブを使う同期の置き場。
///
/// KuzuKey が作ったファイルだけが見える。フォルダーやファイルの名前は重なることも、利用者が動かすこともあるので、
/// 置いた場所ではなく、ファイルに付けた印で見つける。
public actor DictionarySyncDrive {
    public enum Failure: Error {
        case storageFull
        /// ファイルかフォルダーが無くなっていた
        case notFound
    }

    public struct Contents: Sendable {
        public var files: [DictionarySyncFile]
        /// ファイルの名前から、書き直すときに使う番号を求める
        public var fileIDs: [String: String]
    }

    private struct Item: Decodable {
        var id: String
        var name: String?
        var size: String?
        var trashed: Bool?
    }

    private struct ItemList: Decodable {
        var files: [Item]
        var nextPageToken: String?
    }

    private struct Metadata: Encodable {
        var name: String
        var mimeType: String?
        var parents: [String]?
        var properties: [String: String]?
    }

    private static let api = "https://www.googleapis.com/drive/v3"
    private static let upload = "https://www.googleapis.com/upload/drive/v3/files"
    private static let folderType = "application/vnd.google-apps.folder"
    private static let property = "kuzukey"
    private static let fileMark = "user-dictionary"
    private static let folderMark = "user-dictionary-folder"
    private static let rootMark = "root-folder"
    /// Windows版のフォルダー方式が作る`KuzuKey`と重ならない名前にする。Windows版と同じ
    private static let rootName = "KuzuKey Sync"
    /// 前の版が付けた名前
    private static let oldRootName = "KuzuKey"

    private let refreshToken: String
    private let transport: GoogleDriveAuthorization.Transport
    private var accessToken: (value: String, expiry: Date)?

    public init(refreshToken: String, transport: @escaping GoogleDriveAuthorization.Transport = GoogleDriveAuthorization.send) {
        self.refreshToken = refreshToken
        self.transport = transport
    }

    /// ログインしているアカウント。どの端末でも同じものを選べるように、画面に出す
    public func accountName() async throws -> String {
        struct About: Decodable {
            struct User: Decodable {
                var emailAddress: String
            }
            var user: User
        }
        let url = GoogleDriveAuthorization.url("\(Self.api)/about", [("fields", "user(emailAddress)")])
        return try decode(About.self, from: await perform(.init(url: url)).0).user.emailAddress
    }

    public func load() async throws -> Contents {
        var contents = Contents(files: [], fileIDs: [:])
        for item in try await items(mark: Self.fileMark) {
            guard let name = item.name.flatMap(DictionarySyncFolder.deviceFileName) else {
                continue
            }
            let isCopy = contents.fileIDs[name] != nil
            let shownName = isCopy ? "\(name.dropLast(".json".count)) (\(item.id)).json" : name
            if !isCopy {
                contents.fileIDs[name] = item.id
            }
            if let file = try await read(item, name: shownName) {
                contents.files.append(file)
            } else if !isCopy {
                contents.fileIDs[name] = nil
            }
        }
        return contents
    }

    /// - Parameter fileID: 前に書いたファイルの番号。無くなっていれば作り直す
    /// - returns: 書いたファイルの番号
    public func publish(name: String, data: Data, fileID: String?) async throws -> String {
        let id = try await write(name: name, data: data, fileID: fileID)
        // 辞書は送れているので、名前を変えられなくても失敗にしない（次に送るときにやり直す）
        try? await renameOldRoot()
        return id
    }

    /// 前の版が作ったフォルダーを、今の名前に変える。利用者が付けた名前は変えない
    private func renameOldRoot() async throws {
        for root in try await items(mark: Self.rootMark) where root.name == Self.oldRootName {
            var request = URLRequest(url: GoogleDriveAuthorization.url("\(Self.api)/files/\(root.id)", [("fields", "id")]))
            request.httpMethod = "PATCH"
            request.setValue("application/json; charset=UTF-8", forHTTPHeaderField: "Content-Type")
            request.httpBody = try JSONEncoder().encode(Metadata(name: Self.rootName))
            _ = try await perform(request)
        }
    }

    private func write(name: String, data: Data, fileID: String?) async throws -> String {
        if let fileID {
            do {
                let item = try await send(data, method: "PATCH", to: "\(Self.upload)/\(fileID)", metadata: .init(name: name))
                if item.trashed != true {
                    return item.id
                }
            } catch Failure.notFound {
            }
        }
        let metadata = Metadata(
            name: name,
            mimeType: "application/json",
            parents: [try await folder()],
            properties: [Self.property: Self.fileMark]
        )
        return try await send(data, method: "POST", to: Self.upload, metadata: metadata).id
    }

    // MARK: ファイル

    /// - returns: 一覧を得た後に消えていれば`nil`
    private func read(_ item: Item, name: String) async throws -> DictionarySyncFile? {
        guard item.size.flatMap(Int.init) ?? 0 <= DictionarySyncFormat.maxFileBytes else {
            return .init(name: name, content: .unusable)
        }
        do {
            let url = GoogleDriveAuthorization.url("\(Self.api)/files/\(item.id)", [("alt", "media")])
            return .init(name: name, data: try await perform(.init(url: url)).0)
        } catch Failure.notFound {
            return nil
        } catch GoogleDriveAuthorization.Failure.signInRequired {
            throw GoogleDriveAuthorization.Failure.signInRequired
        } catch {
            return .init(name: name, content: .unread)
        }
    }

    private func items(mark: String) async throws -> [Item] {
        var items: [Item] = []
        var page: String?
        repeat {
            var parameters = [
                ("q", "properties has { key='\(Self.property)' and value='\(mark)' } and trashed = false"),
                ("orderBy", "modifiedTime desc"),
                ("pageSize", "1000"),
                ("fields", "nextPageToken,files(id,name,size)"),
            ]
            if let page {
                parameters.append(("pageToken", page))
            }
            let url = GoogleDriveAuthorization.url("\(Self.api)/files", parameters)
            let list = try decode(ItemList.self, from: await perform(.init(url: url)).0)
            items += list.files
            page = list.nextPageToken
        } while page != nil
        return items
    }

    private func folder() async throws -> String {
        if let folder = try await items(mark: Self.folderMark).first {
            return folder.id
        }
        let root = if let root = try await items(mark: Self.rootMark).first {
            root.id
        } else {
            try await makeFolder(Self.rootName, in: nil, mark: Self.rootMark)
        }
        return try await makeFolder("UserDictionary", in: root, mark: Self.folderMark)
    }

    private func makeFolder(_ name: String, in parent: String?, mark: String) async throws -> String {
        let metadata = Metadata(name: name, mimeType: Self.folderType, parents: parent.map { [$0] }, properties: [Self.property: mark])
        var request = URLRequest(url: GoogleDriveAuthorization.url("\(Self.api)/files", [("fields", "id")]))
        request.httpMethod = "POST"
        request.setValue("application/json; charset=UTF-8", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONEncoder().encode(metadata)
        return try decode(Item.self, from: await perform(request).0).id
    }

    /// 大きな辞書も送れるように、送り先を受け取ってから中身を送る。送り終えるまで、前の内容が残る
    private func send(_ data: Data, method: String, to base: String, metadata: Metadata) async throws -> Item {
        var start = URLRequest(url: GoogleDriveAuthorization.url(base, [("uploadType", "resumable"), ("fields", "id,trashed")]))
        start.httpMethod = method
        start.setValue("application/json; charset=UTF-8", forHTTPHeaderField: "Content-Type")
        start.setValue("application/json", forHTTPHeaderField: "X-Upload-Content-Type")
        start.setValue(String(data.count), forHTTPHeaderField: "X-Upload-Content-Length")
        start.httpBody = try JSONEncoder().encode(metadata)
        let (_, response) = try await perform(start)
        guard let location = response.value(forHTTPHeaderField: "Location").flatMap(URL.init(string:)),
              location.scheme == "https", location.host()?.hasSuffix(".googleapis.com") == true else {
            throw GoogleDriveAuthorization.Failure.invalidResponse
        }
        var request = URLRequest(url: location)
        request.httpMethod = "PUT"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = data
        return try decode(Item.self, from: await perform(request).0)
    }

    // MARK: 通信

    private func perform(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        for isRetry in [false, true] {
            var request = request
            request.setValue("Bearer \(try await validAccessToken())", forHTTPHeaderField: "Authorization")
            let (data, response) = try await transport(request)
            switch response.statusCode {
            case 200..<300:
                return (data, response)
            case 401 where !isRetry:
                accessToken = nil
            case 401:
                throw GoogleDriveAuthorization.Failure.signInRequired
            case 403:
                throw Self.failure(forForbidden: data)
            case 404:
                throw Failure.notFound
            default:
                throw GoogleDriveAuthorization.Failure.unavailable
            }
        }
        throw GoogleDriveAuthorization.Failure.signInRequired
    }

    private static func failure(forForbidden data: Data) -> any Error {
        struct Body: Decodable {
            struct Details: Decodable {
                struct Item: Decodable {
                    var reason: String?
                }
                var errors: [Item]?
            }
            var error: Details
        }
        let reasons = (try? JSONDecoder().decode(Body.self, from: data))?.error.errors?.compactMap(\.reason) ?? []
        return if reasons.contains("storageQuotaExceeded") {
            Failure.storageFull
        } else if reasons.contains("insufficientPermissions") {
            GoogleDriveAuthorization.Failure.signInRequired
        } else {
            GoogleDriveAuthorization.Failure.unavailable
        }
    }

    private func validAccessToken() async throws -> String {
        if let accessToken, accessToken.expiry > Date() {
            return accessToken.value
        }
        let response = try await GoogleDriveAuthorization.requestToken([
            ("grant_type", "refresh_token"),
            ("refresh_token", refreshToken),
        ], transport: transport)
        accessToken = (response.access_token, Date(timeIntervalSinceNow: response.expires_in - 60))
        return response.access_token
    }

    private func decode<T: Decodable>(_ type: T.Type, from data: Data) throws -> T {
        do {
            return try JSONDecoder().decode(type, from: data)
        } catch {
            throw GoogleDriveAuthorization.Failure.invalidResponse
        }
    }
}
