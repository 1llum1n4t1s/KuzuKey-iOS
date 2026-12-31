"""Zenzai のモデル `kuzukey-zenz-gguf/model-Q8_0.gguf` を作る。

zenz-v3.2-small と、それを追加で学習した genmai-90M の重みを半分ずつ混ぜ、Q8_0 に量子化する。

使い方: python build.py <zenz-v3.2-small の safetensors> <genmai-90M の safetensors> <zenz-v3.2-small の GGUF> <出力先>
"""

import sys

import gguf
import numpy as np
from safetensors.torch import load_file

# GGUF と safetensors で違う、層の中の名前
LAYER_NAMES = {
    "attn_norm": "ln_1",
    "attn_qkv": "attn.c_attn",
    "attn_output": "attn.c_proj",
    "ffn_norm": "ln_2",
    "ffn_up": "mlp.c_fc",
    "ffn_down": "mlp.c_proj",
}
TOP_NAMES = {
    "token_embd.weight": "transformer.wte.weight",
    "position_embd.weight": "transformer.wpe.weight",
    "output_norm.weight": "transformer.ln_f.weight",
    "output_norm.bias": "transformer.ln_f.bias",
    # 出力層は入力の埋め込みと共有だが、ZenzBackend は両方を求める
    "output.weight": "transformer.wte.weight",
}
OVERRIDES = {
    "general.name": "zenz-v3.2-small + genmai-90M",
    # genmai は文頭の記号を付けて学習している
    "tokenizer.ggml.add_bos_token": True,
    "tokenizer.ggml.bos_token_id": 2,
    "tokenizer.ggml.eos_token_id": 3,
}


def main(small_path: str, genmai_path: str, template_path: str, output_path: str) -> None:
    small, genmai = load_file(small_path), load_file(genmai_path)
    template = gguf.GGUFReader(template_path)
    writer = gguf.GGUFWriter(output_path, "gpt2")
    for field in template.fields.values():
        if field.name.startswith("GGUF.") or field.name in ("general.architecture", "general.file_type", "general.quantization_version"):
            continue
        value = OVERRIDES.get(field.name, field.contents())
        if field.types[0] == gguf.GGUFValueType.ARRAY:
            writer.add_array(field.name, value)
        else:
            writer.add_key_value(field.name, value, field.types[0])
    writer.add_file_type(gguf.LlamaFileType.MOSTLY_Q8_0)
    writer.add_quantization_version(gguf.GGML_QUANT_VERSION)
    for tensor in template.tensors:
        name = TOP_NAMES.get(tensor.name)
        if name is None:
            _, layer, part, kind = tensor.name.split(".")
            name = f"transformer.h.{layer}.{LAYER_NAMES[part]}.{kind}"
        weight = ((small[name].float() + genmai[name].float()) / 2).numpy()
        if weight.ndim == 2 and tensor.name.startswith("blk."):
            weight = weight.T
        assert list(weight.shape)[::-1] == [int(size) for size in tensor.shape], tensor.name
        weight = np.ascontiguousarray(weight)
        if weight.ndim == 2 and tensor.name != "position_embd.weight":
            kind = gguf.GGMLQuantizationType.Q8_0
            writer.add_tensor(tensor.name, gguf.quants.quantize(weight, kind), raw_dtype=kind)
        else:
            writer.add_tensor(tensor.name, weight)
    writer.write_header_to_file()
    writer.write_kv_data_to_file()
    writer.write_tensors_to_file()
    writer.close()


if __name__ == "__main__":
    main(*sys.argv[1:])
