import KeyboardViews
import SwiftUI

struct TipsHomeView: View {
    @Environment(KeyboardConfigurationState.self) private var keyboardConfiguration

    var body: some View {
        NavigationStack {
            Form {
                KeyboardActivationSection()
                ForEach(TipsArticle.groups) { group in
                    Section {
                        ForEach(group.articles.filter { $0.isAvailable(in: keyboardConfiguration) }) { article in
                            NavigationLink(value: article) {
                                row(for: article)
                            }
                            .accessibilityIdentifier("tips-article-\(article.rawValue)")
                        }
                    } header: {
                        Text(group.title)
                    }
                }
            }
            .navigationTitle("使い方")
            .navigationBarTitleDisplayMode(.large)
            .navigationDestination(for: TipsArticle.self, destination: destination)
            .onReloadSettings(perform: keyboardConfiguration.reloadLayouts)
        }
    }

    private func row(for article: TipsArticle) -> some View {
        IconSummaryRow(
            title: article.title,
            summary: article.summary(in: keyboardConfiguration),
            systemImage: article.systemImage
        ) {
            if article == .inputStyle {
                CurrentInputMethodLabel()
            }
        }
    }

    @ViewBuilder
    private func destination(for article: TipsArticle) -> some View {
        switch article {
        case .inputStyle: SelectInputStyleTipsView()
        case .fullAccess: FullAccessTipsView()
        case .cursor: CursorMoveTipsView()
        case .deleteSentence: SmoothDeleteTipsView()
        case .space: SpaceKeyTipsView()
        case .capsLock: CapsLockTipsView()
        case .emoji: EmojiKaomojiTipsView()
        case .passwordAutoFill: PasswordAutoFillTipsView()
        case .keyboardSize: OneHandedModeTipsView()
        case .largeText: KanjiLargeTextTipsView()
        case .zenzai: ZenzaiSettingView(title: article.title)
        case .dateTime: DateLiteralSettingTipsView()
        case .contacts: UseContactInfoSettingTipsView()
        case .keyboardNotShown: KeyboardBehaviorIssueAfterInstallTipsView()
        case .brokenInput: UseMarkedTextTipsView()
        case .pasteDialog: PasteFromOtherAppsPermissionTipsView()
        case .contact: ContactView(title: article.title)
        }
    }
}
