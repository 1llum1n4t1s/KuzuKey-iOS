import Contacts
import Foundation
import SwiftUtils

/// 連絡先か iOS から受け取った、KuzuKey のユーザ辞書の外の単語
public struct ImportedWord: Codable, Hashable, Sendable {
    /// 同じ単語が複数あるときは、先のものを同期に使う
    public enum Kind: Int, Codable, Sendable {
        case surname, givenName, middleName, fullName, organization, systemDictionary
    }

    public var reading: String
    public var word: String
    public var kind: Kind

    public init(reading: String, word: String, kind: Kind) {
        self.reading = reading
        self.word = word
        self.kind = kind
    }

    /// 同期用のファイルでの品詞
    var partOfSpeech: String {
        switch kind {
        case .surname: "surname"
        case .givenName: "given-name"
        case .middleName, .fullName: "person"
        case .organization: "organization"
        case .systemDictionary: "proper-noun"
        }
    }
}

public enum ContactNames {
    /// ふりがなのある氏名と組織名。時間がかかるので、メイン以外で呼ぶ
    public static func load() throws -> Set<ImportedWord> {
        let keys = [
            CNContactFamilyNameKey,
            CNContactPhoneticFamilyNameKey,
            CNContactMiddleNameKey,
            CNContactPhoneticMiddleNameKey,
            CNContactGivenNameKey,
            CNContactPhoneticGivenNameKey,
            CNContactOrganizationNameKey,
            CNContactPhoneticOrganizationNameKey,
        ] as [NSString]
        var words: Set<ImportedWord> = []
        try CNContactStore().enumerateContacts(with: CNContactFetchRequest(keysToFetch: keys)) { contact, _ in
            words.formUnion(Self.words(of: contact))
        }
        return words
    }

    static func words(of contact: CNContact) -> Set<ImportedWord> {
        var words: Set<ImportedWord> = []
        func insert(_ word: String, _ reading: String, _ kind: ImportedWord.Kind) {
            if !word.isEmpty, !reading.isEmpty {
                words.insert(.init(reading: reading, word: word, kind: kind))
            }
        }
        insert(contact.organizationName, contact.phoneticOrganizationName, .organization)
        let names: [(word: String, reading: String, kind: ImportedWord.Kind)] = [
            (contact.familyName, contact.phoneticFamilyName, .surname),
            (contact.middleName, contact.phoneticMiddleName, .middleName),
            (contact.givenName, contact.phoneticGivenName, .givenName),
        ]
        for name in names {
            insert(name.word, name.reading, name.kind)
        }
        if names.allSatisfy({ $0.word.isEmpty == $0.reading.isEmpty }) {
            insert(names.map(\.word).joined(), names.map(\.reading).joined(), .fullName)
        }
        return words
    }
}

/// iOS の単語の一覧はキーボードだけが受け取れるので、本体のアプリが同期に使えるように App Group に置く
public enum SystemLexiconFile {
    private static var sharedURL: URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: SharedStore.appGroupKey)?
            .appendingPathComponent("system_lexicon.json", isDirectory: false)
    }

    /// iOS がまだ用意できていないときも一覧は空になるので、空のときは前の一覧を残す
    public static func save(_ words: Set<ImportedWord>) {
        save(words, to: sharedURL)
    }

    /// - Returns: キーボードがまだ書いていないか、読めないときは`nil`
    public static func load() -> [ImportedWord]? {
        load(from: sharedURL)
    }

    public static func remove() {
        if let sharedURL {
            try? FileManager.default.removeItem(at: sharedURL)
        }
    }

    static func save(_ words: Set<ImportedWord>, to url: URL?) {
        guard let url, !words.isEmpty, load(from: url).map(Set.init) != words else {
            return
        }
        try? JSONEncoder().encode(Array(words)).write(to: url, options: .atomic)
    }

    static func load(from url: URL?) -> [ImportedWord]? {
        url.flatMap { try? Data(contentsOf: $0) }.flatMap { try? JSONDecoder().decode([ImportedWord].self, from: $0) }
    }
}

/// 同期に流せる、KuzuKey のユーザ辞書の外の単語の出どころ
public enum DictionarySyncSource: String, CaseIterable, Sendable {
    case contacts, systemDictionary

    public enum Content: Sendable {
        /// 流さない。前に流した単語は、ほかの端末からも消す
        case off
        /// 今は読めない。前に流した単語はそのままにする
        case unavailable
        case words([ImportedWord])
    }

    /// 流した単語に付けるコメント。Windows 版の一覧に表示され、利用者が登録した単語との見分けにも使う
    var comment: String {
        switch self {
        case .contacts: "連絡先から同期"
        case .systemDictionary: "iOSのユーザ辞書から同期"
        }
    }

    static let comments = Set(allCases.map(\.comment))
}
