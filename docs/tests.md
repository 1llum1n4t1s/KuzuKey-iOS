# About Tests

azooKeyのテストを実行するには、以下の手順に従ってください。

1. スキームを「azooKeyTests」に変更する

   <img src="./images/test_scheme.png">

1. Command+Uでテストを実行する

`AzooKeyCore` のテストは、スキーム「KeyboardLayoutTests」（KeyboardViews・AzooKeyUtils・KeyboardExtensionUtils）と「CustardKitTests」で実行します。CIでは、「azooKeyTests」とこの2つ、UIテスト（スキーム「AppUITests」）が動きます。

## テストを追加する

キーボード本体に関わるテストは `azooKeyTests`、パッケージのモジュールに関わるテストは `AzooKeyCore/Tests` に追加してください。かな漢字変換そのもののテストは、変換エンジン（[AzooKeyKanaKanjiConverter](https://github.com/azooKey/AzooKeyKanaKanjiConverter)）にあります。

テストの追加のPRは常に歓迎されます。
