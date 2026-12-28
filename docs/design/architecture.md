# アーキテクチャ

## 目的

KuzuKey-iOS は、日本語キーボード拡張と、それを設定する本体アプリからなる。[azooKey](https://github.com/azooKey/azooKey) をもとにし、かな漢字変換（Zenzai を含む）は端末の中で動かす。

## 構成と責務

| 場所 | 責務 |
| --- | --- |
| `MainApp/` | 本体アプリ（SwiftUI）。キーボードの有効化の案内、着せ替え、設定、辞書の登録 |
| `Keyboard/` | キーボード拡張。入口は `KeyboardViewController`。`KeyboardActionManager` が操作を受け、`InputManager` が変換の状態を持つ |
| `AzooKeyCore/KeyboardViews` | キーボードの UI、タブ、組み込みのキー配列 |
| `AzooKeyCore/AzooKeyUtils` | 本体アプリとキーボードが共有する設定、着せ替え、App Group の扱い |
| `AzooKeyCore/KeyboardThemes` | 着せ替えのデータ形式 |
| `AzooKeyCore/KeyboardExtensionUtils` | キーボード拡張向けの補助処理 |
| `AzooKeyCore/CustardKit` | キー配列のデータ形式 |
| `AzooKeyCore/SwiftUIUtils` | SwiftUI の共通部品 |
| `azooKeyTests/`、`MainAppUITests/`、`AzooKeyCore/Tests/` | テスト |

変換エンジンは外部パッケージ [AzooKeyKanaKanjiConverter](https://github.com/azooKey/AzooKeyKanaKanjiConverter) で、`Package.swift` で revision を固定し、`ZenzaiCPU` trait を使う。Zenzai のモデルはサブモジュールから取り込む。絵文字の辞書（`EmojiDictionary/`）は、`Tools/emoji-dictionary` が Unicode・CLDR・Mozc のデータから作る。変換エンジンに付属する azooKey の絵文字辞書は使わず、`Keyboard` のビルドの最後に配布物から除く。

## データの流れ

- 本体アプリとキーボードは別のプロセスで、App Group `group.com.kuzukey.app` の `UserDefaults` とコンテナを介して設定・着せ替え・辞書を共有する。
- 本体アプリは登録された単語と、付属の絵文字・顔文字の辞書から辞書ファイルを作ってコンテナに置き、キーボードがそれを読む。
- キーボードの操作は `KeyboardActionManager` から `InputManager` へ渡り、変換器の候補が画面に返る。
- フルアクセスがないとキーボードは App Group へ書けない。キーボードの中で変えた設定と着せ替えの選択は、キーボード側の `UserDefaults` に控え、共有の値に重ねて読む（`LayeredSettings`）。そのあと本体アプリで同じ設定を変えたら本体アプリの値に従い、フルアクセスが許可されたら控えを共有の値へ移す。フルアクセスがオフの間、本体アプリは控えを読めないので、今の入力方法を断定せず、フリック用とローマ字用の設定を両方出す。
- キーボードから本体アプリは `kuzukey://` の URL で開く。

## 守る条件

- アプリもキーボードも外部と通信しない。通信や情報の扱いを変えるときは、先に [プライバシーポリシー](../privacy-policy.md) を直す。
- 利用者の入力や作成物を外部へ送る機能は `ExternalSubmission.isEnabled = false` で止めている。送信先が azooKey のものを指すため、有効にするには先に送信先と規約を KuzuKey のものに変える。
- 変換はフルアクセスなしで動く状態を保つ。フルアクセスが要るのは、振動、コピーの履歴、連絡先の利用。

## 採用した判断

- **azooKey の名前を残す**: プロジェクト・ターゲット・モジュール・型の名前は変えない。本家の変更を取り込みやすくする代わりに、製品名とコード内の名前が食い違う。表示名と識別子は KuzuKey にしている。
- **利用者によるキー配列の編集を持たない**: カスタムタブ、カスタマイズキー、タブバーの編集を削除し、タブバーは固定の項目にした。自由度より、迷わず使えることを取る。CustardKit は組み込みの配列の記述に使い続ける。
- **誤変換は、変換器を改造せずに候補の並びと学習で直す**: 1文節の読みで選び直した表記は `ChosenWordStore` に残し、読みの全体が同じときだけ先頭に出す。変換器は同じ表記の候補を1つにまとめるため、濁点や小書きを直した読みで並んだ候補も同じ表記とみなす（選び直しの記録は、打った読みの語が辞書にある1語に限る）。直された候補のうち、付属の辞書にもユーザ辞書にも無く、かなの並びが違う句は学習から忘れる。「〜にしよう」「〜としよう」は、予測や誤字の訂正が先に並んでも先頭に出す。ただし「に使用」のように続けて覚えた候補が上にあれば、利用者の選択に従う。どれも `InputManager` が変換の結果に当てる。本家の変換器をそのまま使えるようにする代わりに、点数の付け方が原因の誤変換は直せない。変換器は学習を表記だけで忘れるので、直した句と同じ表記を別の読みで覚えていれば、それも消える。選び直した読みでは、前後の文章に合わせた変換が先頭に出なくなる（元の先頭を選び直すと戻る）。
- **キーの文字と間隔は iOS 標準に固定する**: 打ち心地を標準のキーボードに合わせる代わりに、キーの文字サイズは設定で変えられない。
