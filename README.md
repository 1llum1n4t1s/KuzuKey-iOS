# KuzuKey-iOS

KuzuKey の iOS / iPadOS 版の日本語キーボードアプリです。[azooKey](https://github.com/azooKey/azooKey) をもとに開発しています（開発準備中）。azooKey の公式のアプリではありません。

Windows 版は [KuzuKey](https://github.com/1llum1n4t1s/KuzuKey) です。

## 入手

まだ公開していません。使うにはソースからビルドします。対応は iOS / iPadOS 18 以上です。

## ビルド

最新の Xcode と Apple Developer Account が必要です。サブモジュールを使っているので、`--recursive` を付けてクローンします（Zenzai のモデルの取得に Git LFS を使います）。

```
git clone https://github.com/1llum1n4t1s/KuzuKey-iOS --recursive
```

`azooKey.xcodeproj` を開き、自分の開発チームで署名して、スキーム `MainApp` を実行してください。

## 使い方

1. KuzuKey アプリを開き、案内に従って iOS の「設定」でキーボードに KuzuKey を追加します。
2. 入力欄でキーボードの地球儀ボタンを長押しし、KuzuKey を選びます。初めて開いたときは、日本語と英語の入力方法を選びます。
3. 入力方法（フリック、ローマ字）や変換、着せ替えはアプリで変えます。着せ替えと主な設定は、キーボードのタブバーから開く設定パネルでも切り替えられます。
4. ユーザ辞書をほかの iPhone・iPad や Windows 版とそろえるには、アプリの「辞書」タブの「ほかの端末との同期」で、各端末から同じ Google アカウントにログインするか、同じ共有フォルダーを選びます。

変換は通信もフルアクセスもなしで動きます。振動、コピーの履歴、連絡先を変換に使うこと、iOS のユーザ辞書の同期にはフルアクセスが必要です。

## 開発

本家の変更を取り込みやすくするため、プロジェクト・ターゲット・モジュール・型の名前は azooKey のままにしています。

構成は [docs/design/architecture.md](docs/design/architecture.md)、テストの方法は [docs/tests.md](docs/tests.md) にあります。絵文字の辞書の作り方は [Tools/emoji-dictionary](Tools/emoji-dictionary/README.md) にあります。`docs` のうち `design`、`app-store`（App Store の掲載情報）、規約・プライバシーポリシー以外は、本家から取り込んだ文書です。

## 規約とプライバシー

- [利用規約](docs/terms-of-service.md)
- [プライバシーポリシー](docs/privacy-policy.md)

## ライセンス

[MIT License](LICENSE) です。取り込み元と利用しているプロジェクトは [NOTICE.md](NOTICE.md) を参照してください。
