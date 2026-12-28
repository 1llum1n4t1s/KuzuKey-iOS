import AzooKeyUtils
import KeyboardViews
import StoreKit
import SwiftUI

@MainActor
struct SettingsHomeView: View {
    @Environment(\.requestReview) private var requestReview
    @Environment(AppRouter.self) private var router
    @Environment(KeyboardConfigurationState.self) private var keyboardConfiguration
    @Environment(RequestReviewManager.self) private var reviewPrompt
    @State private var searchQuery = ""
    @State private var zenzaiEnabled = EnableZenzai.value
    @State private var userDictionaryCount = UserDictionary.get()?.items.count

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
                            NavigationLink(value: SettingsRoute.category(category)) {
                                categoryLabel(category)
                            }
                            .accessibilityIdentifier("settings-category-\(category.rawValue)")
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
            .navigationDestination(for: SettingsRoute.self, destination: destination)
            .onChange(of: trimmedQuery.isEmpty) {
                // 検索結果の中で設定を変えたときに、分類の現在値へ反映する
                reloadCurrentValues()
            }
            .onReloadSettings(perform: reloadCurrentValues)
            .onAppear {
                if reviewPrompt.shouldTryRequestReview, reviewPrompt.shouldRequestReview() {
                    requestReview()
                }
            }
        }
    }

    private func reloadCurrentValues() {
        // アプリの検索欄などで開いたキーボードの中で、入力方法を変えていることがある
        keyboardConfiguration.reloadLayouts()
        zenzaiEnabled = EnableZenzai.value
        userDictionaryCount = UserDictionary.get()?.items.count
    }

    private func categoryLabel(_ category: SettingsCategory) -> some View {
        IconSummaryRow(title: category.title, summary: category.summary, systemImage: category.systemImage) {
            currentValue(of: category)
        }
    }

    @ViewBuilder
    private func currentValue(of category: SettingsCategory) -> some View {
        switch category {
        case .inputMethod:
            CurrentInputMethodLabel()
        case .conversion:
            // フルアクセスがオフの間は、キーボードの中で変えた値を読めない
            if keyboardConfiguration.hasFullAccess {
                Text(zenzaiEnabled ? "Zenzai オン" : "Zenzai オフ")
            }
        case .dictionary:
            if let userDictionaryCount {
                Text("\(userDictionaryCount)語")
            }
        case .appearance, .support:
            EmptyView()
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

    @ViewBuilder
    private func destination(for route: SettingsRoute) -> some View {
        switch route {
        case let .category(category):
            SettingsCategoryView(category: category)
        case .zenzai:
            ZenzaiSettingView()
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
