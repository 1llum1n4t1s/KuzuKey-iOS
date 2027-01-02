import Foundation

public struct UserDictionaryFile {
    private static let legacyKey = "user_dict"

    private let url: URL
    private let userDefaults: UserDefaults

    init(directory: URL, userDefaults: UserDefaults) {
        self.url = directory.appendingPathComponent("user_dictionary.json", isDirectory: false)
        self.userDefaults = userDefaults
    }

    public static func standard() throws -> Self {
        try .init(
            directory: FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true),
            userDefaults: .standard
        )
    }

    public func load() throws -> Data? {
        do {
            return try Data(contentsOf: url)
        } catch CocoaError.fileReadNoSuchFile {
            guard let data = userDefaults.data(forKey: Self.legacyKey) else {
                return nil
            }
            try? save(data)
            return data
        }
    }

    public func save(_ data: Data) throws {
        try data.write(to: url, options: .atomic)
        userDefaults.removeObject(forKey: Self.legacyKey)
    }
}
