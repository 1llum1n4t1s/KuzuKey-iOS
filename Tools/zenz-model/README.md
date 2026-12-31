# Zenzai のモデル

Zenzai の優先度「標準」と「精度」で使うモデル `kuzukey-zenz-gguf/model-Q8_0.gguf` を取得するスクリプトと、作るスクリプトです。

```
bash Tools/zenz-model/fetch.sh
```

モデルは Cloudflare R2 のバケット `kuzukey-models` に置いています。取得したファイルは sha256 で確かめます。

## 作り方

[zenz-v3.2-small](https://huggingface.co/Miwa-Keita/zenz-v3.2-small) と、それを追加で学習した [genmai-90M](https://huggingface.co/subdiox/genmai-90M)（`v1.2.0`）の重みを半分ずつ混ぜ、Q8_0 に量子化します。混ぜたモデルは、どちらの単体よりも正解率が高くなります。

```
pip install gguf numpy safetensors torch
python Tools/zenz-model/build.py <zenz-v3.2-small の model.safetensors> <genmai-90M の model.safetensors> <zenz-v3.2-small-gguf の ggml-model-Q5_K_M.gguf> kuzukey-zenz-gguf/model-Q8_0.gguf
```

3つ目の GGUF からは、語彙などの情報だけを使います。

できたファイルの sha256 は `00ec4cfa31817998720e73dd37c26c972e59c623c3551566af661563402fe5c4` です。

モデルを変えるときは、バケットの新しいフォルダー（`kuzukey-zenz/v2/` など）に置き、`fetch.sh` の URL と sha256 を直します。前の版のビルドが使うので、置いてあるファイルは上書きしません。

## ライセンス

元の2つのモデルと同じ [CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/) です。
