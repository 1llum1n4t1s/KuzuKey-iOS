import AzooKeyUtils
import KeyboardViews
import SwiftUI

@MainActor
struct SettingsHomeView: View {
    @Environment(AppRouter.self) private var router
    @Environment(KeyboardConfigurationState.self) private var keyboardConfiguration
    @State private var searchQuery = ""
    @State private var zenzaiEnabled = EnableZenzai.value

    private var trimmedQuery: String {
        searchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var body: some View {
        @Bindable var router = router
        NavigationStack(path: $router.settingsPath) {
            Form {
                if trimmedQuery.isEmpty {
                    KeyboardActivationSection()
                    Section {
                        ForEach(SettingsCategory.allCases) { category in
                            // 専用のタブがある分類は、ここには並べない
                            if let summary = category.summary {
                                NavigationLink(value: SettingsRoute.category(category)) {
                                    IconSummaryRow(title: category.title, summary: summary, systemImage: category.systemImage) {
                                        currentValue(of: category)
                                    }
                                }
                                .accessibilityIdentifier("settings-category-\(category.rawValue)")
                            }
                        }
                    }
                } else {
                    searchResults
                }
            }
            .overlay {
                if !trimmedQuery.isEmpty, results.isEmpty {
                    ContentUnavailableView.search(text: trimmedQuery)
                }
            }
            .navigationTitle("設定")
            .navigationBarTitleDisplayMode(.large)
            .searchable(text: $searchQuery, placement: .navigationBarDrawer(displayMode: .always), prompt: Text("設定を検索"))
            .navigationDestination(for: SettingsRoute.self) { $0.destination }
            .onChange(of: trimmedQuery.isEmpty) {
                // 検索結果の中で設定を変えたときに、分類の現在値へ反映する
                reloadCurrentValues()
            }
            .onReloadSettings(perform: reloadCurrentValues)
            .requestsReviewOnReturn()
        }
    }

    private func reloadCurrentValues() {
        // アプリの検索欄などで開いたキーボードの中で、入力方法を変えていることがある
        keyboardConfiguration.reloadLayouts()
        zenzaiEnabled = EnableZenzai.value
    }

    @ViewBuilder
    private func currentValue(of category: SettingsCategory) -> some View {
        // フルアクセスがオフの間は、キーボードの中で変えた値を読めない
        if category == .conversion, keyboardConfiguration.hasFullAccess {
            Text(zenzaiEnabled ? "Zenzai オン" : "Zenzai オフ")
        }
    }

    private var results: [(category: SettingsCategory, items: [SettingsItem])] {
        SettingsCategory.allCases.compactMap { category in
            let items = category.groups.flatMap { group in
                let headings = [category.title] + (group.title.map { [$0] } ?? [])
                return group.items.filter {
                    $0.isAvailable(in: keyboardConfiguration) && $0.matches(trimmedQuery, headings: headings)
                }
            }
            return items.isEmpty ? nil : (category, items)
        }
    }

    // 見つかった項目は、分類の画面へ移らずにその場で変えられる
    private var searchResults: some View {
        ForEach(results, id: \.category) { result in
            Section {
                ForEach(result.items) { item in
                    SettingsItemView(item: item)
                }
            } header: {
                Text(result.category.title)
            } footer: {
                if result.items.contains(where: \.isChangeableInKeyboard) {
                    HiddenKeyboardChangesNote()
                }
            }
        }
    }
}
