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
  key-single:
    fontFamily: "SF Pro, Hiragino Sans"
    fontSize: "25pt"
  key-multiple:
    fontFamily: "SF Pro, Hiragino Sans"
    fontSize: "22pt"
rounded:
  key: "9pt"
  bar-item: "8pt"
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

### 付属の配色

既定は、端末の外観モードに合わせてライトとダークが切り替わる「自動」。ほかに、外観モードに従わない「ライト」（iOS 標準のライトの色）と、Windows 版の KuzuKey と同じ6種（ダーク、OneDark、パステルピンク、パステルブルー、パステルオーロラ、WindowsXP 風）。値は `KuzuKeyTheme.swift` が正本。文字と地の対比は 4.5 以上にする（押している間だけは除く）。

## Typography

システムフォントだけを使う。

### Hierarchy

- **キーの文字**: iOS 標準のキーボードと同じ大きさに固定する（値は `Design.swift` が正本）。設定でもシステムの文字サイズでも変えない。キーの幅に収まらないときだけ縮める。
- **キーに添える記号**: 主の文字の上に小さく置く。高さが足りない横向きでは出さない。
- **本体アプリ**: 項目名は本文、説明は脚注（`.footnote`、`.secondary`）。どちらも Dynamic Type に従う。

## Layout

- iPhone の既定の高さは、予測候補を出した iOS 標準のキーボードと同じ。縦向きは 262pt（幅 414pt 以上は 272pt）、横向きは 188pt で、幅に比例させない（値は `Design.swift` が正本）。iPad は幅に比例させる。
- iPhone のキー同士のすき間は iOS 標準と同じ。横は 6pt、縦はフリックが 7pt、QWERTY が縦向き 11pt・横向き 7pt。左右の余白はフリック 7.5pt、QWERTY 6.7pt。iPad は画面の幅に比例させる。
- フリックは5列4段。左の列が移動とタブ、右の列が削除・空白と次候補・2段分の確定キー。
- QWERTY は10列4段。最下段は言語、123、空白、確定。地球儀キーが要る端末では、123 の右に置く（フリックは「カナ」の左）。設定「数字キーを上の段に表示」がオンのときは、文字のタブの一番上に1〜0の段を足して5段にし、重なる q〜p の上フリックの数字は外す。
- 削除キーは、どの配列でも左フリックで1文節、上フリックで全部を消す。設定「削除キーのフリック」でまとめてオフにできる。まとめて消した文字は、タブバーの取り消しで戻せるようにする。
- キーボードの高さは、フリック・QWERTY・数字と記号のどの配列でも同じにする。切り替えで高さが動かないように、配列ごとに分けて設定させない。数字の段を出したときは、キーの並びを1段分高くし、段の無い配列もその高さまで広げる。バーの高さは変えない。どちらの言語でも QWERTY を使わないときは高くしない。
- 移動するキーには、今の状態ではなく押した先を書く。言語のキーはもう一方の言語（「ABC」「あいう」）、その隣は「123」。数字と記号のタブでは「123」の場所が直前の言語へ戻るキーに変わり、同じ場所を押すたびに行き来できる。「123」の行き先は、今の配列と同じ並びの数字にする（フリックはテンキー状、QWERTY は横一列）。
- キーの上のバーは1段。未入力なら操作のボタン（数字と記号のタブでは記号の候補）、入力中は変換候補。全角と半角の候補が並ぶときは、候補の右上に「全」「半」を小さく添える。
- 設定は5つの分類のグループ化リスト。検索欄はいつも見せる。

## Elevation & Depth

影を使わず、明るさの差で重なりを示す。着せ替えの「自動」と「ライト」だけは、キーに iOS に似せた影を付ける。

## Shapes

- キーの角丸は高さの 18%（上限 9pt）。
- バーのボタンと分類のボタンは 8pt。

## Components

### Keys

文字キー、機能キー、確定キーの3種。押している間は「押したキー」の色、確定キーは不透明度 70% にする。

### Keyboard Bar

SF Symbols を同じ大きさで等間隔に並べる。見分けにくい「記号」だけは文字で示す。一時的に開いた表示には、右端に閉じるボタン（`xmark.circle.fill`）を置く。

### Keyboard Panels

タブバーのボタンは本体アプリを開かず、設定は1つのパネルの中で分類し、絵文字と記号は別々のボタンから開く。パネルを足す・変える前に [docs/design/keyboard-panels.md](docs/design/keyboard-panels.md) を読む。

### Resize Editor

キーの上にボタンを重ねない。実際のキーボードを枠で囲み、左右と上の端のつまみで大きさを、枠の中のドラッグで位置を変える。「リセット」、寄せる向き、「完了」は枠の上に並べる。指を動かしている間は表示全体の高さを変えない。

### Onboarding

本体アプリの案内は、「設定」アプリでの追加、キーボードの切り替えの2つの手順だけにする。追加を見つけたら自動で次へ進む。「設定」アプリの画面は写真ではなく SwiftUI の絵で示し、「視差効果を減らす」がオンなら止める。フルアクセスは任意と書き、オフでも入力と変換が使えることを隠さない。どの画面からも「あとで」抜けられる。

入力方法は、配列をまだ保存していないときだけ、キーボードの上に重ねた画面（`LayoutChoiceView`）で日本語、英語の順に選ぶ。2つとも選び終えてから保存する。数字だけの入力欄では出さない。

### Setting Rows

`SettingLabel`（名前と説明）に、スイッチ・選択・遷移のどれかを組み合わせる。権限が足りない項目は `PermissionRequiredSettingView` で、理由と「設定」アプリを開くボタンを同じ場所に出す。

### Tips

「使い方」の一覧は、記事の名前の下にやり方を1行で書き、開かなくても操作が分かるようにする。行・題・順番は `TipsArticle` にそろえる。記事は `TipsStep` の番号付きの手順で書き、押すキーは `TipsKeyFigure` で描く。キーボードの画面の画像は、見た目が変わると古くなるので使わない。

## Do's and Don'ts

### Do:

- **Do** アイコンは SF Symbols を使い、読み上げ用の名前を付ける。
- **Do** 設定を加えるときは、分類・説明・検索の語を `SettingsItem` にそろえる。
- **Do** 新しい文言には英語訳も付ける。

### Don't:

- **Don't** Simeji のロゴ・画像・着せ替えを写す。合わせるのはキーの並びと操作だけ。
- **Don't** 説明を「？」のポップアップに隠す。
- **Don't** 青を飾りに使う。
