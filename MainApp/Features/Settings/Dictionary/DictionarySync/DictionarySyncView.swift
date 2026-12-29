import AuthenticationServices
import AzooKeyUtils
import Contacts
import SwiftUI
import SwiftUIUtils
import UniformTypeIdentifiers

/// ユーザ辞書を、選んだフォルダーか Google ドライブを通してほかの端末とそろえる設定
@MainActor
struct DictionarySyncView: View {
    @State private var sync = DictionarySyncManager.shared
    @Environment(\.webAuthenticationSession) private var webAuthenticationSession
    @State private var isChoosingFolder = false
    @State private var isConfirmingStop = false
    @State private var unsharedCount = 0
    @State private var systemDictionary = SettingUpdater<SyncsSystemDictionary>()
    @State private var contacts = SettingUpdater<SyncsContacts>()
    @State private var contactAuthorization = CNContactStore.authorizationStatus(for: .contacts)
    /// キーボードがまだ iOS の単語を渡していない
    @State private var isWaitingForKeyboard = false
    @Environment(KeyboardConfigurationState.self) private var keyboardConfiguration
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        Form {
            if sync.isEnabled {
                statusSection
                sourceSection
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
                    Button("フォルダーを選んで同期を始める", systemImage: "folder") {
                        isChoosingFolder = true
                    }
                    problemLabel
                } footer: {
                    Text("ほかの iPhone、iPad、Windows 版でも、同じ Google アカウントかフォルダーを選んでください。単語は暗号化せずに保存します。")
                }
            }
        }
        .navigationTitle(Text(SettingsItem.dictionarySync.title))
        .navigationBarTitleDisplayMode(.inline)
        .fileImporter(isPresented: $isChoosingFolder, allowedContentTypes: [.folder]) { result in
            switch result {
            case let .success(url):
                sync.chooseFolder(url)
            case .failure:
                sync.folderSelectionFailed()
            }
        }
        .onAppear {
            reload()
            sync.sync()
        }
        .onChange(of: sync.isSyncing, reload)
        .onChange(of: scenePhase, reload)
        .onChange(of: sync.isEnabled, reload)
    }

    private var sourceSection: some View {
        Section {
            if keyboardConfiguration.hasFullAccess {
                Toggle(isOn: Binding(get: { systemDictionary.value }, set: { newValue in
                    systemDictionary.value = newValue
                    sync.sourceChanged(.systemDictionary, isOn: newValue)
                })) {
                    SettingLabel(title: SyncsSystemDictionary.title, explanation: SyncsSystemDictionary.explanation)
                }
                if isWaitingForKeyboard {
                    Label("KuzuKey のキーボードを開いてから、このアプリに戻ると同期します。", systemImage: "keyboard")
                        .font(.footnote)
                }
            } else {
                PermissionRequiredSettingView(
                    title: SyncsSystemDictionary.title,
                    explanation: SyncsSystemDictionary.explanation,
                    requirement: "使うには、「設定」アプリの「キーボード」でフルアクセスを許可してください。"
                )
            }
            if contactAuthorization == .denied || contactAuthorization == .restricted {
                PermissionRequiredSettingView(
                    title: SyncsContacts.title,
                    explanation: SyncsContacts.explanation,
                    requirement: contactAuthorization == .denied ? "使うには、「設定」アプリで連絡先へのアクセスを許可してください。" : "この端末では、連絡先の利用が制限されています。",
                    canOpenSettings: contactAuthorization == .denied
                )
            } else {
                Toggle(isOn: Binding(get: { contacts.value && contactAuthorization != .notDetermined }, set: { setSyncsContacts($0) })) { // メソッドを直接渡すと、Xcode 26.3 のコンパイラーが異常終了する
                    SettingLabel(title: SyncsContacts.title, explanation: SyncsContacts.explanation)
                }
            }
        } header: {
            Text("一緒に同期する単語")
        } footer: {
            Text("ほかの端末のユーザ辞書に加わり、オフにすると消えます。暗号化せずに保存します。")
        }
    }

    private func setSyncsContacts(_ newValue: Bool) {
        Task {
            if newValue, contactAuthorization == .notDetermined {
                _ = try? await CNContactStore().requestAccess(for: .contacts)
            }
            contacts.value = newValue && DictionarySyncManager.canReadContacts
            reload()
            sync.sourceChanged(.contacts, isOn: contacts.value)
        }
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
        Section {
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
            if unsharedCount > 0 {
                LabeledContent {
                    Text("\(unsharedCount)語")
                } label: {
                    SettingLabel(
                        title: "この端末だけで使う単語",
                        explanation: "時刻・ランダム変換の単語、読みに英字や数字を含む単語、長すぎる単語は同期しません。"
                    )
                }
            }
        } header: {
            Text("同期の状態")
        } footer: {
            Text("このアプリを開いたときと、単語を編集したときに同期します。")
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
        systemDictionary.reload()
        contacts.reload()
        contactAuthorization = CNContactStore.authorizationStatus(for: .contacts)
        let wasWaiting = isWaitingForKeyboard
        isWaitingForKeyboard = systemDictionary.value && SystemLexiconFile.load() == nil
        if wasWaiting, systemDictionary.value, !isWaitingForKeyboard {
            sync.sync(force: true)
        }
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
