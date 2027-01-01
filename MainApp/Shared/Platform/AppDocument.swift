import Foundation

enum AppDocument: String {
    case privacyPolicy = "privacy-policy"
    case termsOfService = "terms-of-service"

    var url: URL {
        let language = Bundle.main.preferredLocalizations.first == "ja" ? "" : ".en"
        return URL(string: "https://github.com/1llum1n4t1s/KuzuKey-iOS/blob/main/docs/\(rawValue)\(language).md")!
    }
}
