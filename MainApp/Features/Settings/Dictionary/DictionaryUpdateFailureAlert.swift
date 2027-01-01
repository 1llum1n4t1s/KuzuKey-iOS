import SwiftUI

extension View {
    func dictionaryUpdateFailureAlert(isPresented: Binding<Bool>, onClose: @escaping () -> Void = {}) -> some View {
        alert("変換候補に反映できませんでした", isPresented: isPresented) {
            Button("OK", role: .cancel, action: onClose)
        } message: {
            Text("内容は保存しました。端末の空き容量を増やすと、次にアプリを起動したときに反映します。")
        }
    }

    func dictionarySaveFailureAlert(isPresented: Binding<Bool>) -> some View {
        alert("単語を保存できませんでした", isPresented: isPresented) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("端末の空き容量を確かめ、「ほかの端末との同期」の画面で同期してから、もう一度お試しください。")
        }
    }
}
