import SwiftUI

private struct ReloadSettingsModifier: ViewModifier {
    @Environment(\.scenePhase) private var scenePhase
    let reload: () -> Void

    func body(content: Content) -> some View {
        content
            .onAppear(perform: reload)
            .onChange(of: scenePhase) {
                if scenePhase == .active {
                    reload()
                }
            }
    }
}

extension View {
    func onReloadSettings(perform reload: @escaping () -> Void) -> some View {
        modifier(ReloadSettingsModifier(reload: reload))
    }
}
