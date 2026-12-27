import Foundation

/// 変換用の辞書を、何から作ったかの記録。
public enum DictionaryBuildRecord {
    private static let key = "user_dict_built_emoji_dictionary"

    /// 辞書をまだ作っていないか、前の書き出しに失敗したか、元にするものが変わった場合に`true`
    public static func needsBuild(source: String, userDefaults: UserDefaults = .standard) -> Bool {
        userDefaults.string(forKey: key) != source
    }

    /// 書き出しの前に記録を消し、成功したときだけ書く。途中で失敗しても、次の起動で作り直せる。
    public static func build(source: String, userDefaults: UserDefaults = .standard, export: () throws -> Void) rethrows {
        userDefaults.removeObject(forKey: key)
        try export()
        userDefaults.set(source, forKey: key)
    }
}
