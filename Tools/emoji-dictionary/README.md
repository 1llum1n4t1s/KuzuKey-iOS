# 絵文字の辞書

`EmojiDictionary/` にある絵文字の一覧・読み・分類を作るスクリプトです。

```
bun Tools/emoji-dictionary/build.ts
```

元データを取得し、記録した sha256 と照合してから `EmojiDictionary/` を作り直します。生成したファイルは手で直さず、読みを足すときは [readings.tsv](readings.tsv) に書いて作り直します。

## 元データ

| データ | 使うもの | ライセンス |
| --- | --- | --- |
| [Unicode](https://unicode.org/Public/emoji/) の `emoji-test.txt` | 絵文字の一覧、並び、分類、肌の色 | [Unicode License v3](LICENSE-unicode.txt) |
| [Unicode CLDR](https://github.com/unicode-org/cldr) の `annotations/ja.xml`、`annotationsDerived/ja.xml` | 検索語と読み | [Unicode License v3](LICENSE-unicode.txt) |
| [Mozc](https://github.com/google/mozc) の `emoji_data.tsv` | 読みと検索語 | [BSD 3-Clause](LICENSE-mozc.txt) |
| [readings.tsv](readings.tsv) | 上の3つにない読み | このリポジトリの MIT License |

版と取得先は `build.ts` の `sources` に固定しています。

## 生成するファイル

`E15.1` のような版ごとに3つ作ります。OS が表示できる版をアプリが選びます。

| ファイル | 内容（タブ区切り） |
| --- | --- |
| `emoji_all_E*.txt` | 絵文字、検索語、肌の色違い |
| `emoji_dict_E*.txt` | 読み、絵文字、変換器に渡す品詞と重み |
| `emoji_genre_E*.txt` | 分類の名前、絵文字の一覧 |

中身を変えたら、`UserDictionaryUpdater.buildSource` の番号も上げます。上げないと、すでに使っている人の変換の辞書が作り直されません。
