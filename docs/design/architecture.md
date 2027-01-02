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
| `AzooKeyCore/ZenzBackendBridge` | Zenzai のモデルの計算（`engine.c`）と、文字とトークンの変換に使う `ZenzBackend.framework` を C の関数の表で呼ぶ橋渡し |
| `AzooKeyCore/CustardKit` | キー配列のデータ形式 |
| `AzooKeyCore/SwiftUIUtils` | SwiftUI の共通部品 |
| `azooKeyTests/`、`MainAppUITests/`、`AzooKeyCore/Tests/` | テスト |

変換エンジンは外部パッケージ [AzooKeyKanaKanjiConverter](https://github.com/azooKey/AzooKeyKanaKanjiConverter) で、`Package.swift` で revision を固定し、`ZenzaiCPU` trait を使う。Zenzai のモデルは GitHub に置けない大きさなので、Cloudflare R2 から `Tools/zenz-model/fetch.sh` で取得する。絵文字の辞書（`EmojiDictionary/`）は、`Tools/emoji-dictionary` が Unicode・CLDR・Mozc のデータから作る。変換エンジンに付属する azooKey の絵文字辞書は使わず、`Keyboard` のビルドの最後に配布物から除く。キーボードで選べる書体（`KeyboardFonts/`）は、`Tools/keyboard-fonts` が公式の配布物から取り出したもので、キーボード拡張にだけ入れる。本体アプリは、見本を描くときに拡張の中のファイルを読む。

## データの流れ

- 本体アプリとキーボードは別のプロセスで、App Group `group.com.kuzukey.app` の `UserDefaults` とコンテナを介して設定・着せ替え・辞書を共有する。
- 本体アプリは登録された単語と、付属の絵文字・顔文字の辞書から辞書ファイルを作ってコンテナに置き、キーボードがそれを読む。
- キーボードの操作は `KeyboardActionManager` から `InputManager` へ渡り、変換器の候補が画面に返る。
- 本体アプリは、ユーザ辞書の元のデータを Application Support の `user_dictionary.json` に置く。iOS は、約4MBを超える `UserDefaults` の値を、再起動の後に残さない。
- フルアクセスがないとキーボードは App Group へ書けない。キーボードの中で変えた設定と着せ替えの選択は、キーボード側の `UserDefaults` に控え、共有の値に重ねて読む（`LayeredSettings`）。そのあと本体アプリで同じ設定を変えたら本体アプリの値に従い、フルアクセスが許可されたら控えを共有の値へ移す。フルアクセスがオフの間、本体アプリは控えを読めないので、今の入力方法を断定せず、フリック用とローマ字用の設定を両方出す。
- キーボードから本体アプリは `kuzukey://` の URL で開く。

## 守る条件

- キーボードは外部と通信しない。アプリが自分で通信するのは、利用者が Google にログインして始めた、ユーザ辞書の同期だけである。フォルダーを使う同期では、送信はクラウドストレージのアプリが行う。通信や情報の扱いを変えるときは、先に [プライバシーポリシー](../privacy-policy.md) を直す。
- 利用者の入力や作成物を外部へ送る機能は `ExternalSubmission.isEnabled = false` で止めている。送信先が azooKey のものを指すため、有効にするには先に送信先と規約を KuzuKey のものに変える。
- iOS は表示しない `KeyboardViewController` も残すことがある。画面が溜まっても強制終了させず（標準のキーボードに戻るため）、高さの監視のように繰り返し動く処理は表示中だけ続ける。
- 変換はフルアクセスなしで動く状態を保つ。フルアクセスが要るのは、振動、コピーの履歴、連絡先を変換に使うこと、iOS のユーザ辞書の同期。

## 採用した判断

- **azooKey の名前を残す**: プロジェクト・ターゲット・モジュール・型の名前は変えない。本家の変更を取り込みやすくする代わりに、製品名とコード内の名前が食い違う。表示名と識別子は KuzuKey にしている。
- **利用者によるキー配列の編集を持たない**: カスタムタブとカスタマイズキーを削除した。タブバーで変えられるのは、用意したボタンの並べ替え、追加、削除だけにする（`TabBarPreference`）。自由度より、迷わず使えることを取る。CustardKit は組み込みの配列の記述に使い続ける。
- **誤変換は、変換器を改造せずに候補の並びと学習で直す**: 本家の変換器をそのまま使える代わりに、点数の付け方が原因の誤変換は直せない。詳細は [誤変換の直し方](conversion-correction.md)。
- **打ち間違えは、打った読みを残したまま候補を足して直す**: 日本語の入力で読みの一部が不自然なときに、隣のキーやフリックの向きを替えた読みを試し（`TypoCorrector`）、直した候補を2番目に置く。第1候補は変えない。キーの入力を待たせないよう、別の変換器と辞書だけの変換で後から探し、次の入力で打ち切る。学習した語とユーザ辞書の語は直す対象にしない。
- **Zenzai は、変換器を通さずにモデルで文を作る**: 辞書の語の組み合わせでは作れない文も出せる。詳細は [Zenzai の変換](zenzai-accuracy.md)。
- **ユーザ辞書の同期は、サーバーを持たない**: 利用者が選んだフォルダーか Google ドライブ（`drive.file`）のファイルを本体アプリが読み書きし、形式は Windows 版と共通にする。詳細は [ユーザ辞書の同期](dictionary-sync.md)。
- **キーの文字と間隔は設定で変えさせない**: 間隔は iOS 標準に合わせ、文字は iPhone では標準の大きさ、iPad ではキーの高さに合わせた大きさにする。打ち心地を標準のキーボードに合わせる代わりに、キーの文字サイズは設定で変えられない。
