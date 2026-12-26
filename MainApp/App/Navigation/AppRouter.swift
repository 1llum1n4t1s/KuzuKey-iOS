import Foundation
import SwiftUI

@MainActor
final class AppRouter: ObservableObject {
    enum Tab: Hashable {
        case tips
        case theme
        case settings
    }

    @Published var selectedTab: Tab = .tips
    @Published var settingsPath: [SettingsRoute] = []

    func open(_ url: URL) {
        guard url.scheme?.lowercased() == "kuzukey" else {
            return
        }
        if url.host?.lowercased() == "settings", url.lastPathComponent.lowercased() == "zenzai" {
            selectedTab = .settings
            settingsPath = [.category(.conversion), .zenzai]
        } else if url.host?.lowercased() == "theme" {
            selectedTab = .theme
        }
    }
}
