# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

リポジトリの前提、守ること、CI の使い分けは AGENTS.md が正本です。ここには、コマンドと、複数のファイルを読まないと分からない構造だけを書きます。

@AGENTS.md

## コマンド

macOS と Xcode が要ります。Zenzai のモデル（サブモジュールの Git LFS と、`Tools/zenz-model/fetch.sh` で取得する `kuzukey-zenz-gguf/`）は無くてもビルドできますが、Zenzai の変換は確かめられません。CI と同じ指定は `.github/workflows/build-on-push.yml` にあります。

```bash
# 本体アプリとキーボード拡張のビルド
xcodebuild build -project azooKey.xcodeproj -scheme MainApp -sdk iphoneos -configuration Release CODE_SIGNING_ALLOWED=NO

# AzooKeyCore のテスト（KeyboardViews・AzooKeyUtils・KeyboardExtensionUtils）
xcodebuild test -project azooKey.xcodeproj -scheme KeyboardLayoutTests \
  -destination 'platform=iOS Simulator,name=iPhone 18 Pro' -parallel-testing-enabled NO CODE_SIGNING_ALLOWED=NO

# キーボード拡張のテスト。App Group を使うので、仮の署名が要る
xcodebuild test -project azooKey.xcodeproj -scheme azooKeyTests \
  -destination 'platform=iOS Simulator,name=iPhone 18 Pro' -parallel-testing-enabled NO \
  CODE_SIGNING_ALLOWED=YES CODE_SIGN_IDENTITY=- DEVELOPMENT_TEAM=

# CustardKit のテスト（macOS で動く）
cd AzooKeyCore && xcodebuild test -scheme CustardKitTests -destination 'platform=macOS'

# @Test の付け忘れの検査
swift Tools/check-test-attributes.swift AzooKeyCore/Tests azooKeyTests
```

- UI テストはスキーム `AppUITests` で、署名の指定は `azooKeyTests` と同じです。
- 1つの型に絞るには `-only-testing:<ターゲット>/<型>` を足します。親の型に入れ子にしたテストは、親から書きます（例: `-only-testing:AzooKeyUtilsTests/KeyboardSceneTests/TabSwitchKeyTests`）。`KeyboardLayoutTests` はスキームの名前で、ターゲットは `KeyboardViewsTests`・`AzooKeyUtilsTests`・`KeyboardExtensionUtilsTests` です。
- スキームを替えて同じ DerivedData を使い回すと、パッケージのリンクに失敗することがあります。`-derivedDataPath` をスキームごとに分けます。
- SwiftLint（`.swiftlint.yml`）は Archive のときだけ動き、`CI=true` でなければソースを自動で直します。ふだんのビルドとテストでは動きません。
- シミュレータでの起動と撮影は、スキル `run-kuzukey-ios` を使います。

## 構造

全体の構成、App Group を介したデータの流れ、採用した判断は [docs/design/architecture.md](docs/design/architecture.md) にあります。キーボードのコードを追うときは、次のつながりを押さえてください。

- **UI と実装の分離**: `KeyboardViews` は設定・着せ替え・変換を直接は知りません。設定と着せ替えは型引数 `Extension: ApplicationSpecificKeyboardViewExtension` から受け取り、実体は `AzooKeyUtils` の `AzooKeyKeyboardViewExtension` です。
- **操作の流れ**: キーは `ActionType` の配列を返し、環境値 `userActionManager`（`UserActionManager`）に渡します。実体は `Keyboard/Display/KeyboardActionManager` で、変換は `InputManager`、入力欄への書き込みは `DisplayedTextManager` が受け持ちます。
- **画面の状態**: `VariableStates` が1つで持ち、環境値で配ります。タブの移動は `TabManager` を通します。
- **キー**: 組み込みの配列のキーは `UnifiedKeyModelProtocol` のモデル（`View/UnifiedKey/KeyModels`）で書き、タップ・フリック・長押し・2回押しは `UnifiedGenericKeyView` がまとめて判定します。パネルの下のキーなどは、別の `SimpleKeyView` です。
- **テストできない範囲**: `KeyboardViewController.swift` と `KeyboardActionManager*.swift` は `azooKeyTests` に入っていません。確かめたい判断は、`InputManager` かパッケージの型に置きます。
