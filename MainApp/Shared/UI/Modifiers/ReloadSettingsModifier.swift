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
    /// 表示したときと、アプリが前面に戻ったときに呼ぶ。キーボードの中で変えられる設定に使う。
    func onReloadSettings(perform reload: @escaping () -> Void) -> some View {
        modifier(ReloadSettingsModifier(reload: reload))
    }
}
