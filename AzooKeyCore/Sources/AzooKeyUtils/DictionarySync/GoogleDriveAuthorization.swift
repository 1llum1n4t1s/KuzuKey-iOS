import CryptoKit
import Foundation

/// Google ドライブを使う許可。KuzuKey が作ったファイルだけを読み書きできる範囲を求める
public enum GoogleDriveAuthorization {
    public enum Failure: Error {
        /// 許可が無いか、取り消された。もう一度ログインしてもらう
        case signInRequired
        /// 利用者が、許可の画面でやめた
        case denied
        case invalidResponse
        /// Google が一時的に応じられない
        case unavailable
    }

    public typealias Transport = @Sendable (URLRequest) async throws -> (Data, HTTPURLResponse)

    /// 公開してよい番号。アプリに埋め込む種類なので、秘密の値は無い
    static let clientID = "354658507380-c6p42q41dfhtjhqchej9080p68t9lu5g.apps.googleusercontent.com"
    public static let callbackScheme = clientID.split(separator: ".").reversed().joined(separator: ".")
    static let scope = "https://www.googleapis.com/auth/drive.file"

    static var redirectURI: String { "\(callbackScheme):/oauth2redirect" }

    /// 1回のログイン
    public struct Attempt: Sendable {
        let verifier: String
        let state: String

        public init() {
            verifier = Self.randomText()
            state = Self.randomText()
        }

        public var url: URL {
            let challenge = Data(SHA256.hash(data: Data(verifier.utf8))).base64URL
            return GoogleDriveAuthorization.url("https://accounts.google.com/o/oauth2/v2/auth", [
                ("client_id", clientID),
                ("redirect_uri", redirectURI),
                ("response_type", "code"),
                ("scope", scope),
                ("code_challenge", challenge),
                ("code_challenge_method", "S256"),
                ("state", state),
                // 端末ごとに使うアカウントを選べるようにする
                ("prompt", "select_account consent"),
            ])
        }

        /// ログインの画面から戻った結果を、保存する許可に換える
        public func finish(callback: URL, transport: Transport = GoogleDriveAuthorization.send) async throws -> String {
            let items = URLComponents(url: callback, resolvingAgainstBaseURL: false)?.queryItems ?? []
            func value(_ name: String) -> String? {
                items.first { $0.name == name }?.value
            }
            guard value("state") == state else {
                throw Failure.invalidResponse
            }
            guard let code = value("code") else {
                throw value("error") == "access_denied" ? Failure.denied : Failure.signInRequired
            }
            let response = try await requestToken([
                ("grant_type", "authorization_code"),
                ("code", code),
                ("code_verifier", verifier),
                ("redirect_uri", redirectURI),
            ], transport: transport)
            guard response.scope?.split(separator: " ").contains(Substring(scope)) == true else {
                throw Failure.signInRequired
            }
            guard let refreshToken = response.refresh_token else {
                throw Failure.invalidResponse
            }
            return refreshToken
        }

        private static func randomText() -> String {
            SymmetricKey(size: .bits256).withUnsafeBytes { Data($0) }.base64URL
        }
    }

    struct TokenResponse: Decodable {
        var access_token: String
        var expires_in: Double
        var refresh_token: String?
        var scope: String?
    }

    static func requestToken(_ parameters: [(String, String)], transport: Transport) async throws -> TokenResponse {
        var request = URLRequest(url: URL(string: "https://oauth2.googleapis.com/token")!)
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        request.httpBody = Data(query([("client_id", clientID)] + parameters).utf8)
        let (data, response) = try await transport(request)
        switch response.statusCode {
        case 200:
            guard let token = try? JSONDecoder().decode(TokenResponse.self, from: data) else {
                throw Failure.invalidResponse
            }
            return token
        case 400, 401:
            throw Failure.signInRequired
        default:
            throw Failure.unavailable
        }
    }

    static func url(_ base: String, _ parameters: [(String, String)]) -> URL {
        URL(string: "\(base)?\(query(parameters))")!
    }

    private static func query(_ parameters: [(String, String)]) -> String {
        let allowed = CharacterSet(charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~")
        return parameters.map { name, value in
            "\(name)=\(value.addingPercentEncoding(withAllowedCharacters: allowed) ?? "")"
        }.joined(separator: "&")
    }

    private static let session: URLSession = {
        // 単語と許可を、端末の一時ファイルに残さない
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = 30
        configuration.timeoutIntervalForResource = 120
        return URLSession(configuration: configuration)
    }()

    public static let send: Transport = { request in
        let (data, response) = try await session.data(for: request)
        guard let response = response as? HTTPURLResponse else {
            throw Failure.invalidResponse
        }
        return (data, response)
    }
}

private extension Data {
    var base64URL: String {
        base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }
}
