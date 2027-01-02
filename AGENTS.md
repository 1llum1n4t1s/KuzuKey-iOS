# AGENTS.md

* [Conventional Commits](https://www.conventionalcommits.org/ja/v1.0.0/)を採用してください。
* Pull Requestは日本語で、第三者に分かるように記述してください。適切なタイトルをつけてください。

## リポジトリの前提

* azooKey をもとにした KuzuKey の iOS / iPadOS 版です。本家の変更を取り込むため、プロジェクト・ターゲット・モジュール・型の名前は azooKey のままにします。利用者に見える名前と識別子は KuzuKey にします。
* 構成を変える前に [docs/design/architecture.md](docs/design/architecture.md) を、画面を変える前に [DESIGN.md](DESIGN.md) と [PRODUCT.md](PRODUCT.md) を読んでください。
* `docs/design/`、`docs/app-store/`、規約・プライバシーポリシー（`docs/terms-of-service*.md`・`docs/privacy-policy*.md`）以外の `docs/` は本家から取り込んだ文書で、現在の KuzuKey と違うことがあります。コードを正としてください。
* App Store の掲載文、審査メモ、申告内容は [docs/app-store/listing.md](docs/app-store/listing.md) に置いています。掲載している機能や情報の扱いを変えるときは、ここも合わせて直します。
* 変換エンジン（AzooKeyKanaKanjiConverter）の revision を上げるときは、`ZenzBackendBridge` の関数の表の並びと `bridge.c` の版を `ZenzBackend.framework` に合わせます。版や大きさが違うと、エラーを出さずに変換が変換器の Zenzai に戻るためです。
* `ExternalSubmission.isEnabled` は `false` のままにします。送信先が azooKey のものを指すためです。
* 情報の扱い（通信、保存、権限）を変えるときは、プライバシーポリシーの日本語と英語も直します。
* 版を上げるときは、`project.pbxproj` の本体アプリとキーボード拡張の `MARKETING_VERSION`、`CHANGELOG.md`、アプリ内の更新履歴（`UpdateHistoryView`）をそろえます。更新履歴は手書きで、追記しないと利用者に新しい版の内容が出ないためです。
* 画面の文言を加えるときは、`Resources/Localizable.xcstrings` に英語訳も加えます。設定項目は分類・説明・検索の語を `SettingsItem` にそろえます。
* `EmojiDictionary/` は生成物なので手で直さず、[Tools/emoji-dictionary](Tools/emoji-dictionary/README.md) で作り直します。中身を変えたら `UserDictionaryUpdater.buildSource` の番号を上げます。上げないと、既存の利用者の変換用の辞書が作り直されません。
* `KeyboardFonts/` の書体は公式の配布物のままにし、変換や字の間引きをしません（書体の名前を使い続けられなくなるため）。版を上げるときは [Tools/keyboard-fonts](Tools/keyboard-fonts/README.md) を使います。

## 検証

* ビルドとテストには macOS の Xcode が要ります。他の OS では GitHub Actions の `Build on push` の結果で確認し、手元で未確認の点は報告します。
* テストは Swift Testing（`@Test`・`#expect`）で書きます。XCTest を使うのは UI テスト（`MainAppUITests`）だけです。設定や画面をテストどうしで共有するものは、`KeyboardSceneTests` か `KeyboardExtensionTests`（`.serialized`）の中に置きます。
* テストの型に置く補助の関数は `private` にするか値を返す形にします。それ以外の関数は CI の `Tools/check-test-attributes.swift` がテストとみなし、`@Test` が無いと失敗します（付け忘れたテストは実行されないまま成功するため）。
* PR と `main` への push の CI は、GitHub の環境（Xcode 27.3）で動かします。完了を待たずに次の作業へ進んで構いません。
* 結果を待って次の作業へ進む確認には、自前の Mac（M3MB14）を使います。エージェントの動作確認は、SSH で隔離した複製とシミュレータを作って行います。リリースの前は、`Build on push` を `main` で手動実行（workflow_dispatch）し、runner（ラベル `kuzukey-ios`）で iOS 27 のテストと、iOS 26 のキーボード拡張のテスト（`azooKeyTests`）を流します。そのため runner には iOS 26 のシミュレータのランタイムが要ります。iOS 27 の UI テストはこの手動の実行だけで、iOS 18 の UI テストは `main` への push の実行だけで動くので、両方の結果を確認します。公開リポジトリなので、Mac 側の開始時のスクリプトは `main` 以外と PR を断ります。
* iOS 18 の UI テストと Swift の CodeQL は、GitHub の Xcode 26.3 で動かします。長い関数やクロージャーは一方の版だけで型の推論に失敗することがあるので、式に型を書くか処理を別のプロパティや関数に分けます。`Binding` の `set:` にはメソッドを直接渡さず、クロージャーで包みます。直接渡すと Xcode 26.3 のコンパイラーが異常終了することがあります。
* 配列や画面の大きさに関わる回帰テスト、キーボード拡張のテスト（`azooKeyTests`）、UI テストは `main` への push か手動の実行でだけ実行されます。PR の成功だけでは確認できません。
* Swift の CodeQL は時間がかかるため、push では動かず、週1回の定期実行と手動の実行（`CodeQL` の workflow_dispatch）で確認します。文書だけの変更では `Build on push` は動きません。
* `Tools/run-simulator-tests.sh` などで時間制限をかけるコマンドの出力は、パイプで受けずにファイルへ書きます。子プロセスが出力を握ったままだと、時間切れの後もパイプの先が終わらないためです。
* `Build on push` のキャッシュのキーの `hashFiles` には、`**` を使わず対象のパスを直接書き、キャッシュの復元はシミュレータの起動より前に置きます。起動中はマシンが重く、対象を直接書いた `hashFiles` も120秒の制限を超えてテストの前に失敗するためです。Xcode 27 のシミュレータのテストでは、同じ理由でシミュレータの起動をビルドの後に置きます。`Package.swift` や `Package.resolved` を追加・移動したら、キーのパスも直します。
