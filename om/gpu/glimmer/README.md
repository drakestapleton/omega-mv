<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# Meta Muse Glimmer 1.5 (30B NVFP4) Pure Seeded Omega SM121 Multimodal Stack

This package runs Meta Muse Glimmer 1.5 (30B NVFP4 multimodal architecture: 50-layer ViT-G/14 vision encoder + 52-layer dense text decoder) directly on NVIDIA Blackwell GB10 silicon using 100% pure seeded Omega (`.om` compiled by `seed/out/omc`) with zero C, zero CUDA toolkit, zero `libcuda.so.1`, and zero Python scaffolding. One build script (`om/gpu/glimmer/build.sh`) produces three static AArch64 ELF executables (`glimmer-native`, `glimmer-decode`, and `glimmer-vision`, all `ldd: not a dynamic executable`), audits all 30 emitted SM121 instruction streams statically (18 text + 12 vision), verifies 27/27 live GB10 CPU-vs-GPU parity checks (14 text + 13 vision), streams all 2,622 real tensors (`17,401,085,776 B` across Shards 1-5) into UVM, and executes end-to-end multimodal `--image <ppm/bmp>` inference with contrastive visual accuracy at `10.56-10.59 tok/s` decode and `XID_DELTA=0`.

## Architecture Implemented (Verified Against Pinned HF `10be8b0a`)

| Parameter | Value |
|---|---|
| Layers | 52 dense (`[sliding_attention x3, full_attention]` x13: 39 local `L%4!=3`, 13 global `L%4==3`) |
| Dimensions | `hidden_size=6656`, `intermediate_size=19968` (SwiGLU), `vocab_size=202048` |
| Attention | 32 Q / 2 KV heads (16:1 GQA), `head_dim=128`, `scale=1/sqrt(128)`, `qk_scale_factor=3.87` |
| Positional / Window | Local: RoPE `theta=500000.0`, sliding window `W=2048`. Global: NoPE, full causal |
| Norms | Embed: weightless RMSNorm (`1e-5`); `input`/`pre_ffn`: centered `1+w` (`1e-5`); `post_attn`/`post_ffn`: centered `1+w` (`1e-8`) + residual; final `model.language_model.norm`: standard `*w` (`1e-5`) |
| NVFP4 Weights | Block-16 `FP4 E2M1` (`U8 [N,K/2]`, low nibble even K, high nibble odd K) * `FP8 E4M3FN` (`[N,K/16]`) * `FP32 weight_scale_2` (`amax / 2688.0`, multiplied directly) |
| Attention Gate & Softcap | `attn_out * sigmoid(attn_gate_proj(h))`; final logits `20.0 * tanh(logits * 0.19611613513818404 / 20.0)` |

Note on NVFP4 Tensor Core `OMMA.SF.16864`: `gpu/tile/sm121_addresses.om` (`taWidth`) does not include opcode `0x47f`, and `gpu/tile/` is outside this package's boundary. For single-token decode (`M=1`), W4A16 NVFP4 is memory-bandwidth bound with exact FP32 accumulation and zero activation quantization loss, so all 9 projections stay on the exact W4A16 path and pass `sm121_addresses.om` with zero hazards and zero unsupported opcodes.

## Files

- `lookup.om`: Emits `decode.f32le` (1088 B: 256 FP8 E4M3FN + 16 FP4 E2M1 little-endian `f32` table).
- `emit.om`: Reference SM121 SASS emitter (9 kernels `a`..`i`, conservative scoreboards).
- `emit_fast.om`: Pipelined SM121 SASS emitter (9 kernels `a`..`i`, `<= R61`, 6-cycle ALU floor, tiled 2048-float SMEM `x` for arbitrary `K%256==0`, Split-K GQA-16 flash attention + fused sigmoid gate).
- `native_run.om`: Static SM121 SASS auditor (`--audit`), SASS emitter CLI (`--emit-ref`, `--emit-fast`), live GB10 14/14 CPU-vs-GPU parity suite (`--parity-only`), and 52-layer single-submit GPFIFO benchmark.
- `kernels.list`: Manifest of all 9 fast kernels (registers, SMEM bytes, parameter ABI) for `seed/kflow/kpack.om`.
- `decoder/safetensors.om`: Pure OM-2 multi-shard safetensors parser & 4-arena UVM loader resolving all 1,463 text tensors (`15,670,315,656 B`) by exact header name across Shards 1-4 (handling L2, L29, L47 shard splits fail-closed) and widening all 209 BF16 RMSNorm weights to FP32.
- `decoder/tokenizer.om`: Pure OM-2 ByteLevel BPE tokenizer reading `tokenizer.json` directly (`200,000` base + `2,048` added = `202,048` vocab) with exact `chat_template.jinja` and `MuseGlimmerProcessor` image framing (`BOS=200000`, `EOS=[200001, 200008]`, `EOM=200007`, `<|start|>=200022`, `<|message|>=200023`, `<|image_start|>=200080`, `<|image_end|>=200081`, `<|image|>=200090`, `<|patch|>=200092`).
- `decoder/decode.om` + `decoder/decode-cli.om`: Full 52-layer real-weight GB10 text and multimodal decoder (`glimmer-decode`) with 39 local rolling `W=2048` KV rings (`L%4!=3`, RoPE `theta=500000`), 13 global `T_cap=4096` NoPE KV buffers (`L%4==3`), direct `--image <ppm/bmp>` end-to-end orchestration (pure OM-2 `fork` + `execprog` + `waitpid` invoking sibling `glimmer-vision`, expanding `<|image_start|> + N_vis*<|patch|> + <|image_end|>`, splicing all `[N_vis, 6656]` embeddings fail-closed, and `unlink`ing temporary embeddings), plus `--embed-in <f32file>` (strict row-vs-`<|patch|>` count check) and `--dump-hidden <f32file>`.
- `vision/`: Pure seeded-Omega SM121 50-layer ViT-G/14 vision encoder (`glimmer-vision`, Shard 5, `1,159` tensors, `1,730,770,120 B`). See `om/gpu/glimmer/vision/README.md`.
- `build.sh`: Unified pure-Omega build, `ldd` static-ELF checks (`glimmer-native`, `glimmer-decode`, `glimmer-vision`), static `--audit` gates (18/18 text + 12/12 vision), and `.cubin` packer.

## Build & Verify (DGX Spark AArch64)

```bash
sh om/gpu/glimmer/build.sh /tmp/glimmer-out
ldd /tmp/glimmer-out/glimmer-native        # not a dynamic executable
ldd /tmp/glimmer-out/glimmer-decode        # not a dynamic executable
ldd /tmp/glimmer-out/glimmer-vision        # not a dynamic executable
/tmp/glimmer-out/glimmer-native --audit    # CPU-only static SASS audit (18/18 kernels)
/tmp/glimmer-out/glimmer-vision --audit    # CPU-only static SASS audit (12/12 kernels)
/tmp/glimmer-out/glimmer-decode --check-weights   # CPU-only 1,463-tensor header check
/tmp/glimmer-out/glimmer-decode --selftest-tok    # CPU-only tokenizer roundtrip check
make -f gpu/tile/omgc.mk check-unified check-model check-model-glimmer
```

Live GB10 real-weight multimodal (`--image`) or text generation (inside an exclusive `spark-window` on Spark):

```bash
WID=$(spark-window open glimmer-m5b-mm --lease 10 --gb10 exclusive --quiet exclusive --wait | tail -n 1)
trap 'spark-window close "$WID" >/dev/null 2>&1 || true' EXIT
spark-window run /tmp/glimmer-out/glimmer-decode \
  --image /tmp/glimmer-red.ppm \
  --max-tokens 96 \
  --prompt "What is the main color of this image? Answer in one short sentence."
```

## Verified Results (Spark GB10, `XID_DELTA=0`)

### Static SM121 SASS Audit (`18/18` Kernels: 9 ref + 9 fast)

Every kernel passes `gpu/tile/sm121_addresses.om` (`taCheck == 0`), peak GPR `<= R61`, and `min_alu_stall >= 6`:

| ID | Kernel | Fast Insns | Peak GPR | Min ALU Stall | SMEM (B) | Fast SASS SHA-256 |
|---|---|---:|---:|---:|---:|---|
| 0 (`a`) | `glimmer_embed_dequant_rmsnorm` | 192 | R54 | 6 | 1152 | `d89607b3bfe6c458ce9a0a655c0c75fcc33c1192368ed707cad65f31bd4c45a2` |
| 1 (`b`) | `glimmer_rmsnorm` | 144 | R38 | 6 | 256 | `97be64c14b17082a9184691c383937cbe1e6c640deabcac08d3ec7e6c527c444` |
| 2 (`c`) | `glimmer_nvfp4_gemv` | 344 | R61 | 6 | 9280 | `0b9e317e96f276150993fafdc613d75c2f3ea9f8546c9ae8c02abb86de557227` |
| 3 (`d`) | `glimmer_qk_norm_rope` | 120 | R44 | 6 | 576 | `f2a95cb0151e0d0130ab4942ea08054bd4933989b1d885289aa974554786f36b` |
| 4 (`e`) | `glimmer_kv_append` | 32 | R25 | 6 | 0 | `ad9bed51c37a4333c08d48cdb3ff8ac1cbd7b3fcf427c02ad682df5e746351d1` |
| 5 (`f`) | `glimmer_gqa16_flash_split` | 368 | R59 | 6 | 6144 | `e793178d84a8eac4c42bd5e57caa9574a607fe0d05ac2bbce81ddcb5f19cfa12` |
| 6 (`g`) | `glimmer_gqa16_reduce_gate` | 112 | R47 | 6 | 0 | `a539c1aa8cbfaffcb59aba14b860db8f271b4d5a2bc0cd3d3be1fdff6a106a79` |
| 7 (`h`) | `glimmer_swiglu` | 40 | R26 | 6 | 0 | `78ba3793d84f25ed6342aa8cfaaa09de0f969e0c0c17e03c1e2aeb016f863dd4` |
| 8 (`i`) | `glimmer_logit_softcap` | 48 | R28 | 6 | 0 | `7fe5e4e2397a7011d4aa558cf108b412b016e65b730dada26f186db831c4847f` |

### Live GB10 CPU-vs-GPU Parity (`14/14` PASS, `spark-window` `20261222T132505Z-2d1d52`)

| Check | Kernel / Variant | Max Abs Error | Status |
|---|---|---:|---|
| 1 | `embed_dequant_rmsnorm` (`tok=7`, `D=6656`, `ws2=0.0010695684`, `eps=1e-5`) | `< 1e-6` (`0`) | PASS |
| 2 | `rmsnorm_centered_1e5` (`1+w`, `eps=1e-5`, `D=6656`) | `< 1e-6` (`0`) | PASS |
| 3 | `rmsnorm_post_1e8_res` (`1+w`, `eps=1e-8`, residual add, `D=6656`) | `< 1e-6` (`0`) | PASS |
| 4 | `rmsnorm_final_std_w` (standard `*w`, `eps=1e-5`, `D=6656`) | `< 1e-6` (`0`) | PASS |
| 5 | `nvfp4_gemv_k6656` (`N=64, K=6656`, `ws2=7.520403e-5`) | `< 1e-6` (`0`) | PASS |
| 6 | `nvfp4_gemv_k19968` (`N=32, K=19968`, `ws2=1.6421363e-4`, 10 SMEM tiles) | `< 1e-6` (`0`) | PASS |
| 7 | `qk_norm_rope_q_387` (`H=32`, `scale=3.87`, `RoPE pos=137`, `theta=500000`) | `1e-6` | PASS |
| 8 | `qk_norm_rope_k_local` (`H=2`, `scale=1.0`, `RoPE pos=137`, `theta=500000`) | `< 1e-6` (`0`) | PASS |
| 9 | `qk_norm_nope_q_global` (`H=32`, `scale=3.87`, NoPE) | `1e-6` | PASS |
| 10 | `kv_append_ring` (`Hkv=2, T_cap=64, slot=52`) | `< 1e-6` (`0`) | PASS |
| 11 | `gqa16_sliding_w2048` (16:1 GQA, Split-K `S=4`, sliding window `W=16` on `T=64`) | `< 1e-6` (`0`) | PASS |
| 12 | `gqa16_full_causal_gate` (16:1 GQA, causal mask vs `+100` poison, `* sigmoid(gate)`) | `< 1e-6` (`0`) | PASS |
| 13 | `swiglu_19968` (`N=19968`) | `< 1e-6` (`0`) | PASS |
| 14 | `logit_softcap_20_0196` (`V=4096`, `cap=20.0`, `scale=0.19611613513818404`) | `4e-6` | PASS |

### Synthetic 52-Layer Single-Submit GPFIFO Benchmark (`FULL_WORKLOAD_GPU_PASS`, `XID_DELTA=0`)

Metadata: `workload_kind=transformer`, `model=muse-glimmer-1.5-30b-nvfp4`, `payload_bytes=1911062528` (`4 * 288,358,400 B` rotating layer NVFP4 banks = `1,153,433,600 B` > 24 MiB L2 + `757,628,928 B` embed and full 202,048-vocab NVFP4 `lm_head`), `layers=52`, `D=6656`, `I=19968`, `V=202048`, `H=32`, `Hkv=2`, `W=2048`, `XID_DELTA=0` (937 / 940 kernel launches in one native GPFIFO submit):

- `NATIVE_GPFIFO_52L_NO_LMHEAD`: `median_us = 198,281` (`5.04 tok/s`, `finite=OK`)
- `NATIVE_GPFIFO_52L_FULL_202K_LMHEAD`: `median_us = 209,752` (`4.76 tok/s`, `finite=OK`)
- `XID_BEFORE = 0`, `XID_AFTER = 0`, `XID_DELTA = 0`

### Mutation Self-Checks (5/5 Caught, Restored Clean Suite 14/14 Green)

| Mutant | Injected Defect | Caught By | Observed Failure / RC |
|---|---|---|---|
| `mut1_no_center` | Removed `1.0 + w` centering in `glfRmsNormFast` | Live GB10 Check 2 (`rmsnorm_centered_1e5`) | `max_abs_err = 1.732205`, `rc=10` |
| `mut2_wrong_qk_scale` | Removed `* qk_scale_factor (3.87)` in `glfQkNormRopeFast` | Live GB10 Check 7 (`qk_norm_rope_q_387`) | `max_abs_err = 4.983688`, `rc=11` |
| `mut3_rope_on_nope` | Forced RoPE when `apply_rope == 0` in `glfQkNormRopeFast` | Live GB10 Check 9 (`qk_norm_nope_q_global`) | `max_abs_err = 13.252553`, `rc=11` |
| `mut4_inv_ws2` | Inverted `weight_scale_2` (`1 / ws2`) in `glfNvfp4GemvFast` | Live GB10 Check 5 (`nvfp4_gemv_k6656`) | `max_abs_err = 12,112,542.93`, `rc=11` |
| `mut5_static_hazard` | Injected `LDS` WAR address hazard on `R37` in `glfQkNormRopeFast` | Static `--audit` (`sm121_addresses.om`) | `AUDIT_FAIL: kernel=3 status=1 pc=95->97 R37`, `rc=72` |

### Real-Weight 52-Layer Text Decoder on GB10 (`FULL_WORKLOAD_GPU_PASS`, `XID_DELTA=0`)

Metadata: `workload_kind=transformer`, `model=muse-glimmer-1.5-30b-nvfp4`, `payload_bytes=15670315656` (1,463 real text tensors streamed across Shards 1-4 from pinned HF `10be8b0a`), `layers=52`, `D=6656`, `I=19968`, `V=202048`, `H=32`, `Hkv=2`, `W=2048`, `XID_DELTA=0` (`spark-window` `20261222T134335Z-a87f38`):

- Checkpoint load: `21,408 ms` cold (`12,094-12,890 ms` warm page cache), `tensors=1463`, `payload_bytes=15670315656`.
- Speed vs GB10 `236.9 GB/s` LPDDR5X roofline (`15.67 GB / 236.9 GB/s = 66.1 ms/tok = 15.12 tok/s`):
  - Prompt prefill (token-by-token 52L): `10.32-10.52 tok/s` (`95-97 ms/tok`).
  - Decode (52L + 202K `lm_head` + softcap): **`9.82-10.24 tok/s`** (`98-102 ms/tok`, **67.7% of measured DRAM roofline** with `stall=6` ALU floor and zero CUDA).
- Verbatim real-weight generations (exact `chat_template.jinja` framing, `reasoning_effort=low` / `Reasoning strength: 8.`):
  1. `"What is the capital of France? Answer in one sentence."` -> `...<|eom|><|start|>assistant to=user<|message|>The capital of France is Paris.` (`34 tok`, `10.06 tok/s`, natural `EOS_EOT(200008)`).
  2. `"Compute 17 * 23 and explain briefly."` -> `...17*23 = 17*20 + 17*3 = 340 + 51 = 391...<|eom|><|start|>assistant to=user<|message|>$17 \times 23 = 391$ Break it down: $17 \times` (`96 tok`, `9.82 tok/s`).
  3. `"Write a one-line Python function to reverse a string."` -> `...<|eom|><|start|>assistant to=user<|message|>def reverse(s): return s[::-1]` (`42 tok`, `10.24 tok/s`, natural `EOS_EOT(200008)`).
- Multimodal hooks verified live: `--dump-hidden` wrote `26,624 B` (`6656` f32); `--embed-in` spliced 1 vision row at `<|patch|>` (`200092`) cleanly (`10.08 tok/s`).

### M3 Real-Weight Mutation Self-Checks (3/3 Caught, `XID_DELTA=0`)

| Mutant | Injected Defect | Caught By | Observed Failure |
|---|---|---|---|
| `mut1_bad_tensor` | Corrupted `.mlp.down_proj.weight` lookup in `safetensors.om` | CPU `--check-weights` | Fail-closed `rc=16` (`loaded_tensors=32`) |
| `mut2_uncen_norm` | Flipped `input_layernorm` centered `1+w` (`mode=1`) to `*w` (`mode=2`) in `decode.om` | Live GB10 Prompt 1 | Output collapsed to 16 repeated newlines `GEN_IDS=[368,368,...,368]` |
| `mut3_rope_global` | Forced `applyRope=1` on all 13 global NoPE layers (`L%4==3`) in `decode.om` | Live GB10 Prompt 1 | Diverged at generated token #3 (`[328,19669,200023,2991,...]` vs clean `[328,19669,200023,3668,...]`, 13/16 tokens changed) |

### Live Multimodal Contrastive E2E on GB10 (`FULL_WORKLOAD_GPU_PASS`, `XID_DELTA=0`)

Metadata: `workload_kind=transformer` (`multimodal_transformer`), `model=muse-glimmer-1.5-30b-nvfp4`, `payload_bytes=17401085776` (`15,670,315,656` text across Shards 1-4 + `1,730,770,120` vision in Shard 5, `2,622` total tensors), `layers=102` (`50` vision + `52` text), `D=6656`, `I=19968`, `V=202048`, `H=32`, `Hkv=2`, `W=2048`, `XID_DELTA=0` (`spark-window` `20261222T142752Z-7d6621`, `omega-realizer` lease `6c4de8252a668e85b1143c87ee462b058677d2d191020dad0ae5610227928657`, fail-closed `sudo -n dmesg` `DMESG_BASE=1948`, `XID_BEFORE=0`, `XID_AFTER=0`, `XID_DELTA=0`).

Prompt for all three arms (expanded via exact `MuseGlimmerProcessor` `<|image_start|>` `200080` + `64 x <|patch|>` `200092` + `<|image_end|>` `200081`, total `222` prompt tokens):
`"What is the main color of this image? Answer in one short sentence."`

| Arm | Input (`224x224` -> `8x8` = `64` vis tokens) | Vision Encode | Text Prefill / Decode | Verbatim Final Answer & Token IDs |
|---|---|---|---|---|
| Contrastive Red (`--image`) | Solid vivid red `(255,0,0)` P6 PPM (`fnv32=0x49900d1e`, `all_rms=0.999953`) | `encode_ms=695` (`vis_ms=4500` incl. cold Shard-5 load `3281 ms`) | `11.15 tok/s` (`19899 ms`) / **`10.56 tok/s`** (`53` tok, `4921 ms`, `EOS_EOT(200008)`) | `The main color of this image is red.` (`GEN_IDS` tail: `...,200023,954,3081,2911,323,544,3371,373,4242,26,200008`; `LEFTOVER_TMP=0`) |
| Contrastive Blue (`--image`) | Solid vivid blue `(0,0,255)` P6 PPM (`fnv32=0x7e8c8a1b`, `all_rms=0.999917`) | `encode_ms=721` (`vis_ms=2647` incl. warm Shard-5 load `1387 ms`) | `11.18 tok/s` (`19851 ms`) / **`10.59 tok/s`** (`66` tok, `6134 ms`, `EOS_EOT(200008)`) | `The main color of this image is blue.` (`GEN_IDS` tail: `...,200023,954,3081,2911,323,544,3371,373,10950,26,200008`; `LEFTOVER_TMP=0`) |
| Negative Control (`--embed-in`) | Zeroed `64 x 6656` f32 embeddings (`1,703,936`-byte zero file) | N/A (precomputed zeros) | `11.15 tok/s` (`19902 ms`) / `10.55 tok/s` (`71` tok, `6633 ms`, `EOS_EOT(200008)`) | `The main color of this image is black.` (`GEN_IDS` tail: `...,200023,954,3081,2911,323,544,3371,373,7958,26,200008`; visual color signal lost as expected) |

### M5B Multimodal Negative Controls & Mutation Self-Checks (5/5 Caught)

| Control / Mutant | Injected Condition | Caught By | Observed Outcome |
|---|---|---|---|
| `neg1_patch_under` | `--embed-in` 3 rows vs 2 explicit `<|patch|>` tokens | Pre-GPU `gcValidateVisPrompts` | Fail-closed `rc=18` (`patch_tokens=2 embed_rows=3`) |
| `neg2_patch_over` | `--embed-in` 3 rows vs 4 explicit `<|patch|>` tokens | Pre-GPU `gcValidateVisPrompts` | Fail-closed `rc=18` (`patch_tokens=4 embed_rows=3`) |
| `neg3_bad_embed_sz` | `--embed-in` file not aligned to `26624` bytes | `gdLoadVisEmbedFile` | Fail-closed `rc=17` (`failed to load vision embeddings file`) |
| `neg4_mutex_flags` | Both `--image` and `--embed-in` passed together | `gcParseArgs` | Fail-closed `rc=2` (`--image and --embed-in are mutually exclusive`) |
| `mut5_offbyone_nvis` | Mutated `gtTokApplyImageSpan` to emit `nVis - 1` `<|patch|>` tokens | Pre-GPU `gcValidateVisPrompts` | Fail-closed `rc=18` (`patch_tokens=2 embed_rows=3`); restored clean |
