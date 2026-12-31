#!/bin/bash
# Zenzai のモデルを kuzukey-zenz-gguf/ に取得する。正しいものが置いてあれば何もしない
set -euo pipefail

url="https://kuzukey-models.kagayoi.com/kuzukey-zenz/v1/model-Q8_0.gguf"
hash="00ec4cfa31817998720e73dd37c26c972e59c623c3551566af661563402fe5c4"
output="$(cd "$(dirname "$0")/../.." && pwd)/kuzukey-zenz-gguf/model-Q8_0.gguf"

matches() {
    [ -f "$1" ] && [ "$(openssl dgst -sha256 -r "$1" | cut -d ' ' -f 1)" = "$hash" ]
}

if matches "$output"; then
    echo "モデルは取得済みです"
    exit 0
fi
trap 'rm -f "$output.part"' EXIT
curl --fail --silent --show-error --location --retry 3 --output "$output.part" "$url"
if ! matches "$output.part"; then
    echo "error: 取得したモデルの sha256 が記録と違います: $url" >&2
    exit 1
fi
mv "$output.part" "$output"
echo "モデルを取得しました"
