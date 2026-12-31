---
name: run-kuzukey-ios
description: KuzuKey-iOS（azooKey をもとにした iOS の日本語キーボード）のビルド・起動・実行・動作確認・スクリーンショット・テストの手順。アプリやキーボードをシミュレータで起動する、画面を撮る、テストする、と頼まれたときに使う。
---

本体アプリとキーボード拡張を、`.claude/skills/run-kuzukey-ios/driver.sh` で専用の iOS シミュレータに入れて確かめる。macOS と Xcode、iOS 26 のシミュレータランタイムがある環境で、リポジトリ直下から実行する。

## 実行

```bash
bash .claude/skills/run-kuzukey-ios/driver.sh cleanup
bash .claude/skills/run-kuzukey-ios/driver.sh setup
bash .claude/skills/run-kuzukey-ios/driver.sh build
bash .claude/skills/run-kuzukey-ios/driver.sh onboard
```

画像は `${TMPDIR:-/tmp}/run-kuzukey-ios/`（`RUN_DIR` で変更可）。

- `1-before.png`: 「KuzuKey を追加する」の案内。
- `2-after.png`: キーボード追加後の「準備ができました」。下に KuzuKey のキーボードが「日本語の入力方法」を表示する（拡張が動いている印）。

起動し直しは `driver.sh launch`、撮影は `driver.sh shot <名前>`。終わったら `cleanup`（driver が作った端末だけを消す）。

## テスト

macOS 上で動くパッケージのテスト（1クラスに絞る例）。

```bash
cd AzooKeyCore && xcodebuild test -scheme CustardKitTests -destination "platform=macOS" -only-testing:CustardKitTests/ConstantsTest
```

iOS シミュレータのテスト（`azooKeyTests`、`KeyboardLayoutTests`、`AppUITests`）のコマンドは `.github/workflows/build-on-push.yml` にある。

## 落とし穴

- **タップはできない**（`simctl` に無い）。driver が確かめられるのは追加の案内が進むところまでで、アプリの各タブと文字入力は `AppUITests` か手で操作する。
- キーボードの追加は、端末の `AppleKeyboards` の先頭に `com.kuzukey.app.keyboard` を書いて再起動する。2番目に置くと「切り替える」の手順で止まる。
- `zenz-*-gguf` のサブモジュールと `kuzukey-zenz-gguf/` のモデル（`Tools/zenz-model/fetch.sh` で取得）が無くてもビルドできる（Zenzai の変換は確かめられない）。
- **`Install Failed: パッケージをインストールするには、認証が必要です`** が `xcrun` のたびに出る場合は、Xcode の初回設定が未完了。driver はそのまま通る。このとき端末を指定する `xcodebuild`（`CoreSimulator is out of date`）は失敗するので、ビルドは generic 宛てにしており、iOS シミュレータのテストは実行できない。
