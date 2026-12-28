import Foundation

/// テストごとの一時フォルダー。テストの構造体と一緒に解放され、作ったフォルダーを消す。
final class TemporaryDirectories {
    private var urls: [URL] = []

    func make() throws -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        urls.append(url)
        return url
    }

    deinit {
        for url in urls {
            // 書き込めなくしたまま終わったテストのフォルダーも消せるようにする
            try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: url.path)
            try? FileManager.default.removeItem(at: url)
        }
    }
}
