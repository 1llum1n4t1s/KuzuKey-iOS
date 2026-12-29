# キーボードで選べる書体

`KeyboardFonts/` の書体を、公式の配布物から取り出すスクリプトです。

```
bun Tools/keyboard-fonts/fetch.ts
```

取得したファイルを [hashes.json](hashes.json) の sha256 と照合してから書き出します。版を上げるときは、`fetch.ts` の取得元と `hashes.json` を直し、著作権の表示が変わっていれば [LICENSE.txt](../../KeyboardFonts/LICENSE.txt) も直します。

## 中身を変えない理由

SIL Open Font License は、手を加えた書体に予約名（「Plex」「PlemolJP」「UDEV Gothic」「Moralerspace」など）を使うことを認めていません。形式の変換や字の間引きもしないで、配布されているファイルのまま入れます。

## 取得元

| 書体 | 取得元 | 太さ |
| --- | --- | --- |
| IBM Plex Sans JP | [IBM/plex](https://github.com/IBM/plex) | Regular・Medium・Bold |
| Noto Sans JP | [notofonts/noto-cjk](https://github.com/notofonts/noto-cjk) | 可変 |
| M PLUS 2 | [google/fonts](https://github.com/google/fonts/tree/main/ofl/mplus2) | 可変 |
| M PLUS Rounded 1c | [google/fonts](https://github.com/google/fonts/tree/main/ofl/mplusrounded1c) | Regular・Medium・Bold |
| Murecho | [google/fonts](https://github.com/google/fonts/tree/main/ofl/murecho) | 可変 |
| Zen Kaku Gothic New | [google/fonts](https://github.com/google/fonts/tree/main/ofl/zenkakugothicnew) | Regular・Medium・Bold |
| LINE Seed JP | [LINE/seed](https://github.com/LINE/seed) | Regular・Bold |
| UDEV Gothic JPDOC | [yuru7/udev-gothic](https://github.com/yuru7/udev-gothic) | Regular・Bold |
| PlemolJP | [yuru7/PlemolJP](https://github.com/yuru7/PlemolJP) | Regular・Bold |
| Moralerspace Neon JPDOC | [yuru7/moralerspace](https://github.com/yuru7/moralerspace) | Regular・Bold |

版（コミットまたはリリース）は `fetch.ts` に固定しています。
