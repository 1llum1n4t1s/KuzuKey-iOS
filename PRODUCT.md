# Product

<!-- impeccable:product-schema 1 -->

## Platform

ios

## Users

- iPhone・iPad で日本語を入力する人。主な利用者像は本人に確認しておらず、リポジトリの内容からの推測。
- 設定画面を開く場面: 入力の癖に合わせて直したい項目が1つあり、すぐ変えて元のアプリへ戻りたいとき（推測）。

## Product Purpose

KuzuKey は、日本語入力のキーボード拡張と、それを設定する本体アプリからなる。azooKey（MIT License）をもとに開発している。

## Positioning

ニューラルかな漢字変換「Zenzai」が、通信もフルアクセスもなしで端末の中だけで動く。

## Capabilities and Constraints

- iOS / iPadOS 17.6 以上。SwiftUI。日本語（源言語）と英語。
- 入力方法はフリック入力とローマ字入力。日本語と英語で別々に選べる。
- 本体アプリは「使い方」「着せ替え」「設定」の3つのタブ。
- 利用者が作るカスタムタブ、カスタマイズキー、タブバーの編集機能は持たない。キーボードのタブバーは固定の項目で残す。
- 振動、ペーストボタン、コピーの履歴、連絡先の利用にはフルアクセスが必要。
- azooKey の開発元へ送信する機能は止めている。
- 未公開（開発準備中）。

## Brand Commitments

- 名前は KuzuKey。azooKey の公式のアプリではないことを明示する。
- アプリアイコンとロゴは Windows 版の KuzuKey と同じ葛の葉。azooKey の小豆のアイコンは使わない。
- 付属の着せ替えには、Windows 版の KuzuKey と同じ7種の配色を入れる。

## Product Principles

- 設定は目的で分類し、項目名と説明だけで何が変わるか分かるようにする。
- 今の値を、変えるための画面を開く前に見せる。
- 使えない項目は、理由と次の操作を同じ場所に示す。

## Accessibility & Inclusion

- Dynamic Type、VoiceOver、ダークモード、44pt 以上の操作範囲に対応する。
