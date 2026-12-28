import SwiftUI

struct AppTabView: View {
    @Environment(AppRouter.self) private var router

    var body: some View {
        @Bindable var router = router
        TabView(selection: $router.selectedTab) {
            TipsHomeView()
                .tabItem {
                    Label("使い方", systemImage: "lightbulb.fill")
                }
                .tag(AppRouter.Tab.tips)
            ThemeHomeView()
                .tabItem {
                    Label("着せ替え", systemImage: "photo")
                }
                .tag(AppRouter.Tab.theme)
            SettingsCategoryTabView(category: .inputMethod)
                .tabItem {
                    Label("入力方法", systemImage: "keyboard.fill")
                }
                .tag(AppRouter.Tab.inputMethod)
            SettingsCategoryTabView(category: .dictionary)
                .tabItem {
                    Label("辞書", systemImage: "character.book.closed.fill")
                }
                .tag(AppRouter.Tab.dictionary)
            SettingsHomeView()
                .tabItem {
                    Label("設定", systemImage: "gearshape.fill")
                }
                .tag(AppRouter.Tab.settings)
        }
    }
}
