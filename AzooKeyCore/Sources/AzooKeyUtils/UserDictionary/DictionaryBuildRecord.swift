import Foundation

public enum DictionaryBuildRecord {
    private static let key = "user_dict_built_emoji_dictionary"

    public static func needsBuild(source: String, userDefaults: UserDefaults = .standard) -> Bool {
        userDefaults.string(forKey: key) != source
    }

    public static func build(source: String, userDefaults: UserDefaults = .standard, export: () throws -> Void) rethrows {
        userDefaults.removeObject(forKey: key)
        try export()
        userDefaults.set(source, forKey: key)
    }
}
