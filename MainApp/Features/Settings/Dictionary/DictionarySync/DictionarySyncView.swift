import AuthenticationServices
import AzooKeyUtils
import SwiftUI
import UniformTypeIdentifiers

/// ユーザ辞書を、選んだフォルダーか Google ドライブを通してほかの端末とそろえる設定
@MainActor
struct DictionarySyncView: View {
    @State private var sync = DictionarySyncManager.shared
    @Environment(\.webAuthenticationSession) private var webAuthenticationSession
    @State private var isChoosingFolder = false
    @State private var isConfirmingStop = false
    @State private var unsharedCount = 0

    var body: some View {
        Form {
            Section {
                Text("同じ Google アカウントか、同じフォルダーを選んだ端末の間で、「KuzuKeyのユーザ辞書」の単語をそろえます。iPhone、iPad と、Windows 版の KuzuKey で使えます。")
            }
            if sync.isEnabled {
                statusSection
                Section {
                    if sync.driveAccount != nil {
                        driveButton("Google アカウントを変更")
                        Button("フォルダーでの同期に変える") {
                            isChoosingFolder = true
                        }
                    } else {
                        Button("フォルダーを変更") {
                            isChoosingFolder = true
                        }
                        driveButton("Google ドライブでの同期に変える")
                    }
                    Button("同期を止める", role: .destructive) {
                        isConfirmingStop = true
                    }
                    .confirmationDialog("同期を止めますか？", isPresented: $isConfirmingStop, titleVisibility: .visible) {
                        Button("同期を止める", role: .destructive) {
                            sync.stop()
                        }
                    } message: {
                        Text("この端末の単語と、同期用のファイルは残ります。")
                    }
                }
            } else {
                Section {
                    Button {
                        signIn()
                    } label: {
                        HStack {
                            Label("Google ドライブで同期を始める", systemImage: "person.crop.circle")
                            if sync.isSigningIn {
                                Spacer()
                                ProgressView()
                            }
                        }
                    }
                    .disabled(sync.isSigningIn)
                } footer: {
                    Text("Google にログインします。KuzuKey が読み書きするのは、自分で作った同期用のファイルだけです。ほかの端末でも、同じ Google アカウントを選びます。パソコンの Google ドライブのフォルダーを選んだ Windows 版とは、そろいません。")
                }
                Section {
                    Button("フォルダーを選んで同期を始める", systemImage: "folder") {
                        isChoosingFolder = true
                    }
                    problemLabel
                } footer: {
                    Text("iCloud Drive などの、ほかの端末と共有しているフォルダーを選びます。Windows 版では、「ほかの PC との同期」で同じフォルダーを選びます。選ぶ画面で灰色になるサービスは、フォルダーを選ぶ操作に対応していません。")
                }
            }
            Section("同期の内容") {
                Text("始めるときに、それぞれの端末の単語を合わせます。その後は、追加、変更、削除をほかの端末にも反映します。")
                Text("この端末では、KuzuKey のアプリを開いたときと、単語を編集したときに同期します。")
                Text("時刻・ランダム変換の単語、読みに英字や数字を含む単語、長すぎる単語は、この端末だけで使います。「言える」にした活用も、この端末だけの設定です。")
                if unsharedCount > 0 {
                    LabeledContent("この端末だけで使う単語") {
                        Text("\(unsharedCount)語")
                    }
                }
            }
            Section("同期用のファイルに保存する情報") {
                Text("単語と読みを、KuzuKey では暗号化せずに保存します。自分だけが使うアカウントやフォルダーを選んでください。保存したファイルの扱いは、選んだサービスに従います。")
            }
        }
        .navigationTitle(Text(SettingsItem.dictionarySync.title))
        .navigationBarTitleDisplayMode(.inline)
        .fileImporter(isPresented: $isChoosingFolder, allowedContentTypes: [.folder]) { result in
            if case let .success(url) = result {
                sync.chooseFolder(url)
            }
        }
        .onAppear {
            reload()
            sync.sync()
        }
        .onChange(of: sync.isSyncing, reload)
    }

    private func driveButton(_ title: LocalizedStringKey) -> some View {
        Button(title) {
            signIn()
        }
        .disabled(sync.isSigningIn)
    }

    private func signIn() {
        Task {
            await sync.signIn { url in
                try await webAuthenticationSession.authenticate(
                    using: url,
                    callback: .customScheme(GoogleDriveAuthorization.callbackScheme),
                    additionalHeaderFields: [:]
                )
            }
        }
    }

    private var statusSection: some View {
        Section("同期の状態") {
            if let account = sync.driveAccount {
                LabeledContent("Google ドライブ") {
                    if account.isEmpty {
                        Text("アカウントを確認できません")
                    } else {
                        Text(verbatim: account)
                    }
                }
            } else if let folderName = sync.folderName {
                LabeledContent("フォルダー") {
                    Text(verbatim: folderName)
                }
            }
            LabeledContent("最後の同期") {
                if let date = sync.lastSyncDate {
                    Text(date, format: .dateTime.year().month().day().hour().minute())
                } else {
                    Text("まだありません")
                }
            }
            if let deviceCount = sync.deviceCount {
                LabeledContent("見つかった端末") {
                    Text("この端末を含めて\(deviceCount)台")
                }
            }
            problemLabel
            if sync.problem == .signInRequired || (sync.problem == .signInFailure && sync.driveAccount != nil) {
                driveButton("Google にもう一度ログイン")
            }
            Button {
                sync.sync(force: true)
            } label: {
                HStack {
                    Text(sync.isSyncing ? "同期しています…" : "今すぐ同期")
                    if sync.isSyncing {
                        Spacer()
                        ProgressView()
                    }
                }
            }
            .disabled(sync.isSyncing)
        }
    }

    @ViewBuilder
    private var problemLabel: some View {
        if let problem = sync.problem {
            Label {
                Text(problem.message)
            } icon: {
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundStyle(.orange)
            }
            .accessibilityElement(children: .combine)
        }
    }

    private func reload() {
        unsharedCount = DictionarySyncRecord.unsharedCount(in: (UserDictionary.get()?.items ?? []).map(\.core))
    }
}

private extension DictionarySyncManager.Problem {
    var message: LocalizedStringResource {
        switch self {
        case .folderMissing:
            "フォルダーを開けません。クラウドストレージのアプリにサインインしているかを確かめるか、フォルダーを選び直してください。"
        case .unreadFile:
            "同期用のファイルを読めませんでした。通信の状態を確かめて、もう一度同期してください。"
        case .unwritableFolder:
            "フォルダーに書き込めませんでした。空き容量を確かめるか、別のフォルダーを選んでください。"
        case .unreadableDictionary:
            "この端末のユーザ辞書を読めないため、同期できません。"
        case .saveFailure:
            "同期の記録を保存できませんでした。端末の空き容量を確かめてください。"
        case .newerVersion:
            "新しい版の KuzuKey のデータがあり、読めません。KuzuKey を更新してください。"
        case .signInRequired:
            "Google ドライブを使う許可が切れました。もう一度ログインしてください。"
        case .signInFailure:
            "Google にログインできませんでした。通信の状態を確かめて、もう一度お試しください。"
        case .driveUnavailable:
            "Google ドライブにつながりませんでした。通信の状態を確かめて、もう一度同期してください。"
        case .driveFull:
            "Google ドライブの空き容量が足りません。空き容量を増やしてから、もう一度同期してください。"
        }
    }
}
