<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# Omega Realizer Tier 2 Neural Semantic Encoder (`realizer/embed_worker/`)

Pure seeded OM-2 CPU BERT/BGE forward engine, WordPiece tokenizer, `OMBG01` / `safetensors` weight loader, loopback HTTP server, and `OMEM01` binary IPC protocol. Zero Rust, zero ONNX, zero Python, zero C, zero `gcc`.

## Honest Weight Availability Audit (2026-12-18)

Spark was audited read-only for `bge-small` / `bge-base` / `bge-reranker` weights:

| Artifact | Status on Spark | Details |
| :--- | :--- | :--- |
| `~/.cache/huggingface/hub/` | **MISSING** | Directory does not exist on Spark (`No such file or directory`). |
| Legacy `cortex-encoder-rs` expected path | **MISSING** | `~/.cache/huggingface/hub/models--Xenova--bge-base-en-v1.5/snapshots/4d6cd88e18e51a5e020c2c305726d76ada9c03cf/onnx/model_quantized.onnx` and `tokenizer.json`. |
| Legacy reranker expected path | **MISSING** | `~/.cache/huggingface/hub/models--Xenova--bge-reranker-base/snapshots/280bcc27a84e0b898c251e06fddb25171bd9b101`. |
| `~/models/` | **NO BGE/BERT** | Contains only `cert-heads`, `qwen3.5-9b`, `qwen3.6-35b`, `qwen3.8-flash-next` (evicted), `qwen4-35b`, `deepseek-v4.1-flash` (evicted), `inkling-2-mini` (evicted), `tinyllama-1.1b-chat-v1.0`, `omega-llm-golden`, `ternary-bonsai-2.5-27b`. |
| `~/.local/opt/llama.cpp/models/ggml-vocab-bert-bge.gguf` | **VOCAB ONLY** | 627,549 bytes; contains tokenizer vocab only, zero transformer weights. |

Per standing rules, this worker **does NOT fabricate weights** and refuses to emit fake semantic vectors when real weights are absent (`bench-pairs` exits `78` with `MISSING_WEIGHTS`; `POST /embed` returns HTTP `503` with `{"error":"weights_missing","mode":"lexical_fuzzy_fallback_only"}`).

## Required External Weights (to enable live neural cosine recall)

Download one of:
- `BAAI/bge-base-en-v1.5` (`H=768, L=12, A=12, I=3072, V=30522, P=512`):
  `https://huggingface.co/BAAI/bge-base-en-v1.5` (`model.safetensors`, `vocab.txt`, `config.json`)
- `BAAI/bge-small-en-v1.5` (`H=384, L=12, A=6, I=1536, V=30522, P=512`):
  `https://huggingface.co/BAAI/bge-small-en-v1.5` (`model.safetensors`, `vocab.txt`, `config.json`)

Recommended local location:
`~/.local/share/omega-realizer/models/bge-base-en-v1.5/`

Pack `model.safetensors` into contiguous `OMBG01` (`F32`, `F16`, or `BF16` LE tensors, 64-byte header) for `--weights PATH --vocab PATH`.

## OMBG01 Binary Pack Header (64 bytes, LE)

| Offset | Size | Field |
| :--- | :--- | :--- |
| `0` | 6 | Magic `"OMBG01"` |
| `6` | 2 | Reserved (`0`) |
| `8` | 4 | `hidden` (`768` or `384`) |
| `12` | 4 | `layers` (`12`) |
| `16` | 4 | `heads` (`12` or `6`) |
| `20` | 4 | `intermediate` (`3072` or `1536`) |
| `24` | 4 | `vocab_size` (`30522`) |
| `28` | 4 | `max_pos` (`512`) |
| `32` | 4 | `pool_mode` (`0=CLS`, `1=MEAN`) |
| `36` | 4 | `dtype` (`0=F32`, `1=F16`, `2=BF16`) |
| `40` | 8 | `total_elems` |
| `48` | 16 | Reserved (`0`) |

## Build & Verify

```sh
# macOS Apple Silicon:
OMC=~/.local/bin/omc REALIZER_TARGET="target a64macos" sh realizer/embed_worker/build.sh
./realizer/embed_worker/build/omega-embed-worker self-test
./realizer/embed_worker/build/omega-embed-worker ipc-test
./realizer/embed_worker/build/omega-embed-worker bench-pairs   # exits 78 MISSING_WEIGHTS if absent

# DGX Spark (Linux a64linux):
sh realizer/embed_worker/build.sh
./realizer/embed_worker/build/omega-embed-worker self-test
```

## Protocol

- **HTTP Loopback (`127.0.0.1:18081`):**
  - `GET /health` -> `200` with `weightsLoaded: false|true` and honest `mode` (`lexical_fuzzy_fallback_only` or `neural_bert_cpu`).
  - `POST /embed` -> `503` when unloaded (`weights_missing`); compatible JSON response path matching `core/cortex/om/enc.om`.
- **Binary IPC (`OMEM01`):**
  - `[0..6)="OMEM01" [6]=ver(1) [7]=kind(1=req,2=ok,3=err) [8..12)=status [12..16)=payload_len [16..)=payload`.

## License

`Apache-2.0 WITH LLVM-exception`.
