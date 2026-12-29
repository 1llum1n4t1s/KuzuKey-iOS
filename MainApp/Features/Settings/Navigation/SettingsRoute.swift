import SwiftUI

enum SettingsRoute: Hashable {
    case category(SettingsCategory)
    case zenzai
    case keyboardFont
    case userDictionary
    case dictionarySync
    case additionalDictionary
    case pastePermission
    case contact
    case updateHistory
    case licenses

    @MainActor @ViewBuilder var destination: some View {
        switch self {
        case let .category(category):
            SettingsCategoryView(category: category)
        case .zenzai:
            ZenzaiSettingView()
        case .keyboardFont:
            KeyboardFontSettingView()
        case .userDictionary:
            AzooKeyUserDictionaryView()
        case .dictionarySync:
            DictionarySyncView()
        case .additionalDictionary:
            AdditionalDictManageView()
        case .pastePermission:
            PasteFromOtherAppsPermissionTipsView()
        case .contact:
            ContactView()
        case .updateHistory:
            UpdateHistoryView()
        case .licenses:
            OpenSourceSoftwaresLicenseView()
        }
    }
}
