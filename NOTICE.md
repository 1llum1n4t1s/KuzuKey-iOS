# NOTICE

KuzuKey-iOS は、次のプロジェクトのソースコードを、履歴ごと取り込んで出発点にしています。

- [azooKey/azooKey](https://github.com/azooKey/azooKey)（MIT License, Copyright (c) 2020-2023 Keita Miwa (ensan).）
  - 取り込んだコミット: `e5c31f1ea17f5c01da19995b7828dc894fbadc29`
  - 条文は [LICENSE](LICENSE) にあります

KuzuKey-iOS は独立したプロジェクトで、azooKey の公式のアプリではありません。

利用しているおもなプロジェクト:

- [azooKey/AzooKeyKanaKanjiConverter](https://github.com/azooKey/AzooKeyKanaKanjiConverter)（MIT License, Copyright (c) 2023 Miwa / Ensan）: 変換エンジン
- [azooKey/CustardKit](https://github.com/azooKey/CustardKit): キー配列のデータ形式
- [Unicode の絵文字データ](https://unicode.org/Public/emoji/)と [CLDR](https://github.com/unicode-org/cldr)（[Unicode License v3](Tools/emoji-dictionary/LICENSE-unicode.txt)）、[Mozc](https://github.com/google/mozc) の絵文字データ（[BSD 3-Clause](Tools/emoji-dictionary/LICENSE-mozc.txt)）: `EmojiDictionary/` の元データ。作り方は [Tools/emoji-dictionary](Tools/emoji-dictionary/README.md)
- [Miwa-Keita/zenz-v3.2-xsmall-gguf](https://huggingface.co/Miwa-Keita/zenz-v3.2-xsmall-gguf)（[CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/)）: Zenzai の優先度「速さ」のモデル（サブモジュール）
- [Miwa-Keita/zenz-v3.2-small](https://huggingface.co/Miwa-Keita/zenz-v3.2-small) と [subdiox/genmai-90M](https://huggingface.co/subdiox/genmai-90M)（どちらも [CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/)）: 重みを半分ずつ混ぜて量子化したものを、Zenzai の優先度「標準」と「精度」のモデル（`kuzukey-zenz-gguf/`）に使っている。混ぜたモデルの条件も CC BY-SA 4.0。作り方は [Tools/zenz-model](Tools/zenz-model/README.md)
- IBM Plex Sans JP、Noto Sans JP、M PLUS 2、M PLUS Rounded 1c、Murecho、Zen Kaku Gothic New、LINE Seed JP、UDEV Gothic JPDOC、PlemolJP、Moralerspace Neon JPDOC（[SIL Open Font License 1.1](KeyboardFonts/LICENSE.txt)）: キーボードで選べる書体。取得元は [Tools/keyboard-fonts](Tools/keyboard-fonts/README.md)

辞書などその他のライセンス表示は、アプリの設定の「使い方とサポート」→「オープンソースライセンス」（`MainApp/Features/Settings/About/OpenSourceSoftwaresLicenseView.swift`）にあります。
