//
//  AzooKeyUserDictionary.swift
//  MainApp
//
//  Created by ensan on 2020/12/05.
//  Copyright © 2020 ensan. All rights reserved.
//

import AzooKeyUtils
import Foundation
import struct KanaKanjiConverterModule.Candidate
import struct KanaKanjiConverterModule.DateTemplateLiteral
import struct KanaKanjiConverterModule.TemplateData
import KeyboardViews
import SwiftUI

import SwiftUIUtils
import SwiftUtils

@Observable
private final class UserDictManagerVariables: OpenUserDictionary {
    var items: [UserDictionaryData] = []
    /// 最後に保存できた一覧。保存すると番号が振り直されるので、保存した辞書から読み直すと、編集中の画面の番号と合わなくなる
    @ObservationIgnored private var savedItems: [UserDictionaryData] = []
    var mode: Mode = .list
    var selectedItem: EditableUserDictionaryData?
    var templates = TemplateData.load()

    enum Mode {
        case list, details
    }

    @ObservationIgnored private(set) var nextID = 0

    init() {
        self.reload()
    }

    func reload() {
        if let userDictionary = UserDictionary.get() {
            self.items = userDictionary.items
        }
        self.savedItems = self.items
        self.nextID = max(self.nextID, (self.items.map(\.id).max() ?? -1) + 1)
    }

    func replaceItems(_ items: [UserDictionaryData], nextID: Int) {
        self.items = items
        self.savedItems = items
        self.nextID = nextID
    }

    /// 編集の途中で同期した単語とも重ならないように、一度使った番号は使わない
    func makeID() -> Int {
        defer { self.nextID += 1 }
        return self.nextID
    }

    enum SaveResult {
        case saved
        /// 保存したが、変換候補には反映できなかった
        case notReflected
        /// 保存できず、一覧を元に戻した
        case failed
    }

    @discardableResult
    @MainActor func save() -> SaveResult {
        TemplateData.save(templates)

        guard DictionarySyncManager.shared.recordEdit(to: self.items) else {
            self.items = self.savedItems
            return .failed
        }
        self.savedItems = self.items
        let userDictionary = UserDictionary(items: self.items)
        userDictionary.save()

        return AdditionalDictManager().userDictUpdate() ? .saved : .notReflected
    }
}

struct AzooKeyUserDictionaryView: View {
    @State private var variables = UserDictManagerVariables()
    @Environment(RequestReviewManager.self) private var reviewPrompt

    var body: some View {
        UserDictionaryDataListView(variables: variables)
            .onAppear {
                let sync = DictionarySyncManager.shared
                if let open = sync.openDictionary as? UserDictManagerVariables {
                    // ほかのタブでも開いているときは、同じ一覧を使う。別々に持つと、片方の保存でもう片方の変更が消える
                    variables = open
                } else {
                    // 画面を作ってから開くまでに、同期で変わっていることがある
                    variables.reload()
                    sync.openDictionary = variables
                }
                sync.sync()
            }
            .onDisappear {
                reviewPrompt.shouldTryRequestReview = true
            }
    }
}

@MainActor
private struct UserDictionaryDataListView: View {
    private let exceptionKey = "その他"

    private let variables: UserDictManagerVariables
    @State private var editMode = EditMode.inactive
    @State private var addsFirstWord = false
    @State private var isUpdateFailed = false
    @State private var isSaveFailed = false

    init(variables: UserDictManagerVariables) {
        self.variables = variables
    }

    private var newWordEditor: UserDictionaryDataEditor {
        UserDictionaryDataEditor(
            UserDictionaryData.emptyData(id: variables.makeID()),
            variables: variables
        )
    }

    var body: some View {
        Form {
            Section {
                Text("変換候補に単語を追加することができます。iOSの標準のユーザ辞書とは異なります。")
            }
            if variables.items.isEmpty {
                Section {
                    Text("登録した単語はまだありません")
                        .foregroundStyle(.secondary)
                    Button("追加する", systemImage: "plus") {
                        addsFirstWord = true
                    }
                }
            }
            let currentGroupedItems: [String: [UserDictionaryData]] = Dictionary(grouping: variables.items, by: {$0.ruby.first.map {String($0)} ?? exceptionKey}).mapValues {$0.sorted {$0.id < $1.id}}
            let keys = currentGroupedItems.keys
            let currentKeys: [String] = keys.contains(exceptionKey) ? [exceptionKey] + keys.filter {$0 != exceptionKey}.sorted() : keys.sorted()
            List {
                ForEach(currentKeys, id: \.self) {key in
                    Section(header: Text(key)) {
                        ForEach(currentGroupedItems[key]!) {data in
                            NavigationLink {
                                UserDictionaryDataEditor(data, variables: variables)
                            } label: {
                                LabeledContent {
                                    Text(data.ruby)
                                } label: {
                                    if data.isTemplateMode, let lit = data.formatLiteral, !lit.isEmpty {
                                        Text(Candidate.parseTemplate(lit))
                                            .monospacedDigit()
                                    } else {
                                        Text(data.word)
                                    }
                                }
                            }
                            .contextMenu {
                                Button(role: .destructive) {
                                    variables.items.removeAll(where: {$0.id == data.id})
                                    save()
                                } label: {
                                    Label("削除", systemImage: "trash")
                                }
                            }
                        }
                        .onDelete(perform: self.delete(section: key))
                    }.environment(\.editMode, $editMode)
                }
            }
            #if DEBUG
            Section("デバッグ") {
                Button("マイグレーション状態をリセット") {
                    UserDictionaryMigrationRunner.resetFlagForDebug()
                }
                .foregroundStyle(.red)
            }
            #endif
        }
        .onAppear {
            variables.templates = TemplateData.load()
        }
        .navigationDestination(isPresented: $addsFirstWord) {
            newWordEditor
        }
        .dictionaryUpdateFailureAlert(isPresented: $isUpdateFailed)
        .dictionarySaveFailureAlert(isPresented: $isSaveFailed)
        .navigationTitle(Text("ユーザ辞書"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                NavigationLink {
                    newWordEditor
                } label: {
                    Label("追加する", systemImage: "plus")
                }
                .labelStyle(.iconOnly)
            }
        }
    }

    private func delete(section: String) -> (IndexSet) -> Void {
        {(offsets: IndexSet) in
            let indices: [Int]
            if section == exceptionKey {
                indices = variables.items.indices.filter {variables.items[$0].ruby.first == nil}
            } else {
                indices = variables.items.indices.filter {variables.items[$0].ruby.hasPrefix(section)}
            }
            let sortedIndices = indices.sorted {
                variables.items[$0].id < variables.items[$1].id
            }
            variables.items.remove(atOffsets: IndexSet(offsets.map {sortedIndices[$0]}))
            save()
        }
    }

    private func save() {
        let result = variables.save()
        isUpdateFailed = result == .notReflected
        isSaveFailed = result == .failed
    }
}

@MainActor
private struct UserDictionaryDataEditor: CancelableEditor {
    // 一覧が作り直されても、編集中の内容を保つ
    @State private var item: EditableUserDictionaryData
    /// 編集を始めたときに、まだ登録されていなかったかどうか
    @State private var isNew: Bool
    /// 最後に保存した内容。変えていないのに書き戻すと、同期で届いた変更や削除を取り消してしまう
    @State private var savedData: UserDictionaryData
    /// この画面で、一覧に書いたかどうか
    @State private var hasSaved = false
    private let variables: UserDictManagerVariables
    @Environment(\.dismiss) private var dismiss
    // 日付・時刻変換用のテンプレート編集一時領域
    @State private var templateLiteralData: TemplateData

    // CancelableEditor Conformance
    typealias EditTarget = (UserDictionaryData, [TemplateData])
    @State fileprivate var base: EditTarget

    /// - note: ここで監視対象の値を読むと、呼び出し元の一覧が編集のたびに作り直されるので、値型で受け取る
    init(_ data: UserDictionaryData, variables: UserDictManagerVariables) {
        self.variables = variables
        let item = data.makeEditableData()
        self._item = State(initialValue: item)
        self._savedData = State(initialValue: item.makeStableData())
        self._isNew = State(initialValue: !variables.items.contains(where: {$0.id == data.id}))
        self._base = State(initialValue: (data, variables.templates))
        self._templateLiteralData = State(
            initialValue: TemplateData(template: data.formatLiteral ?? DateTemplateLiteral.example.export(), name: "")
        )
    }

    @State private var shareThisWord = false
    @State private var showConfirmationDialogue = false
    @State private var sending = false
    @State private var isCancelled = false
    @State private var isUpdateFailed = false
    @State private var isSaveFailed = false
    @FocusState private var focusOnWordField: Bool?

    @ViewBuilder
    private var wordField: some View {
        if item.data.isTemplateMode {
            TimelineView(.periodic(from: Date(), by: 0.5)) { _ in
                Text(self.previewString())
                    .monospacedDigit()
            }
        } else {
            TextField("単語", text: $item.data.word)
                .padding(.vertical, 2)
                .focused($focusOnWordField, equals: true)
                .submitLabel(.done)
        }
    }

    var body: some View {
        Form {
            if sending {
                HStack {
                    Text("申請中です")
                    ProgressView()
                }
            }
            Section(header: Text("読みと単語"), footer: Text("\(systemImage: "doc.on.clipboard")を長押しでペースト")) {
                HStack {
                    wordField
                    if !item.data.isTemplateMode {
                        Divider()
                        PasteLongPressButton($item.data.word)
                            .padding(.horizontal, 5)
                    }
                }
                HStack {
                    TextField("読み", text: $item.data.ruby)
                        .padding(.vertical, 2)
                        .submitLabel(.done)
                    Divider()
                    PasteLongPressButton($item.data.ruby)
                        .padding(.horizontal, 5)
                }
                if let error = item.error {
                    HStack {
                        Image(systemName: "exclamationmark.triangle")
                        Text(error.message)
                            .font(.caption)
                    }
                }
                if !item.data.isTemplateMode && (UserDictionaryMigrator.isUnsupportedLegacy(word: item.data.word) || UserDictionaryMigrator.isUnsupportedRandomWithAffixes(word: item.data.word, templates: variables.templates)) {
                    HStack {
                        Image(systemName: "exclamationmark.triangle")
                        Text("このテンプレートのサポートは廃止されました。エントリを削除してください。")
                            .font(.caption)
                    }
                }
            }
            Section(header: Text("詳細な設定")) {
                if item.neadVerbCheck() {
                    Toggle("「\(item.mizenkeiWord)(\(item.mizenkeiRuby))」と言える", isOn: $item.data.isVerb)
                        .disabled(item.data.isTemplateMode)
                }
                if !item.data.isTemplateMode {
                    Toggle("人・動物・会社などの名前である", isOn: $item.data.isPersonName)
                    Toggle("場所・建物などの名前である", isOn: $item.data.isPlaceName)
                }
                Toggle("時刻・ランダム変換", isOn: $item.data.isTemplateMode)
                    .onChange(of: item.data.isTemplateMode) { (_, value) in
                        if value, item.data.formatLiteral == nil {
                            item.data.formatLiteral = DateTemplateLiteral.example.export()
                            templateLiteralData = TemplateData(template: item.data.formatLiteral!, name: "")
                        }
                    }
            }
            if item.data.isTemplateMode {
                TemplateEditorView($templateLiteralData) { template in
                    // 取消のあとに届く終了時の保存で、戻した内容を上書きしない
                    guard !isCancelled else { return }
                    item.data.formatLiteral = TemplateLiteralStorage.export(template.literal)
                    templateLiteralData = template
                }
            }
            if ExternalSubmission.isEnabled,
               !item.data.isTemplateMode,
               self.base.0.shared != true || (self.base.0 != self.item.data) {
                Toggle(isOn: $shareThisWord) {
                    HStack {
                        Text("この単語をシェアする")
                        HelpAlertButton(title: "この単語をシェアする", explanation: "この単語を他のユーザにも共有することを申請します。\n個人情報を含む単語は申請しないでください。")
                    }
                }
                .toggleStyle(.switch)
            }
        }
        .sheet(isPresented: $showConfirmationDialogue) {
            UserDictionaryShareConfirmationView(
                saveWithShareAction: { note in
                    Task {
                        // わずかな時間待機する
                        self.sending = true
                        let data = self.item.makeStableData()
                        let success = await self.sendSharedWord(data: data, note: note)
                        self.item.data.shared = success
                        try await Task.sleep(nanoseconds: 1_000_000)
                        self.saveAndDismiss()
                        self.sending = false
                    }
                },
                saveWithoutShareAction: self.saveAndDismiss
            )
            .padding()
            .padding(.horizontal)
            .interactiveDismissDisabled()
            .presentationDetents([.medium, .large])
            .disabled(self.sending)
            .presentationBackground(.thinMaterial)
        }
        .navigationTitle(Text("ユーザ辞書を編集"))
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden(true)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                EditCancelButton(confirmationRequired: false, action: cancel)
            }
            ToolbarItem(placement: .confirmationAction) {
                EditConfirmButton(.done) {
                    if item.error == nil {
                        if self.shareThisWord {
                            self.showConfirmationDialogue = true
                        } else {
                            self.saveAndDismiss()
                        }
                    }
                }
            }
        }
        .dictionaryUpdateFailureAlert(isPresented: $isUpdateFailed) {
            dismiss()
        }
        .dictionarySaveFailureAlert(isPresented: $isSaveFailed)
        .onDisappear {
            self.save()
        }
        .onEnterBackground { _ in
            self.save()
        }
    }

    private func previewString() -> String {
        if let literal = item.data.formatLiteral, !literal.isEmpty {
            return Candidate.parseTemplate(literal)
        }
        return item.data.word
    }

    private func saveAndDismiss() {
        // 失敗の案内は、閉じる前のこの画面で出す
        switch self.save() {
        case .saved:
            dismiss()
            MainAppFeedback.success()
        case .notReflected:
            isUpdateFailed = true
        case .failed:
            isSaveFailed = true
        }
    }

    fileprivate func cancel() {
        isCancelled = true
        item.reset(from: base.0)
        variables.templates = base.1
        // アプリが背面へ回ったときに保存した、書きかけの内容を取り消す
        if hasSaved, let index = variables.items.firstIndex(where: {$0.id == self.item.id}) {
            if self.isNew {
                variables.items.remove(at: index)
            } else {
                variables.items[index] = base.0
            }
            switch variables.save() {
            case .saved:
                break
            case .notReflected:
                isUpdateFailed = true
                return
            case .failed:
                isCancelled = false
                isSaveFailed = true
                return
            }
        }
        dismiss()
    }

    @MainActor
    @discardableResult
    private func save() -> UserDictManagerVariables.SaveResult {
        let data = item.makeStableData()
        guard !isCancelled, item.error == nil, data != savedData else {
            return .saved
        }
        if let itemIndex = variables.items.firstIndex(where: {$0.id == data.id}) {
            variables.items[itemIndex] = data
        } else {
            variables.items.append(data)
        }
        let result = variables.save()
        if result != .failed {
            hasSaved = true
            savedData = data
        }
        return result
    }

    private func sendSharedWord(data: UserDictionaryData, note: String) async -> Bool {
        var options: [SharedStore.ShareThisWordOptions] = []
        if data.isPersonName {
            options.append(.人・動物・会社などの名前)
        }
        if data.isPlaceName {
            options.append(.場所・建物などの名前)
        }
        if data.isVerb {
            options.append(.五段活用)
        }

        return await SharedStore.sendSharedWord(word: data.word, ruby: data.ruby, note: note, options: options)
    }
}

private struct UserDictionaryShareConfirmationView: View {
    var saveWithShareAction: (String) -> Void
    var saveWithoutShareAction: () -> Void

    @State private var note: String = ""
    var body: some View {
        VStack {
            Label("単語をシェアします", systemImage: "exclamationmark.triangle")
                .font(.title2)
                .bold()
                .padding(.bottom)
            Text("シェアすると、不特定多数のユーザがこの単語を閲覧できます。個人情報を含む単語を絶対にシェアしないでください。")
                .font(.callout)
                .lineLimit(nil)
            TextField("備考", text: $note, axis: .vertical)
                .textFieldStyle(.roundedBorder)
                .padding(.vertical)

            Button("シェアせずに保存", role: .cancel) {
                self.saveWithoutShareAction()
            }
            .foregroundStyle(.white)
            .font(.headline)
            .fontWeight(.regular)
            .buttonStyle(LargeButtonStyle(backgroundStyle: .blue.secondary))
            Button("シェアして保存") {
                self.saveWithShareAction(note)
            }
            .foregroundStyle(.white)
            .font(.headline)
            .buttonStyle(LargeButtonStyle(backgroundColor: .blue))
        }
    }
}
