import Foundation

enum SettingsRoute: Hashable {
    case category(SettingsCategory)
    case zenzai
    case userDictionary
    case dictionarySync
    case additionalDictionary
    case pastePermission
    case contact
    case updateHistory
    case licenses
}
