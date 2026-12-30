---
version: 1
slug: "mainapp-features-settings-settingshomeview-swift"
primary_target: "MainApp/Features/Settings/SettingsHomeView.swift"
related_targets: []
---

# 設定画面

- Scope: 本体アプリの「設定」タブ（最初の画面、3つの分類、検索、項目の行）
- 分類: 変換と学習、見た目と操作感、使い方とサポート。入力方法と辞書は専用のタブ
- Mode: Operate
- Audience / job: 直したい項目を1つ見つけて変える人
- Constraints: iOS 18 以上、SwiftUI 標準部品、日本語と英語、フルアクセスが必要な項目がある
- Open decisions: 実機での見た目の確認

## Direction contract

- **THESIS:** 迷わず1項目にたどり着ける設定。全項目を1枚に並べて「？」で説明する、従来のキーボードアプリの設定を採らない。
- **OWN-WORLD:** iOS のグループ化リスト、システム色、SF Symbols。色はアクセント（操作と選択）とシステムの赤（消去）だけ。文字は Dynamic Type の本文と脚注の2段。
- **STORY:** 3つの分類の名前と中身の一行説明を読む→該当の分類か検索を選ぶ→説明を読んでその場で変える。
- **FIRST VIEWPORT:** 大タイトル「設定」、常に見える検索欄、分類3行（アイコン・名前・中身の説明・今の値）。キーボードが未有効なら、その上に「キーボードを有効にする」。
- **FORM:** `seed: none (pinned)` 本人の選択「目的別の分類（おすすめ）」
- **FINISH:** "unreviewed and undocumented is unfinished; this build ends with the finish review, the verdict, DESIGN.md, and every shipping raster carrying its provenance"
