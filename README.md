# KuzuKey-iOS

KuzuKey の iOS / iPadOS 版の日本語キーボードアプリです。[azooKey](https://github.com/azooKey/azooKey) をもとに開発しています（開発準備中）。azooKey の公式のアプリではありません。

Windows 版は [KuzuKey](https://github.com/1llum1n4t1s/KuzuKey) です。

## ビルド

最新の Xcode と Apple Developer Account が必要です。サブモジュールを使っているので、`--recursive` を付けてクローンします（Zenzai のモデルの取得に Git LFS を使います）。

```
git clone https://github.com/1llum1n4t1s/KuzuKey-iOS --recursive
```

`azooKey.xcodeproj` を開き、スキーム `MainApp` を実行してください。

本家の変更を取り込みやすくするため、プロジェクト・ターゲット・モジュール・型の名前は azooKey のままにしています。

テストの方法は [docs/tests.md](docs/tests.md)、構成は [docs/overview.md](docs/overview.md) にあります。`docs` は本家から取り込んだ文書です。

## ライセンス

[MIT License](LICENSE) です。取り込み元と利用しているプロジェクトは [NOTICE.md](NOTICE.md) を参照してください。
