/// 利用者の入力や作成物を外部のサーバーへ送る機能（誤変換レポート・単語の提案・カスタムタブの共有リンク）の設定。
///
/// 取り込み元の azooKey の送信先を指しているので、無効にしている。
/// 有効にするときは、先に各機能の送信先と規約を KuzuKey のものに変える。
public enum ExternalSubmission {
    public static let isEnabled = false
}
