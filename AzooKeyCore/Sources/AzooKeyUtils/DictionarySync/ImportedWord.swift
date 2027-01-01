import Contacts
import Foundation
import SwiftUtils

public struct ImportedWord: Codable, Hashable, Sendable {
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

public enum SystemLexiconFile {
    private static var sharedURL: URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: SharedStore.appGroupKey)?
            .appendingPathComponent("system_lexicon.json", isDirectory: false)
    }

    public static func save(_ words: Set<ImportedWord>) {
        save(words, to: sharedURL)
    }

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

public enum DictionarySyncSource: String, CaseIterable, Sendable {
    case contacts, systemDictionary

    public enum Content: Sendable {
        case off
        case unavailable
        case words([ImportedWord])
    }

    var comment: String {
        switch self {
        case .contacts: "連絡先から同期"
        case .systemDictionary: "iOSのユーザ辞書から同期"
        }
    }

    static let comments = Set(allCases.map(\.comment))
}
