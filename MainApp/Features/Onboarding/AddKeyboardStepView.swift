import SwiftUI

/// 「設定」アプリでキーボードを追加する手順。
struct AddKeyboardStepView: View {
    @Environment(OnboardingState.self) private var onboarding
    @State private var showsFullAccess = false

    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                HeaderLogoView()
                Text("KuzuKeyを追加する")
                    .font(.title.bold())
                    .multilineTextAlignment(.center)
                    .accessibilityAddTraits(.isHeader)
                AddKeyboardDemo()
                VStack(alignment: .leading, spacing: 4) {
                    TipsStep(1, "「設定」アプリで「キーボード」を押します。")
                    TipsStep(2, "「KuzuKey」をオンにします。")
                    TipsStep(3, "このアプリに戻ると、次へ進みます。")
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(24)
            .frame(maxWidth: MainAppDesign.imageMaximumWidth)
            .frame(maxWidth: .infinity)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            OnboardingFooter {
                Button("「設定」アプリで追加する") {
                    showsFullAccess = true
                }
                .primaryLargeButtonStyle()
                Button("あとで設定する") {
                    onboarding.dismiss()
                }
                .buttonStyle(SecondaryLargeButtonStyle())
                VStack(spacing: 0) {
                    Text("KuzuKeyを使うと、利用規約に同意したものとみなします。")
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                    HStack(spacing: 24) {
                        documentLink("利用規約", .termsOfService)
                        documentLink("プライバシーポリシー", .privacyPolicy)
                    }
                }
                .font(.footnote)
            }
        }
        .sheet(isPresented: $showsFullAccess) {
            FullAccessIntroductionView()
        }
    }

    private func documentLink(_ title: LocalizedStringKey, _ document: AppDocument) -> some View {
        Link(destination: document.url) {
            Text(title)
                .frame(minHeight: 44)
                .contentShape(Rectangle())
        }
    }
}

/// 「設定」アプリへ移る前に、フルアクセスをオンにするか決められるようにする。
private struct FullAccessIntroductionView: View {
    @Environment(OnboardingState.self) private var onboarding
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Text("フルアクセスについて")
                    .font(.title2.bold())
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                    .accessibilityAddTraits(.isHeader)
                VStack(spacing: 0) {
                    SettingsRowFigure(title: Text(verbatim: "KuzuKey"), accessory: .toggle(isOn: true))
                    Divider().padding(.leading, 16)
                    SettingsRowFigure(title: Text("フルアクセスを許可"), systemImage: "keyboard.fill", accessory: .toggle(isOn: true))
                }
                .background(Color(.secondarySystemGroupedBackground), in: .rect(cornerRadius: 12))
                .accessibilityHidden(true)
                Text("「フルアクセスを許可」もオンにすると、次の機能が使えます。")
                VStack(alignment: .leading, spacing: 12) {
                    Label("キーを押したときの振動", systemImage: "iphone.radiowaves.left.and.right")
                    Label("コピーの履歴", systemImage: "doc.badge.clock")
                    Label("連絡先の名前の変換", systemImage: "person.crop.circle")
                    Label("iOSのユーザ辞書の同期", systemImage: "arrow.triangle.2.circlepath")
                }
                Text("オフのままでも、文字の入力と変換はすべて使えます。あとからでも変えられます。")
                    .foregroundStyle(.secondary)
                Label {
                    Text("KuzuKeyは、入力した文字やコピーした内容を外部に送信しません。")
                        .fontWeight(.semibold)
                } icon: {
                    Image(systemName: "checkmark.shield.fill")
                        .foregroundStyle(.green)
                }
                .padding()
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color(.secondarySystemGroupedBackground), in: .rect(cornerRadius: 12))
            }
            .fixedSize(horizontal: false, vertical: true)
            .padding(24)
            .padding(.top, 8)
            .frame(maxWidth: MainAppDesign.imageMaximumWidth)
            .frame(maxWidth: .infinity)
        }
        .background(Color(.systemGroupedBackground))
        .safeAreaInset(edge: .bottom, spacing: 0) {
            OnboardingFooter {
                Button("「設定」アプリを開く") {
                    if let url = URL(string: UIApplication.openSettingsURLString) {
                        openURL(url)
                    }
                    dismiss()
                }
                .primaryLargeButtonStyle()
                Button("あとで設定する") {
                    onboarding.dismiss()
                }
                .buttonStyle(SecondaryLargeButtonStyle())
            }
        }
        .presentationDragIndicator(.visible)
    }
}
