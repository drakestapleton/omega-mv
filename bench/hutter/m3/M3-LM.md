<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# Milestone 2 (Hutter M3): Compact Neural Wikipedia Subword Predictor Loop

This milestone adds a live, cooperative Pure Seeded OM-2 neural language-model training loop ([m3_lm_run.sh](m3_lm_run.sh)) backed by Zero-CUDA Blackwell SM121 BF16 training (`train/forge/gb10_runner.om`), an independent Pure-OM `OLLMCK03` FNV-1a verifier and block-32 `Q4_0` quantizer ([m3_lm_eval.om](m3_lm_eval.om)), and a zero-axiom Evidentia `OMEV02` combined-MDL proof ([m3_mdl_cost.evp](m3_mdl_cost.evp)).

## What this unlocks

Pure context-mixing (`m2_codec.om` at `1.93 MB` on `m10`) runs out of semantic headroom on long Wikipedia prose. This loop continuously trains an ultra-compact **15.83M-parameter 8-layer looped-core `OLLMCK03` subword Transformer** directly on disjoint `enwik9` slices using polite 5-minute cooperative `spark-window` + `atlas-vault` GB10 leases, quantizes every checkpoint to **8.5 MiB (`Q4_0`, 4.5 bpw)**, and admits promotions only when **honest combined MDL (`q4_weight_bytes + merges_bytes + projected_1gb_stream_bytes`)** strictly drops with `0` NaN skips and `xid_delta=0`.

## Components (`bench/hutter/m3/`)

- [m3_mdl_cost.evp](m3_mdl_cost.evp): Zero-axiom Evidentia `OMEV02` proof of combined MDL (`stream_bits + 8*(q4_bytes + merges_bytes)`, zero-model identity, 1-byte overhead, strict `+1` bit accept/reject boundaries, merge-byte cost).
  - Positive replay (`evidentia_kernel_v2 --verify-v2 --no-axioms`): `OMEV02_KERNEL_V2_PASS profile=1 decls=16 slab_merkle_root=8404819cfbcb3101d431772b9e1fa38bcae80b8f02b681be4c28e1c5db36d9ea payload_sha256=0bee19e41e69363e768ce8ac43b8edab1c26960da26d9631f808f335d5844b22 kernel_sha256=a660e71cdff2f96a90afdcac826ab643e9eb45d270e970b9facb5808020f60dc axiom_mask=0`.
  - Negative control (`8 -> 9` in `M3.mul8`): `OMEV02_KERNEL_V2_REJECT rc=76`.
- [m3_lm_eval.om](m3_lm_eval.om): Pure Seeded OM-2 `OLLMCK03` (`144 B` header + `24*P` `f64` payload) FNV-1a verifier (`rc=61` on mismatch/truncation), block-32 symmetric `Q4_0` quantizer (`18 B`/block, `OMQ4` binary format with FNV-1a footer), and exact 1 GB `enwik9` combined-MDL admission gate (`bpb_micro * 125 + q4_bytes + merges_bytes`).
- [m3_lm_run.sh](m3_lm_run.sh): Cooperative `tmux omega-hutter-m3-lm` supervisor (`/home/drakestapleton/work/hutter-m3-lm-live/`, `PAUSE`/`STOP` controls, `taskset -c 6-7 nice -n 10` on CPU prep/eval, 5-min `spark-window` + `atlas-vault` leases, 180 s cooldown between bursts so `omega-hutter-rsi` and `omega-mp3-rsi` keep running smoothly).

## Disjoint Wikipedia split (zero overlap with `m10` or `sep` during training)

- `train_wiki.txt` (`33,560,057 B` -> `14,170,506` tokens, framed at `</page>` with NUL): 8 MiB slices from offsets `12 MiB`, `95 MiB`, `190 MiB`, `381 MiB`.
- `held_wiki.txt` (`2,097,689 B` -> `911,047` tokens): exact concatenation of the 4 unseen `sep` slices (`50M, 350M, 650M, 950M`).
- Native Pure-OM Wikipedia BPE (`ollm bpefit` 4,096 vocab): `merges_wiki4096.bin` = `15,384 B`.

## First live cooperative GB10 burst (`FULL_WORKLOAD_GPU_PASS`, `workload_kind=training`, `payload_bytes=8906368`, `xid_delta=0`)

- Window: `2026-12-21T13:27:45Z` `CLAIM` to `13:29:41Z` `RELEASE` (`holder=agy-hutter-m3-lm`, `lane_job=hutter-m3-lm`, `xid_delta=0`, `:18090` `HTTP=200`).
- Training throughput: **1,500 steps in `106 s` (`57,962 tok/s`, `nan_skips=0`, `seal_bytes=1402`, `tamper_rc=61`)**.
- Unseen `enwik9` `sep` evaluation curve: step `0` `5.779138 bpb` -> step `500` `2.799105 bpb` -> step `1000` `2.447139 bpb` -> step `1500` **`2.266467 bpb`** (`loss=3.270190`).
- Promoted Round 1 artifact: `champion.omq4` = **`8,906,368 B`** (`40 + 494,798 * 18`, `ck_fnv=b43409ea284aee08`), projected 1 GB `enwik9` combined MDL = `292,230,127 B` (`8,906,368 + 15,384 + 283,308,375`).
- Note on standalone vs blended compression: a raw 4,096-vocab BPE Transformer at step 1,500 is still early (`2.266 bpb` standalone vs `m2_codec.om`'s `1.545 bpb` on `m10`), and blending its neural logits into `m3_codec.om` as a mixer feature is the natural follow-on once `omega-hutter-m3-lm` converges further.
- Cooperative coexistence verified on `~/handoffs/BOARD.md`: 14 seconds after `omega-hutter-m3-lm` released GB10 (`13:29:41Z`), `omega-hutter-rsi` cleanly claimed and released its 2-second burst (`13:29:55Z` to `13:29:57Z`, `xid_delta=0`). `omega-mp3-rsi` stayed untouched and reached `accepted=27` (`pages=561,906`).

## M3.1 fixes & measured `Q4_0` quantization loss (2026-12-21)

- **`m3_lm_run.sh` `best.ck` promotion + `state.env` persistence:** Folded Spark's live `state.env` restore/save (`latest.ck` header offset `72` fallback) and fixed checkpoint selection so the loop scores and promotes `run/best.ck` (lowest `FORGE_EVAL ... best=1` line in `forge.log`) while keeping `run/latest.ck` as the continuous resume checkpoint. Previously `m3_lm_run.sh` promoted `run/latest.ck` (in Round 19 that dropped step `21,000` at `1.403653 bpb` in favor of step `21,863` at `1.415321 bpb`, leaving `-0.0117 bpb` / `~1.46 MB` projected on 1 GB on the table).
- **`m3_lm_eval.om` IEEE-754 `f16` RNE + subnormals and `dequant` subcommand:** Replaced truncating, subnormal-flushing `f64_to_f16_pos` with round-to-nearest-even and subnormal support down to `2^-24`, added exact `f16_to_f64_pos`, and added fail-closed 2-pass `m3_lm_eval dequant <src_template.ck> <in.omq4> <out.ck>` (verifies `OMQ4` header, trailing FNV-1a, exact EOF, and source `OLLMCK03` FNV-1a before writing output; tamper/trailing-byte negative controls return `rc=61` with no output file created).
- **Apples-to-apples `Q4_0` quantization check on Spark (`snap_best.ck` step `21,863`, `15,833,472` params, `ollm eval` 4 windows of `held_wiki.tok`):**
  - `UNQUANT` (`f64` weights, `380 MB` ckpt): `loss_micro=2,697,619`, **`bpb_micro=1,612,154` (`1.612154 bpb`)**.
  - `Q4_OLD` (truncated `f16`, no subnormals, `8,906,368 B`, `q4_fnv=74bf3a4f24de45df`): `loss_micro=2,726,616`, **`bpb_micro=1,629,484` (`1.629484 bpb`)** (`+0.017330 bpb`, `+1.07%`).
  - `Q4_NEW` (RNE `f16` + subnormals, `8,906,368 B`, `q4_fnv=81d78a03b789df7a`): `loss_micro=2,726,809`, **`bpb_micro=1,629,599` (`1.629599 bpb`)** (`+0.017445 bpb`, `+1.08%`).
  - Honest note: on this single 4-window sample, `Q4_NEW` is `+0.000115 bpb` (`0.007%`) noisier than `Q4_OLD` while removing systematic downward truncation bias and preserving tiny scales `< 2^-14`. Symmetric block-32 `Q4_0` costs only `~+0.017 bpb` (`~+2.17 MB` projected on 1 GB `enwik9`) while shrinking weights to `8.91 MB`.
- **Standalone vs `m2_codec.om` progress (Round 19, `21,863` steps, `16` promotions):** Unseen `enwik9` `sep` dropped from `2.266467 bpb` (Round 1) to `1.415321 bpb` (Round 19 `latest.ck`, `proj_enwik9_total_b=185,836,877 B`; Round 19 intra-burst `best.ck` hit `1.403653 bpb`). That is already `~0.40 bpb` ahead of `m2_codec.om` on the same `sep` slices (`~1.812 bpb`).

## Verification

- `omega-inspector scan bench/hutter/m3/m3_lm_eval.om`: `CLEAN` (`rc=0`, `functions=36`, `reg_over=0`, `err16_syntax=0`, `err11_ambig=0`).
- `m3_lm_eval selftest`: `M3_LM_EVAL_SELFTEST PASS checks=7` (Apple M2 `a64macos` and Spark ARM64 `omc`).
- `sh -n bench/hutter/m3/m3_lm_run.sh`: PASS.
- `dequant` negative controls on Spark: 1-byte tamper `rc=61` (`EXISTS=NO`); 1-byte trailing append `rc=61` (`EXISTS=NO`).
- Real checkpoint test (`champ_22.9m_p26_c994.ck`, `22,914,432` params): `q4_bytes=12,889,408`, `ck_fnv=586c9238ea8a6887`.
- **Rule 24 mutation self-check (`6/6 KILLED`):**
  1. `omit_weight_cost`: dropped `q4_b` in `mdl_admit` -> caught by `selftest` (`rc=13`).
  2. `f16_no_rne`: disabled RNE rounding in `f64_to_f16_pos` -> caught by `selftest` (`rc=14`).
  3. `f16_drop_subnormal`: flushed `e < -14` to `0` -> caught by `selftest` (`rc=16`).
  4. `bad_dequant_bias`: shifted nibble bias `u - 8` -> `u - 7` -> caught by `selftest` (`rc=17`).
  5. `corrupt_ck_fnv`: flipped 1 byte in `OLLMCK03` payload -> rejected by `m3_lm_eval score` (`rc=61`).
  6. `bad_evp_mdl`: mutated `8 -> 9` in `M3.mul8` -> rejected by `evidentia_kernel_v2` (`rc=76`).

## M4 Tier 2b: Strictly Causal Q4_0 Neural Fusion (2026-12-21)

- **Pure Seeded OM-2 files added (`omac.om` and `omac_rsi.om` untouched):**
  - `bench/hutter/m3/m3_lm_probs.om`: strictly causal BPE-to-byte neural predictor (`OMNP01` wire format, DFS-ordered prefix-sum marginalization over the BPE trie, `p_stop` weighted by strictly-causal `mp_start_cnt`/`mp_start_tot` token-start prior, exact `omac_neural` `squash`/`stretch` binary-search table, `mx - 16.0` `fexp` cutoff, bulk per-window `mapread`, `H`/`D`/`verify-causal`/`oracle` modes; `omega-inspector scan`: `CLEAN`, `rc=0`, `functions=33`, `spill_regs=0`, `err16_syntax=0`, `err11_ambig=0`).
  - `bench/hutter/omkc/omac_neural.om`: derived from `omac_rsi.om` with `XFORM_XML=0`, `XFORM_CASE=0`, `XFORM_DICT=0`, `MAGIC_OMAC=1313754447` (`OMNN`), online-adaptive `nn_w[2048]` (init `1024`) + `nn_wb[256]` (init `0`), and `e`/`d`/`dl` lockstep CLI modes (`omega-inspector scan`: `CLEAN`, `rc=0`, `functions=117`, `reg_over=0`, `err16_syntax=0`).
- **Weights & vocab source:** dequantized `champion.omq4` (`8,906,368 B`, `15,833,472` params, `q4_fnv=2af2c94a303e8320`, `out_fnv=1f94b04d052c8e1c`) + `merges_wiki4096.bin` (`15,384 B`).
- **GPU scope:** `FULL_WORKLOAD_GPU_PASS` (`workload_kind=transformer`, `payload_bytes=8906368`, `m3_lm_probs D` on physical GB10, `XID_DELTA=0`).

### Verification & Negative Controls

- **Strict causality (post-patch CPU `H`, `held1k.bin`, `flip_pos=256`):** `CAUSALITY_STRICT_PASS flip_pos=256 diffs_before=0 diffs_after=2002` (`56 s`).
- **Bit-exact `H == D` parity (`held1k.bin`, `439` tokens, `3` windows):**
  - CPU `H`: `M3_LM_PROBS_PASS mode=H bytes=1024 tokens=439 windows=3 neural_bpb_micro=3529201` (`50.349 s`).
  - GB10 `D`: `M3_LM_PROBS_PASS mode=D bytes=1024 tokens=439 windows=3 neural_bpb_micro=3529200` (`2.283 s`, `XID_DELTA=0`).
  - `cmp /tmp/m4/h1k_h_post.omnp /tmp/m4/h1k_d_post.omnp`: `H1K_PARITY=EXACT`.
- **Standalone lockstep FIFO decode (`omac_neural dl` + `m3_lm_probs oracle`, zero access to `held1k.bin` or `.omnp`):** `STANDALONE_DEC_PASS` (`1,024 B`, `885 B` archive, bit-exact `cmp`).
- **Rule 24 mutation self-check (`3/3 KILLED`):**
  1. `MUT1_FUTURE_LEAK`: introduced 1-byte lookahead -> caught by `verify-causal` (`rc=71`, `diffs_before=1`).
  2. `MUT2_CRC_CORRUPT`: flipped 1 bit in `h4k_nn.omnn` -> rejected (`rc=18`).
  3. `MUT3_NN_ZERO`: zeroed neural channel weight -> collapsed to exact `nn=OFF` size (`2,091 B == 2,091 B`).

### Compression & Honest Combined MDL

| Corpus | Method | Stream Bytes | bpb | Delta vs `nn=OFF` | Projected 1 GB Total MDL | Status |
| :--- | :--- | ---: | ---: | ---: | ---: | :--- |
| `held4k.bin` (`4,096 B`) | `omac_neural nn=OFF` | `2,091` | `4.0840` | baseline | - | verified |
| `held4k.bin` (`4,096 B`) | `omac_neural nn=Q4_0` | `1,688` | `3.2969` | `-403 B` (`-19.3%`) | - | `H4K_CMP=EXACT`, `WALL_D_4K_S=2.374s` |
| `sep` (`2,097,689 B`) | `omac_rsi` (XML/CASE/DICT) | `425,284` | `1.621914` | - | `202,739,300 B` | baseline |
| `sep` (`2,097,689 B`) | `omac_neural nn=OFF` (no xform) | `429,019` | `1.636159` | baseline | `204,519,831 B` | baseline |
| `sep` (`2,097,689 B`) | `champion.omq4` standalone | - | `2.758102` | - | - | `neural_bpb_micro=2758102` |
| `sep` (`2,097,689 B`) | `omac_neural nn=Q4_0` (no xform) | **`392,493`** | **`1.496859`** | **`-36,526 B` (`-8.51%`)** | **`196,029,088 B`** | `SEP_CMP=EXACT`, `XID_DELTA=0` |
| `m10` (`10,000,000 B`) | `omac_rsi` (XML/CASE/DICT) | `1,895,766` | `1.516613` | - | - | baseline |
| `m10` (`10,000,000 B`) | `omac_neural nn=OFF` (no xform) | `1,924,622` | `1.539698` | baseline | - | baseline |
| `m10` (`10,000,000 B`) | `omac_neural nn=Q4_0` | - | - | - | - | `NOT_RUN` (proj. `~264 s` GB10 > `120 s` cap) |

- Exact `sep` timings (`910,643` tokens, `7,114` windows): `WALL_D_SEP_S=55.319s`, `WALL_SEP_ENC_S=67.647s`, `WALL_SEP_DEC_S=51.940s`. Both `sep_off.omnn` and `sep_nn.omnn` used the identical extracted policy (`sep_off.pol`, `sha256=f943b5b4a787ab621b2fdd2d43bbe023c001de4f3d46d0df5eae7b8e5ed970af`).
- Honest 1 GB `enwik9` combined MDL includes full sidecar weights: `round(392,493 * 1e9 / 2,097,689) + 8,906,368 (Q4_0) + 15,384 (merges) = 196,029,088 B`, saving **`-8,490,743 B`** net vs `nn=OFF` (break-even `~512 MB`) and **`-6,710,212 B`** net vs `omac_rsi` (break-even `~571 MB`).
- Note on `sep` vs `omac_rsi`: `omac_neural nn=Q4_0` beats `omac_rsi` by **`-32,791 B` (`-7.71%`)** on unseen `held_wiki.txt` even without MediaWiki XML/case/dictionary transforms. Combining `nn=Q4_0` with `omac_rsi` transforms is a natural follow-on.

## M5a, M5b & M6: Exact Chunking, `BF16` Batching, `omac_neural_v2`, Transforms & Clean `m10` (`2026-12-22`)

What this unlocks: fixing an out-of-batch `og[6]` GPU bound (`16 -> 64`), upgrading the neural predictor to exact `bpe.om` continuation with `BF16` (`B`) mode, adding reversible `slice`/`slice-join`, and tuning the online neural mixer (`omac_neural_v2`) cuts `m10` (`10,000,000 B`) cleanly to **`1,693,825 B` (`1.355060 bpb`)** and unseen `sep` (`2,097,689 B`) to **`359,634 B` (`1.371544 bpb`)**, a **`-22.37 MB`** net projected 1 GB win over M3 `omac_rsi`.

- **Build & components added (legacy `omac.om`, `omac_rsi.om`, and `omac_neural.om` left untouched):**
  - [build.sh](build.sh): reproducible pure-OM-2 builder (`sh -n`: PASS; builds `m3_lm_probs`, `omac_neural`, `omac_neural_v2`, `omac_xform_neural`).
  - [m3_lm_probs.om](m3_lm_probs.om): exact `bpe.om` greedy chunking (`mp_walk_bpe`, `mp_ch_encode_pending`), prefix-matched `m1` context batching (`mp_push_qm`), causal `p_stop` (`thr_milli=500`), `BF16` (`B`) mode, `put og 6 MP_QCAP` (`64`) before `ggopen` matching `data.om` (`16384 = 64 * 256` `obx`/`oby`), `slice` / `slice-join` (`mp_sync_obs` bound `25,000,000`), and `xform*` byte-projected transform modes (`omega-inspector scan`: `CLEAN`, `rc=0`, `functions=83`, `edges=234`, `max_regs=63`, `spill_regs=0`).
  - [../omkc/omac_neural_v2.om](../omkc/omac_neural_v2.om): neural mixer `v2` adding rolling neural calibration signals over [../omkc/omac_neural.om](../omkc/omac_neural.om) (`omega-inspector scan`: `CLEAN`, `rc=0`, `functions=117`, `spill_regs=14`, `err16_syntax=0`).
  - [../omkc/omac_xform_neural.om](../omkc/omac_xform_neural.om): reversible MediaWiki `(1,0,0)` XML and `(1,1,1)` XML+case+dict fused neural codec with `ex100`/`ex111`/`dx`/`dlx`/`xdump` (`omega-inspector scan`: `CLEAN`, `rc=0`, `functions=118`, `spill_regs=14`, `err16_syntax=0`).
- **Weights & GPU scope:** dequantized `OLLMCK03` (`champ_q4.ck`, `sha256=18c2950a7af88520a03d8296d4b22353143d38574f104fe06e6422ce8cf70682`, from `8,906,368 B` `Q4_0`, `15,833,472` params) + `merges_wiki4096.bin` (`15,384 B`). `FULL_WORKLOAD_GPU_PASS`, `workload_kind=transformer`, `payload_bytes=8906368`, `XID_DELTA=0`.

### Clean Post-Fix Verification & Negative Controls

- **Bit-exact `H == D` parity (`held64.bin`, `29` tokens, `1` window):** CPU `H` (`neural_bpb_micro=3451039`) vs GB10 `D` (`neural_bpb_micro=3451038`, `gpu_ms=435`), `H64_PARITY_FINAL=EXACT`.
- **Bit-exact `slice` + `slice-join` (`held4k.bin` `B/500`):** whole `0..4096` (`gpu_ms=988`, `neural_bpb_micro=2311391`) vs `slice 0..2048` (`gpu_ms=666`) + `slice 2048..4096` (`gpu_ms=502`) + `slice-join`, `SLICE_H4K_FINAL=BIT_EXACT`, `omac_neural_v2` **`1,597 B`** (`H4K_V2_FINAL_CMP=EXACT`, vs `nn=OFF` `2,091 B`).
- **Strict causality (`diffs_before=0` on all 3 paths):**
  - Raw `held1k.bin` `D` (`flip_pos=256`): `CAUSALITY_STRICT_PASS flip_pos=256 diffs_before=0 diffs_after=2627`.
  - Xform `(1,0,0)` `h4k_xf100.bin` `B/500` (`flip_pos=256`): `CAUSALITY_STRICT_PASS flip_pos=256 diffs_before=0 diffs_after=23765`.
  - Xform `(1,1,1)` `h4k_xf111.bin` `B/500` (`flip_pos=256`): `CAUSALITY_STRICT_PASS flip_pos=256 diffs_before=0 diffs_after=23509`.
- **Reversible transforms (`xform-check-dec`):** `SEP_DEC100_FINAL=EXACT`, `SEP_DEC111_FINAL=EXACT`, `M10_DEC100_FINAL=EXACT`, `M10_DEC111_FINAL=EXACT`.
- **Standalone FIFO lockstep decode (`held64.bin`, `(1,1,1)` `omac_xform_neural dlx` + `m3_lm_probs xform-oracle`):** `LOCKSTEP_FIFO_FINAL=EXACT`.
- **Rule 24 mutation self-check (`4/4 KILLED`):**
  1. `MUTANT_1_TAMPER_V2` & `MUTANT_1_TAMPER_OX`: 1-byte tamper in `.omnn` -> rejected `rc=15`.
  2. `MUTANT_2_WRONG_MASK`: `xform-check-dec 1` on mask-`7` file -> rejected `rc=56`.
  3. `MUTANT_2B_PROBS_DESYNC_DX`: 2-byte corrupt `.omnp` in `dx` -> rejected `rc=13`.
  4. `MUTANT_3_CAUSAL_LEAK`: 1-byte future peek in `xf_emit_inline` -> `CAUSALITY_STRICT_FAIL flip_pos=32 diffs_before=2 diffs_after=340`, `rc=71`.

### Clean Results & Honest Combined MDL (`champion.pol`)

| Corpus | Method & Flags | Stream Bytes | bpb | Delta vs `nn=OFF (0,0,0)` | Proj. 1 GB Total MDL | Status |
| :--- | :--- | ---: | ---: | ---: | ---: | :--- |
| `sep` (`2,097,689 B`) | `omac_neural_v2 nn=OFF (0,0,0)` | `428,670` | `1.634828` | baseline | `204,353,458 B` | baseline |
| `sep` (`2,097,689 B`) | `omac_xform_neural nn=OFF (1,0,0)` | `425,386` | `1.622303` | `-3,284 B` | `202,787,925 B` | baseline |
| `sep` (`2,097,689 B`) | `omac_xform_neural nn=OFF (1,1,1)` | `425,048` | `1.621014` | `-3,622 B` | `202,626,795 B` | baseline |
| `sep` (`2,097,689 B`) | `omac_xform_neural (1,1,1) B/500` | `392,922` | `1.498495` | `-35,748 B` | `196,233,599 B` | `SEP_OX111_CLEAN_CMP=EXACT`, `gpu_ms=194043` |
| `sep` (`2,097,689 B`) | `omac_xform_neural (1,0,0) B/500` | `365,427` | `1.393637` | `-63,243 B` | `183,126,317 B` | `SEP_OX100_CLEAN_CMP=EXACT`, `gpu_ms=409920` |
| `sep` (`2,097,689 B`) | `omac_neural (v1) (0,0,0) B/500` | `361,883` | `1.380121` | `-66,787 B` | `181,436,839 B` | `SEP_V1_CLEAN_CMP=EXACT`, same `.omnp` |
| `sep` (`2,097,689 B`) | **`omac_neural_v2 (0,0,0) B/500`** | **`359,634`** | **`1.371544`** | **`-69,036 B` (`-16.10%`)** | **`180,364,707 B`** | `SEP_V2_CLEAN_CMP=EXACT`, `gpu_ms=465891` |
| `m10` (`10,000,000 B`) | `omac_neural_v2 nn=OFF (0,0,0)` | `1,924,448` | `1.539558` | baseline | `192,444,800 B` | baseline |
| `m10` (`10,000,000 B`) | `omac_xform_neural nn=OFF (1,0,0)` | `1,914,287` | `1.531430` | `-10,161 B` | `191,428,700 B` | baseline |
| `m10` (`10,000,000 B`) | `omac_xform_neural nn=OFF (1,1,1)` | `1,894,627` | `1.515702` | `-29,821 B` | `189,462,700 B` | matches M3 `omac_rsi` |
| `m10` (`10,000,000 B`) | `omac_neural (v1) (0,0,0) B/500` | `1,708,593` | `1.366874` | `-215,855 B` | `179,781,052 B` | `M10_V1_CLEAN_CMP=EXACT`, `enc=204s`, `dec=234s` |
| `m10` (`10,000,000 B`) | **`omac_neural_v2 (0,0,0) B/500`** | **`1,693,825`** | **`1.355060`** | **`-230,623 B` (`-11.98%`)** | **`178,304,252 B`** | `M10_V2_CLEAN_CMP=EXACT`, `enc=203s`, `dec=229s` |
| `m10` (`10,000,000 B`) | `omac_xform_neural (1,0,0)/(1,1,1) B/500` | - | - | - | - | `NOT_RUN` (`(0,0,0)` won on `sep` A/B) |

- **Exact 4-slice `m10` `B/500` (`160,000,016 B` joined `OMNP01`, `XID_DELTA=0`):**
  - Slice `0..3,333,334`: `neural_bpb_micro=2197828`, `WALL=884s`, `gpu_ms=762330`.
  - Slice `3,333,334..5,555,556`: `neural_bpb_micro=2167488`, `WALL=575s`, `gpu_ms=492686`.
  - Slice `5,555,556..7,777,778`: `neural_bpb_micro=2184948`, `WALL=576s`, `gpu_ms=491239`.
  - Slice `7,777,778..10,000,000`: `neural_bpb_micro=2195816`, `WALL=579s`, `gpu_ms=495247`.
- **Why raw `(0,0,0)` `omac_neural_v2` outperforms `(1,0,0)` and `(1,1,1)` under `M3-LM`:** Under `nn=OFF`, reversible XML/case/dict transforms shorten the stream and improve context mixing; under `M3-LM` `B/500`, raw bytes align natively with `merges_wiki4096.bin` (`root_bpb ~ 1.2`), whereas synthetic XML shortcut bytes and `<dict>` codes split space-prefixed BPE words (`2.66`/`5.20 bpb`), giving raw `(0,0,0)` `omac_neural_v2` a `-5,793 B` lead over `(1,0,0)` and `-33,288 B` lead over `(1,1,1)` on `sep`.
- **Projected 1 GB `enwik9` net savings (`+8,921,752 B` sidecars included):** `m10` `omac_neural_v2` (`178,304,252 B`) saves **`-14.14 MB`** net vs `(0,0,0)` `nn=OFF` and **`-11.16 MB`** net vs `omac_rsi` M3 (`189,462,700 B`); unseen `sep` `omac_neural_v2` (`180,364,707 B`) saves **`-22.37 MB`** net vs M3 `omac_rsi` (`202,739,300 B`) and **`-15.66 MB`** net vs M4 (`196,029,088 B`).
