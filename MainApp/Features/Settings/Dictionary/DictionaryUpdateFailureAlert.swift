import SwiftUI

extension View {
    /// 単語や設定は保存できたが、変換用の辞書を書き出せなかったときの案内
    func dictionaryUpdateFailureAlert(isPresented: Binding<Bool>, onClose: @escaping () -> Void = {}) -> some View {
        alert("変換候補に反映できませんでした", isPresented: isPresented) {
            Button("OK", role: .cancel, action: onClose)
        } message: {
            Text("内容は保存しました。端末の空き容量を増やすと、次にアプリを起動したときに反映します。")
        }
    }
}
