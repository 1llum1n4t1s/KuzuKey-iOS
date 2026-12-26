import AzooKeyUtils
import SwiftUI

struct MemoryResetSettingItemView: View {
    @State private var showConfirmation = false
    @State private var isRequested = false

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Button("学習のリセット", role: .destructive) {
                showConfirmation = true
            }
            if isRequested {
                Text("次にキーボードで文字を入力したときに消去します。")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .alert("学習履歴をリセットします。よろしいですか？", isPresented: $showConfirmation) {
            Button("キャンセル", role: .cancel) {}
            Button("リセットする", role: .destructive) {
                MemoryResetCondition.set(value: .need)
                isRequested = true
            }
        } message: {
            Text("この操作は取り消せません。")
        }
    }
}
