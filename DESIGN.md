---
name: KuzuKey
description: 迷わず打てて、迷わず直せる日本語キーボード
colors:
  accent: "#007AFF"
  on-accent: "#FFFFFF"
  key: "#FFFFFF"
  key-dark: "#3B3B3B"
  key-function: "#C6C8CF"
  key-function-dark: "#1C1C1E"
  key-pressed: "#EDEEF2"
  key-pressed-dark: "#2B2C2E"
  keyboard-dark: "#000000"
typography:
  key-kana:
    fontFamily: "IBM Plex Sans JP"
    fontSize: "23pt"
  key-lowercase:
    fontFamily: "IBM Plex Sans JP"
    fontSize: "25pt"
  key-uppercase:
    fontFamily: "IBM Plex Sans JP"
    fontSize: "22pt"
  key-label-ja:
    fontFamily: "IBM Plex Sans JP"
    fontSize: "16pt"
  key-label-latin:
    fontFamily: "IBM Plex Sans JP"
    fontSize: "17pt"
rounded:
  key: "9pt"
components:
  key:
    backgroundColor: "{colors.key}"
    rounded: "{rounded.key}"
  key-function:
    backgroundColor: "{colors.key-function}"
    rounded: "{rounded.key}"
  key-enter:
    backgroundColor: "{colors.accent}"
    textColor: "{colors.on-accent}"
    rounded: "{rounded.key}"
---

# Design System: KuzuKey

構成、データの流れ、採用した判断は [docs/design/architecture.md](docs/design/architecture.md) にある。この文書は見た目と部品の決まりを扱う。

変換と辞書の判断は、[誤変換の直し方](docs/design/conversion-correction.md)、[ユーザ辞書の同期](docs/design/dictionary-sync.md)、[Zenzai の変換](docs/design/zenzai-accuracy.md) にある。

値はコードから書き起こしたもの。方針の言葉は `PRODUCT.md` と依頼の内容からの推測で、本人の確認は受けていない。

## Overview

**Creative North Star: 「手になじむ道具」**

毎日使う道具なので、画面そのものは目立たせない。本体アプリは iOS の標準の部品で組み、キーボードは日本語入力で見慣れた並び（Simeji と同じ配列）に従う。

**Key Characteristics:**

- 色は「押すと決まるところ」と「今選んでいるもの」にだけ使う。
- 文字キーと機能キーは、明るさの差で見分ける。
- 設定は、名前と説明を読めば何が変わるか分かる。

## Colors

無彩色の中に、アクセントの青が1色。

### Primary

- **アクセント**: システムの青（`Color.blue`）。確定キー、タブバーで開いているパネルの項目の地。値はライトの基準値で、ダークなどではシステムが調整する。本体アプリの操作の色も同じ。

### Neutral

- **文字キー**: ライトは白、ダークは明るめの灰（`NormalKeyColor`）。
- **機能キー**: 文字キーより暗く、背景に近い灰（`TabKeyColor_iOS15`）。
- **押したキー**: 文字キーと機能キーの間の明るさ（`HighlightedKeyColor`）。
- **キーボードの背景**: ライトは `BackGroundColor_iOS15`（Display P3 の 209, 210, 216）、ダークは黒。

この節のキーと背景の値は、着せ替えを読めないときの代わりの表示と、配列設定のプレビューで使う（`AzooKeySpecificTheme.default`）。既定の着せ替え「自動」は、OS のキーボードの背景にソフトライトで重ねるので、色は OS に従う。

### Named Rules

**The One Accent Rule.** アクセントは1つの着せ替えに1色だけ。付属の配色は `ThemeData.accentColor` に自分の色を持つ。利用者が作った着せ替えには青を重ねず、`keyAccentColor` が nil を返して、選択中を背景の明るさで示す。

### 付属の配色と描き方

付属の配色は文字と地の対比を 4.5 以上にする。配色、キーの影、リキッドグラスを足す・変える前に [docs/design/themes.md](docs/design/themes.md) を読む。

## Typography

キーと変換候補など、入力する文字の書体は選べて、最初は IBM Plex Sans JP にする。ほかの文字はシステムフォントにする。文字の大きさはキーボードでは固定し、本体アプリでは Dynamic Type に従う。書体、大きさ、太さ、添える記号を変える前に [docs/design/typography.md](docs/design/typography.md) を読む。

## Layout

- キーの並びの高さは iOS 標準に合わせ、配列を切り替えても変えない。キーの上のバーは、押しやすさのために 44pt より細くしない。移動するキーには押した先を書く。配列・キーの並び・高さ・バーを変える前に [docs/design/keyboard-layout.md](docs/design/keyboard-layout.md) を読む。
- 設定の5つの分類のうち、「入力方法」と「辞書」は専用のタブで直接開き、残りを「設定」タブに並べる。「設定」の検索欄はいつも見せ、専用のタブの項目も見つかるようにする。iPhone のタブは5つが上限なので、これ以上増やさない。

## Elevation & Depth

影を使わず、明るさの差で重なりを示す。例外の影とリキッドグラスは [docs/design/themes.md](docs/design/themes.md) にある。

## Shapes

- キーの角丸は高さの 18%（上限 9pt）。
- パネルのボタン・カードは 8pt（`Design.panelCornerRadius`）。タブバーの選択中の地は両端を丸くし、変換候補の地は 12pt にして、キーボードの上の角からはみ出さないようにする。

## Components

### Keys

文字キー、機能キー、確定キーの3種。押している間は「押したキー」の色、確定キーは不透明度 70% にする。

### Keyboard Bar

SF Symbols を同じ大きさで等間隔に並べる。見分けにくい「記号」だけは文字で示す。一時的に開いた表示には、右端に閉じるボタン（`xmark.circle.fill`）を置く。文字を消す×が並ぶ絵文字の検索欄では、「閉じる」と文字で示す。

### Keyboard Panels

タブバーのボタンは本体アプリを開かず、設定は1つのパネルの中で分類し、絵文字、記号、顔文字は別々のボタンから開く。ボタンは長押しで並べ替え、追加、削除ができる。パネルを足す・変える前に [docs/design/keyboard-panels.md](docs/design/keyboard-panels.md) を読む。

### Resize Editor

キーの上にボタンを重ねない。実際のキーボードを枠で囲み、左右と上の端のつまみで大きさを、枠の中のドラッグで位置を変える。「リセット」、寄せる向き、「完了」は枠の上に並べる。指を動かしている間は表示全体の高さを変えない。

### Primary Button

本体アプリで、その画面でいちばん進めてほしい操作には `.primaryLargeButtonStyle()`（幅いっぱいの青いボタン）を付け、1画面に1つだけ置く。その下に添える「あとで」「閉じる」などは `SecondaryLargeButtonStyle`（文字だけの見た目で、幅いっぱいの44ptを押せる）にする。

### Onboarding and Tips

初回の案内は任意の項目を隠さず、いつでも抜けられるようにする。「使い方」は開かなくても操作が分かるようにする。案内・入力方法の選択・「使い方」の記事を足す・変える前に [docs/design/app-guidance.md](docs/design/app-guidance.md) を読む。

### Setting Rows

`SettingLabel`（名前と説明）に、スイッチ・選択・遷移のどれかを組み合わせる。`SettingLabel` を使わない場所に説明を添えるときは `.explanationTextStyle()` を付ける。権限が足りない項目は `PermissionRequiredSettingView` で、理由と「設定」アプリを開くボタンを同じ場所に出す。

## Do's and Don'ts

### Do:

- **Do** アイコンは SF Symbols を使い、読み上げ用の名前を付ける。例外は、フリックとローマ字入力を切り替えるキーの KuzuKey のマーク（`KuzuKeyMark`）。
- **Do** 設定を加えるときは、分類・説明・検索の語を `SettingsItem` にそろえる。
- **Do** 新しい文言には英語訳も付ける。

### Don't:

- **Don't** Simeji のロゴ・画像・着せ替えを写す。合わせるのはキーの並びと操作だけ。
- **Don't** 説明を「？」のポップアップに隠す。
- **Don't** 青を飾りに使う。
