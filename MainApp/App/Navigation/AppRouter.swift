import Foundation
import SwiftUI

@MainActor
@Observable
final class AppRouter {
    enum Tab: Hashable {
        case tips
        case theme
        case settings
    }

    var selectedTab: Tab = .tips
    var settingsPath: [SettingsRoute] = []

    func open(_ url: URL) {
        guard url.scheme?.lowercased() == "kuzukey" else {
            return
        }
        if url.host?.lowercased() == "settings", url.lastPathComponent.lowercased() == "zenzai" {
            selectedTab = .settings
            settingsPath = [.category(.conversion), .zenzai]
        } else if url.host?.lowercased() == "settings" {
            selectedTab = .settings
            settingsPath = []
        } else if url.host?.lowercased() == "theme" {
            selectedTab = .theme
        }
    }
}
