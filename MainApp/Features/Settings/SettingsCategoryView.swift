import SwiftUI

/// 1つの分類だけを開くタブ。
struct SettingsCategoryTabView: View {
    let category: SettingsCategory

    var body: some View {
        NavigationStack {
            SettingsCategoryView(category: category, titleDisplayMode: .large)
                .requestsReviewOnReturn()
                .navigationDestination(for: SettingsRoute.self) { $0.destination }
        }
    }
}

@MainActor
struct SettingsCategoryView: View {
    @Environment(KeyboardConfigurationState.self) private var keyboardConfiguration

    let category: SettingsCategory
    var titleDisplayMode = NavigationBarItem.TitleDisplayMode.inline

    /// キーボードの中で変えられる項目がある、最後の見出し。注記は画面に1つだけ出す
    private var lastChangeableGroupID: SettingsCategory.Group.ID? {
        category.groups.last { $0.items.contains(where: \.isChangeableInKeyboard) }?.id
    }

    var body: some View {
        Form {
            ForEach(category.groups) { group in
                let items = group.items.filter { $0.isAvailable(in: keyboardConfiguration) }
                // 表示する項目が1つもないときは見出しも出さない
                if !items.isEmpty {
                    Section {
                        ForEach(items) { item in
                            SettingsItemView(item: item)
                        }
                    } header: {
                        if let title = group.title {
                            Text(title)
                        }
                    } footer: {
                        if group.id == lastChangeableGroupID {
                            HiddenKeyboardChangesNote()
                        }
                    }
                }
            }
        }
        .navigationTitle(Text(category.title))
        .navigationBarTitleDisplayMode(titleDisplayMode)
    }
}
