@testable import AzooKeyUtils
import Foundation
import Testing

struct DictionarySyncDriveTests {
    /// 通信の代わりに、決めた応答を返し、届いた要求を覚える
    private actor Server {
        typealias Reply = (status: Int, body: String, headers: [String: String])

        private(set) var requests: [URLRequest] = []
        private let reply: @Sendable (URLRequest, Int) -> Reply?

        init(_ reply: @escaping @Sendable (URLRequest, Int) -> Reply?) {
            self.reply = reply
        }

        func handle(_ request: URLRequest) -> (Data, HTTPURLResponse) {
            requests.append(request)
            let isToken = request.url?.path() == "/token"
            let answer = reply(request, requests.count) ?? (isToken ? (200, #"{"access_token":"access","expires_in":3600}"#, [:]) : (500, "", [:]))
            return (Data(answer.body.utf8), HTTPURLResponse(url: request.url!, statusCode: answer.status, httpVersion: nil, headerFields: answer.headers)!)
        }

        func summary() -> [String] {
            requests.filter { $0.url?.path() != "/token" }.map { "\($0.httpMethod ?? "") \($0.url?.path() ?? "")" }
        }
    }

    private func drive(_ server: Server) -> DictionarySyncDrive {
        .init(refreshToken: "refresh") { await server.handle($0) }
    }

    private static func query(_ request: URLRequest, _ name: String) -> String? {
        URLComponents(url: request.url!, resolvingAgainstBaseURL: false)?.queryItems?.first { $0.name == name }?.value
    }

    private static let session = ["Location": "https://www.googleapis.com/upload/session"]

    // MARK: ログイン

    @Test func signInAsksOnlyForFilesMadeByTheApp() throws {
        let attempt = GoogleDriveAuthorization.Attempt()
        let request = URLRequest(url: attempt.url)
        #expect(Self.query(request, "scope") == "https://www.googleapis.com/auth/drive.file")
        #expect(Self.query(request, "code_challenge_method") == "S256")
        #expect(Self.query(request, "code_challenge")?.count == 43)
        #expect(Self.query(request, "code_challenge") != attempt.verifier)
        #expect(Self.query(request, "redirect_uri") == "\(GoogleDriveAuthorization.callbackScheme):/oauth2redirect")
        #expect(GoogleDriveAuthorization.callbackScheme.hasPrefix("com.googleusercontent.apps."))
    }

    @Test func callbackIsExchangedForAStoredPermission() async throws {
        let server = Server { _, _ in
            (200, #"{"access_token":"a","expires_in":3600,"refresh_token":"r","scope":"https://www.googleapis.com/auth/drive.file"}"#, [:])
        }
        let attempt = GoogleDriveAuthorization.Attempt()
        let callback = try #require(URL(string: "\(GoogleDriveAuthorization.callbackScheme):/oauth2redirect?state=\(attempt.state)&code=4%2Fabc"))
        #expect(try await attempt.finish(callback: callback) { await server.handle($0) } == "r")
        let body = try #require(await server.requests.first?.httpBody.map { String(decoding: $0, as: UTF8.self) })
        #expect(body.contains("code=4%2Fabc"))
        #expect(body.contains("code_verifier=\(attempt.verifier)"))
    }

    @Test func callbackOfAnotherAttemptIsRejectedWithoutSending() async throws {
        let server = Server { _, _ in nil }
        let callback = try #require(URL(string: "\(GoogleDriveAuthorization.callbackScheme):/oauth2redirect?state=other&code=x"))
        await #expect(throws: GoogleDriveAuthorization.Failure.invalidResponse) {
            try await GoogleDriveAuthorization.Attempt().finish(callback: callback) { await server.handle($0) }
        }
        #expect(await server.requests.isEmpty)
    }

    @Test func refusedConsentIsNotAFailureToReport() async throws {
        let server = Server { _, _ in nil }
        let attempt = GoogleDriveAuthorization.Attempt()
        let callback = try #require(URL(string: "\(GoogleDriveAuthorization.callbackScheme):/oauth2redirect?state=\(attempt.state)&error=access_denied"))
        await #expect(throws: GoogleDriveAuthorization.Failure.denied) {
            try await attempt.finish(callback: callback) { await server.handle($0) }
        }
        #expect(await server.requests.isEmpty)
    }

    @Test func revokedPermissionAsksToSignInAgain() async {
        let server = Server { _, _ in (400, #"{"error":"invalid_grant"}"#, [:]) }
        await #expect(throws: GoogleDriveAuthorization.Failure.signInRequired) {
            try await drive(server).load()
        }
    }

    @Test func expiredAccessIsRenewedOnce() async throws {
        let server = Server { request, count in
            request.url?.path() == "/token" ? nil : count == 2 ? (401, "", [:]) : (200, #"{"files":[]}"#, [:])
        }
        #expect(try await drive(server).load().files.isEmpty)
        #expect(await server.requests.count == 4)
    }

    // MARK: 読む

    @Test func loadReadsEveryPageAndKeepsFilesWithTheSameName() async throws {
        let server = Server { request, _ in
            guard request.url?.path() == "/drive/v3/files" else {
                return request.url?.path() == "/token" ? nil : (200, "{}", [:])
            }
            return Self.query(request, "pageToken") == nil
                ? (200, #"{"nextPageToken":"p+2","files":[{"id":"new","name":"a.json","size":"2"},{"id":"memo","name":"memo.txt","size":"2"}]}"#, [:])
                : (200, #"{"files":[{"id":"old","name":"a.json","size":"2"},{"id":"b","name":"b.json","size":"2"}]}"#, [:])
        }
        let contents = try await drive(server).load()
        #expect(contents.files.map(\.name) == ["a.json", "a (old).json", "b.json"])
        #expect(contents.fileIDs == ["a.json": "new", "b.json": "b"])
        #expect(await server.requests.contains { $0.url?.query()?.contains("pageToken=p%2B2") == true })
    }

    @Test func unreadableFileIsNotTreatedAsMissing() async throws {
        let server = Server { request, _ in
            switch request.url?.path() {
            case "/drive/v3/files": (200, #"{"files":[{"id":"busy","name":"a.json"},{"id":"gone","name":"b.json"}]}"#, [:])
            case "/drive/v3/files/busy": (503, "", [:])
            case "/drive/v3/files/gone": (404, "", [:])
            default: nil
            }
        }
        let contents = try await drive(server).load()
        #expect(contents.files.map(\.name) == ["a.json"])
        guard case .unread = try #require(contents.files.first).content else {
            Issue.record("読めなかったファイルとして返していない")
            return
        }
    }

    // MARK: 書く

    @Test func publishRewritesTheKnownFile() async throws {
        let server = Server { request, _ in
            switch request.httpMethod {
            case "PATCH": (200, "", Self.session)
            case "PUT": (200, #"{"id":"mine","trashed":false}"#, [:])
            default: nil
            }
        }
        #expect(try await drive(server).publish(name: "a.json", data: Data("abc".utf8), fileID: "mine") == "mine")
        #expect(await server.summary() == ["PATCH /upload/drive/v3/files/mine", "PUT /upload/session", "GET /drive/v3/files"])
        let start = try #require(await server.requests.first { $0.httpMethod == "PATCH" }?.httpBody)
        #expect(String(decoding: start, as: UTF8.self) == #"{"name":"a.json"}"#)
        #expect(await server.requests.first { $0.httpMethod == "PUT" }?.httpBody == Data("abc".utf8))
    }

    /// Windows版のフォルダー方式が作る`KuzuKey`と重ならないようにする。変えられなくても、辞書は送れている
    @Test(arguments: [200, 503]) func publishRenamesOnlyTheFolderNamedByAnOlderVersion(status: Int) async throws {
        let server = Server { request, _ in
            switch (request.httpMethod, request.url?.path()) {
            case ("PATCH", "/upload/drive/v3/files/mine"): (200, "", Self.session)
            case ("PUT", _): (200, #"{"id":"mine"}"#, [:])
            case ("GET", _): (200, #"{"files":[{"id":"named","name":"辞書"},{"id":"old","name":"KuzuKey"}]}"#, [:])
            case ("PATCH", _): (status, "{}", [:])
            default: nil
            }
        }
        #expect(try await drive(server).publish(name: "a.json", data: Data(), fileID: "mine") == "mine")
        let renames = await server.requests.filter { $0.httpMethod == "PATCH" && $0.url?.path().hasPrefix("/drive/") == true }
        #expect(renames.map { $0.url?.path() } == ["/drive/v3/files/old"])
        #expect(renames.first?.httpBody.map { String(decoding: $0, as: UTF8.self) } == #"{"name":"KuzuKey Sync"}"#)
    }

    @Test(arguments: [true, false]) func publishRecreatesARemovedFile(isTrashed: Bool) async throws {
        let server = Server { request, count in
            switch (request.httpMethod, request.url?.path()) {
            case ("PATCH", _): isTrashed ? (200, "", Self.session) : (404, "", [:])
            case ("PUT", _): (200, isTrashed && count < 5 ? #"{"id":"mine","trashed":true}"# : #"{"id":"new"}"#, [:])
            case ("GET", "/drive/v3/files"): (200, #"{"files":[]}"#, [:])
            case ("POST", "/drive/v3/files"): (200, #"{"id":"folder"}"#, [:])
            case ("POST", "/upload/drive/v3/files"): (200, "", Self.session)
            default: nil
            }
        }
        #expect(try await drive(server).publish(name: "a.json", data: Data(), fileID: "mine") == "new")
        let start = try #require(await server.requests.last { $0.url?.path() == "/upload/drive/v3/files" }?.httpBody)
        let metadata = String(decoding: start, as: UTF8.self)
        #expect(metadata.contains("user-dictionary"))
        #expect(metadata.contains("folder"))
    }

    @Test func fullDriveIsReported() async {
        let server = Server { request, _ in
            request.httpMethod == "PATCH" ? (403, #"{"error":{"errors":[{"reason":"storageQuotaExceeded"}]}}"#, [:]) : nil
        }
        await #expect(throws: DictionarySyncDrive.Failure.storageFull) {
            _ = try await drive(server).publish(name: "a.json", data: Data(), fileID: "mine")
        }
    }

    /// 画面に「つながりませんでした」と出せる失敗にする
    @Test func unexpectedStatusIsReportedAsUnavailable() async {
        let server = Server { request, _ in
            request.url?.path() == "/token" ? nil : (400, "", [:])
        }
        await #expect(throws: GoogleDriveAuthorization.Failure.unavailable) {
            _ = try await drive(server).load()
        }
    }

    @Test func uploadIsNotSentOutsideGoogle() async {
        let server = Server { request, _ in
            request.httpMethod == "PATCH" ? (200, "", ["Location": "https://example.com/upload"]) : nil
        }
        await #expect(throws: GoogleDriveAuthorization.Failure.invalidResponse) {
            _ = try await drive(server).publish(name: "a.json", data: Data(), fileID: "mine")
        }
        #expect(await server.summary() == ["PATCH /upload/drive/v3/files/mine"])
    }
}
