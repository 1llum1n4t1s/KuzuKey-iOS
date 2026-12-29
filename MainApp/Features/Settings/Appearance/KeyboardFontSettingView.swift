import AzooKeyUtils
import KeyboardViews
import SwiftUI

extension KeyboardFont {
    /// 書体の名前。固有の名前は訳さない。
    var label: Text {
        name.map { Text(verbatim: $0) } ?? Text("iOS標準")
    }

    var explanation: LocalizedStringResource {
        switch self {
        case .system: "iOSのキーボードと同じ文字です。"
        case .ibmPlexSansJP: "読みやすく、現代的な印象の文字です。"
        case .notoSansJP: "癖がなく、どの大きさでも整って見えます。"
        case .mPlus2: "やや幅が広く、すっきりした丸みのある文字です。"
        case .mPlusRounded1c: "線の端が丸い、柔らかな丸ゴシックです。"
        case .murecho: "直線的で、すっきりした文字です。"
        case .zenKakuGothicNew: "伝統的なゴシック体を、今風に整えた文字です。"
        case .lineSeedJP: "丸みがあり、親しみやすい文字です。"
        case .udevGothicJPDOC: "濁点と半濁点を見分けやすい文字です。"
        case .plemolJP: "IBM Plex Sans JPの仲間で、英数字の形がはっきりしています。"
        case .moralerspaceNeonJPDOC: "プログラミング用の英数字を組み合わせた文字です。"
        }
    }
}

/// 設定の一覧に出す行。今の書体を、選ぶ画面を開く前に見せる。
@MainActor
struct KeyboardFontSettingItemView: View {
    @State private var setting = SettingUpdater<KeyboardFontSetting>()

    var body: some View {
        NavigationLink(value: SettingsRoute.keyboardFont) {
            LabeledContent {
                setting.value.label
            } label: {
                SettingLabel(title: KeyboardFontSetting.title, explanation: KeyboardFontSetting.explanation)
            }
        }
        .accessibilityIdentifier("settings-keyboard-font")
        .onAppear {
            setting.reload()
        }
    }
}

/// キーボードの書体を選ぶ画面
@MainActor
struct KeyboardFontSettingView: View {
    @State private var setting = SettingUpdater<KeyboardFontSetting>()
    @ScaledMetric(relativeTo: .title3) private var sampleSize: CGFloat = 20

    private static let proportionalFonts = KeyboardFont.allCases.filter { !$0.isMonospaced }
    private static let monospacedFonts = KeyboardFont.allCases.filter(\.isMonospaced)

    var body: some View {
        Form {
            Section {
                KeyboardPreview(sizing: .fitToExtension)
                    .allowsHitTesting(false)
                    .disabled(true)
                    .accessibilityHidden(true)
                    .listRowInsets(EdgeInsets())
            } footer: {
                Text("文字の太さは、選んでいる着せ替えに合わせます。")
            }
            section("フォント", fonts: Self.proportionalFonts)
            section("等幅フォント", fonts: Self.monospacedFonts)
        }
        .navigationTitle(Text(KeyboardFontSetting.title))
        .navigationBarTitleDisplayMode(.inline)
        .onReloadSettings {
            setting.reload()
        }
    }

    private func section(_ title: LocalizedStringResource, fonts: [KeyboardFont]) -> some View {
        Section {
            ForEach(fonts) { font in
                row(font)
            }
        } header: {
            Text(title)
        }
    }

    private func row(_ font: KeyboardFont) -> some View {
        let isSelected: Bool = setting.value == font
        return Button {
            setting.value = font
        } label: {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    font.label
                    Text(verbatim: "あア永 Aa123")
                        .keyboardFont(font.textFont(size: sampleSize))
                        .accessibilityHidden(true)
                    Text(font.explanation)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
                Image(systemName: "checkmark")
                    .fontWeight(.semibold)
                    .foregroundStyle(.tint)
                    .opacity(isSelected ? 1 : 0)
                    .accessibilityHidden(true)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier("keyboard-font-\(font.rawValue)")
    }
}
