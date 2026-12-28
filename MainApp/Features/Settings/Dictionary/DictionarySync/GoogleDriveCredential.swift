import Foundation
import Security

/// Google ドライブを使う許可を、この端末のキーチェーンに置く。ほかの端末やバックアップには渡さない
enum GoogleDriveCredential {
    struct Failure: Error {}

    private static var query: [CFString: Any] {
        [
            kSecClass: kSecClassGenericPassword,
            kSecAttrService: "com.kuzukey.app.google-drive",
            kSecAttrAccount: "refresh-token",
        ]
    }

    /// - returns: 保存していなければ`nil`
    static func load() throws -> String? {
        var query = query
        query[kSecReturnData] = true
        var result: CFTypeRef?
        switch SecItemCopyMatching(query as CFDictionary, &result) {
        case errSecSuccess:
            return (result as? Data).map { String(decoding: $0, as: UTF8.self) }
        case errSecItemNotFound:
            return nil
        default:
            throw Failure()
        }
    }

    static func save(_ token: String) throws {
        let values: [CFString: Any] = [
            kSecValueData: Data(token.utf8),
            kSecAttrAccessible: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly,
        ]
        // 保存できなかったときに、前の許可まで失わないように、消さずに書き換える
        var status = SecItemUpdate(query as CFDictionary, values as CFDictionary)
        if status == errSecItemNotFound {
            status = SecItemAdd(query.merging(values) { $1 } as CFDictionary, nil)
        }
        guard status == errSecSuccess else {
            throw Failure()
        }
    }

    static func delete() {
        SecItemDelete(query as CFDictionary)
    }
}
