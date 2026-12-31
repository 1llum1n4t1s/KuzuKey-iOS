<div align="center">

<img src="Resources/Designs.xcassets/azooKeyIcon.imageset/kuzukey@3x.png" alt="KuzuKey のロゴ" width="128">

# KuzuKey for iOS

### 文の流れから、ぴったりの漢字へ。

iPhone と iPad の日本語キーボードです。<br>
変換はすべて端末の中で行い、打った文字を外へ送りません。

<img src="docs/app-store/screenshots/iphone-1.png" alt="フリック入力で「暑い日は熱いお茶」に変換した画面" width="23%">
<img src="docs/app-store/screenshots/iphone-2.png" alt="ローマ字入力の画面" width="23%">
<img src="docs/app-store/screenshots/iphone-4.png" alt="絵文字の一覧を開いた画面" width="23%">
<img src="docs/app-store/screenshots/iphone-5.png" alt="「あした」の候補に日付が並んだ画面" width="23%">

</div>

[azooKey](https://github.com/azooKey/azooKey) をもとに、独立して開発しています。azooKey の公式のアプリではありません。Windows 版は [KuzuKey](https://github.com/1llum1n4t1s/KuzuKey) です。

## 機能

- **文脈に合った変換**: 設定でニューラルかな漢字変換「Zenzai」をオンにすると、前後の言葉を見て漢字を選びます。打つそばから漢字に直すライブ変換も使えます。
- **選べる入力方法**: フリック、ケータイ入力、ローマ字を使えます。日本語と英語で別々に選べます。
- **日付の候補**: 「きょう」「あした」「らいねん」と打つと、西暦と令和の日付や年が候補に出ます。
- **まとめて消せる削除キー**: 左へ滑らせると文節ごとに、上へ滑らせると全部消せます。直後なら取り消せます。
- **絵文字・記号・顔文字**: キーボードの上のバーから一覧を開けます。ギリシャ文字や数学の記号もそろっています。使ったものは履歴に残ります。
- **着せ替えとフォント**: 付属の着せ替えのほか、色や写真から自分だけのものを作れます。キーの書体も選べます。iOS 26 以降では、キーをリキッドグラスにもできます。
- **ユーザ辞書の同期**: 自分の Google ドライブか、選んだフォルダーを通して、ほかの iPhone・iPad や Windows 版と単語をそろえます（最初はオフ）。

変更点は [CHANGELOG.md](CHANGELOG.md) にあります。

## 入手

App Store での公開を準備しています。それまでは、下の「ビルド」の手順でソースから入れてください。対応は iOS / iPadOS 18 以上です。

## 使い方

1. KuzuKey アプリを開き、案内に従って iOS の「設定」でキーボードに KuzuKey を追加します。
2. 入力欄でキーボードの地球儀ボタンを長押しし、KuzuKey を選びます。初めて開いたときは、日本語と英語の入力方法を選びます。
3. 着せ替えと主な設定は、キーボードの上のバーの設定ボタンから変えられます。そのほかの設定と辞書の登録は、アプリで行います。

## プライバシー

- 入力と変換は、通信もフルアクセスもなしで動きます。
- 広告も、利用状況の解析もありません。
- フルアクセスが要るのは、キーの振動、コピーの履歴、連絡先の名前を変換に使うこと、iOS のユーザ辞書の同期だけです。
- アプリが自分で通信するのは、Google ドライブでの同期を始めたときだけです。

詳しくは[プライバシーポリシー](docs/privacy-policy.md)と[利用規約](docs/terms-of-service.md)を参照してください。

## ビルド

最新の Xcode、Apple Developer Account、Git LFS が必要です。サブモジュールで Zenzai のモデルを取り込むので、`--recursive` を付けてクローンします。優先度「標準」と「精度」のモデルは GitHub に置けない大きさなので、`Tools/zenz-model/fetch.sh` で取得します。無くてもビルドできますが、Archive には必要です。

```
git lfs install
git clone https://github.com/1llum1n4t1s/KuzuKey-iOS --recursive
bash KuzuKey-iOS/Tools/zenz-model/fetch.sh
```

`azooKey.xcodeproj` を開き、自分の開発チームで署名して、スキーム `MainApp` を実行してください。

## 開発

本家の変更を取り込みやすくするため、プロジェクト・ターゲット・モジュール・型の名前は azooKey のままにしています。

- 参加のしかた: [CONTRIBUTING.md](.github/CONTRIBUTING.md)
- 構成と採用した判断: [docs/design/architecture.md](docs/design/architecture.md)
- テスト: [docs/tests.md](docs/tests.md)
- 絵文字の辞書の作り方: [Tools/emoji-dictionary](Tools/emoji-dictionary/README.md)

`docs` のうち `design`、`app-store`、規約・プライバシーポリシー以外は、本家から取り込んだ文書で、今の KuzuKey と違うことがあります。

不具合の報告と提案は [Issues](https://github.com/1llum1n4t1s/KuzuKey-iOS/issues)、脆弱性の報告は [SECURITY.md](.github/SECURITY.md) の方法でお願いします。

## ライセンス

[MIT License](LICENSE) です。Zenzai のモデル（CC BY-SA 4.0）や書体（SIL OFL 1.1）など、取り込んだものの条件は [NOTICE.md](NOTICE.md) にあります。
