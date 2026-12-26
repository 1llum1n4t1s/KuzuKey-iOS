import SwiftUI
import func SwiftUtils.debug

@MainActor
struct SettingsCategoryView: View {
    @EnvironmentObject private var keyboardConfiguration: KeyboardConfigurationState

    let category: SettingsCategory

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
                    }
                }
            }
            #if DEBUG
            if category == .dictionary {
                HotfixDictionaryDebugSection()
            }
            #endif
        }
        .navigationTitle(Text(category.title))
        .navigationBarTitleDisplayMode(.inline)
    }
}

#if DEBUG
private struct HotfixDictionaryDebugSection: View {
    var body: some View {
        Section("デバッグ") {
            Button {
                Task {
                    do {
                        try await HotfixDictionaryV1.updateIfRequired(ignoreFrequency: true)
                    } catch {
                        debug("HotfixDictionaryDebugSection", error)
                    }
                }
            } label: {
                LabeledContent("ホットフィックス") {
                    Text(verbatim: HotfixDictionaryV1.cachedTag ?? "-")
                        .monospaced()
                }
            }
        }
    }
}
#endif
