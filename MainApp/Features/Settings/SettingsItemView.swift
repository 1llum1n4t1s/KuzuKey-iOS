import AzooKeyUtils
import KeyboardViews
import SwiftUI

@MainActor
struct SettingsItemView: View {
    @Environment(AppRouter.self) private var router

    let item: SettingsItem

    var body: some View {
        switch item {
        case .japaneseLayout:
            LanguageLayoutSettingView(.japaneseKeyboardLayout, language: .japanese)
        case .englishLayout:
            LanguageLayoutSettingView(.englishKeyboardLayout, language: .english)
        case .flickOnly:
            BoolSettingView(.flickOnly)
        case .flickGuide:
            BoolSettingView(.showsFlickGuide)
        case .flickSensitivity:
            FlickSensitivitySettingView()
        case .qwertyNumberRow:
            BoolSettingView(.qwertyNumberRow)
        case .deleteKeyFlick:
            BoolSettingView(.deleteKeyFlick)
        case .flickPanels:
            FlickPanelsSettingView()
        case .slideCursorMode:
            BoolSettingView(.usesSlideCursorMode)
        case .flickPanelLamps:
            BoolSettingView(.showsFlickPanelLamps)
        case .flickNextCandidateKey:
            BoolSettingView(.useFlickNextCandidateKey)
        case .qwertyNextCandidateKey:
            QwertyInputBehaviorSettingView()
        case .liveConversion:
            BoolSettingView(.liveConversion)
        case .automaticCompletion:
            AutomaticCompletionSettingView()
        case .zenzai:
            ZenzaiSettingItemView()
            NavigationLink("Zenzaiについて", value: SettingsRoute.zenzai)
        case .englishCandidate:
            BoolSettingView(.englishCandidate)
        case .typographyLetter:
            BoolSettingView(.typographyLetter)
        case .learning:
            LearningTypeSettingView()
        case .learningReset:
            MemoryResetSettingItemView()
        case .userDictionary:
            NavigationLink(value: SettingsRoute.userDictionary) {
                SettingLabel(title: item.title, explanation: "よく使う単語や名前を登録します。")
            }
        case .dictionarySync:
            NavigationLink(value: SettingsRoute.dictionarySync) {
                SettingLabel(title: item.title, explanation: "Google ドライブか共有フォルダーを使って、ユーザ辞書をほかの端末とそろえます。")
            }
        case .osUserDictionary:
            BoolSettingView(.useOSUserDict)
        case .contactImport:
            ContactImportSettingView()
        case .additionalDictionary:
            NavigationLink(value: SettingsRoute.additionalDictionary) {
                SettingLabel(title: item.title, explanation: "変換候補に出す絵文字と顔文字を選びます。")
            }
        case .keyboardFont:
            KeyboardFontSettingItemView()
        case .resultFontSize:
            FontSizeSettingView(.resultViewFontSize, availableValueRange: 12 ... 24)
        case .keySound:
            BoolSettingView(.enableKeySound)
        case .keyHaptics:
            BoolSettingView(.enableKeyHaptics)
        case .oneHandedMode:
            BoolSettingView(.hideResetButtonInOneHandedMode)
        case .clipboardHistory:
            BoolSettingView(.enableClipboardHistoryManagerTab)
        case .pastePermission:
            NavigationLink(value: SettingsRoute.pastePermission) {
                Text(item.title)
            }
        case .tips:
            Button {
                router.selectedTab = .tips
            } label: {
                Label {
                    Text(item.title)
                } icon: {
                    Image(systemName: "lightbulb")
                }
            }
        case .contact:
            NavigationLink(value: SettingsRoute.contact) {
                SettingLabel(title: item.title, explanation: "不具合の報告、機能の要望、質問を送れます。")
            }
        case .contribution:
            ContributionSettingLinks()
        case .version:
            LabeledContent {
                Text(verbatim: SharedStore.currentAppVersion?.description ?? "-")
                    .textSelection(.enabled)
            } label: {
                Text(item.title)
            }
        case .updateHistory:
            NavigationLink(value: SettingsRoute.updateHistory) {
                Text(item.title)
            }
        case .urlScheme:
            LabeledContent {
                Text(verbatim: "kuzukey://")
                    .monospaced()
                    .textSelection(.enabled)
            } label: {
                Text(item.title)
            }
        case .privacyPolicy:
            FallbackLink("プライバシーポリシー", destination: AppDocument.privacyPolicy.url)
        case .termsOfService:
            FallbackLink("利用規約", destination: AppDocument.termsOfService.url)
        case .sourceCode:
            FallbackLink("GitHubでソースコードを見る", destination: URL(string: "https://github.com/1llum1n4t1s/KuzuKey-iOS")!)
        case .licenses:
            NavigationLink(value: SettingsRoute.licenses) {
                Text(item.title)
            }
        }
    }
}
