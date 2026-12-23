# TensorFold + Omega 3-Way Foundation Receipt (2026-12-22)

Defaults: workload_kind=transformer model=qwen4-35b-a3b layers=40 tokens=512 payload_bytes=60165780266 xid_delta=0 XID_DELTA=0

## What This Unlocks for You

Running the exact same 35B MoE model (`qwen4-35b-a3b`) three ways on one DGX Spark GB10 gives you three distinct production options backed by measured hardware evidence:

- **Drop-in bit-exact Omega plugin (Arm B vs Arm A, `fp8-block128`):** You can turn on Pure Seeded-OM-2 Live Arboris inside TensorFold (`--backend omega`) with zero output drift: 100% bit-identical `token_sha` and `content_sha256` across every single probe in `m3-arm-b`, `b1`, and `b2` (10/10 probes each), steady `22.4%` Live Arboris hit rate (`observe=32632 predict=32673 hits=58489 total=260552`), and essentially flat clean throughput vs stock TensorFold (`p0_128` mean decode `33.99` vs `33.75` tok/s, `+0.7%`; `p0_512` `34.95` vs `35.15`, `-0.6%`; 4-stream wall aggregate E2E `50.42` vs `52.70` tok/s; load `92.0 s` vs `94.0 s`).
- **Sovereign Zero-CUDA engine (Arm C, `NVFP4`):** You can drop the CUDA runtime completely and run a static Pure Seeded-OM-2 binary (`qwen4-35b-nvrm --nvfp4`) that cold-boots in **`52.0 s`** (`-44.7%` vs `94.0 s`), hits **`45.51` tok/s** mean 1-stream `p0_128` decode (`+34.8%` vs `33.75`) and **`40.78` tok/s** `p0_512` decode (`+16.0%` vs `35.15`), and produces coherent technical prose (`unique_4gram_x1000=808..944`). Tradeoffs: `4`-stream wall aggregate E2E (`512 / wall_s`) is `38.34` tok/s vs Arm A/B `50.42..52.70` tok/s, `q4-pfx` caching was active, `cached_tokens` / `token_sha256` are omitted from JSON, and `c1` / `c4` showed non-deterministic output drift.
- **Tamper-proof supply chain:** Any 1-bit flip in the lock root, compiled Omega unit, object file, or static library fails closed (`exit 108 / 106 / 106 / 106`).

> **Mandatory honesty & fairness disclosures (read before comparing numbers):**
> 1. **Different quantizations:** Arm A and Arm B serve `qwen4-35b-a3b-fp8` (`fp8-block128`, safetensors `60165780266` bytes). Arm C serves `qwen4_moe_text` via `qwen4-35b-nvrm --nvfp4` (`NVFP4`: FP4 E2M1 + FP8 E4M3 block-16, 4.5 bpw, `qwen4_nvfp4.omnv4` `22032572928` bytes). Cross-arm bit-exact `token_sha` parity applies strictly to Arm B vs Arm A.
> 2. **Cold vs warm TTFT kept separate:** Arm A and Arm B ran strictly cold (`--prompt-cache-gib 0`, `cached_tokens=0`). Arm C had `q4-pfx` prefix caching active (`MISS` on warmup `p0_32`; `HIT slot=1 saved=51/52` on `p0_128` r1/r2/r3 giving ~22-23 ms warm TTFT; `HIT slot=0 saved=12` on `p1`/`p2`/`p0_512`). Therefore, head-to-head speed compares **decode tok/s** and **`512 / wall_s` 4-stream aggregate E2E**, while **cold `MISS` TTFT** and **warm `q4-pfx HIT` TTFT** appear in separate rows.
> 3. **Arm C telemetry, tokenization, and self-exactness drift:** `qwen4-35b-nvrm` omits `cached_tokens` (`cache_state="unverified"`) and `token_sha256`, tokenized `p1` to `53` tokens vs Arm A/B `52`, drifted inside `c1` (`2/3`: `r1=d9c6417d` vs `r2=r3=7567de70`), was `3/3` self-exact inside `c2` (`50997f21`) yet differed from `c1`, and produced `4/4` distinct hashes in `c4` on both `c1` and `c2`. (`c1` and `c2` did match on `p2`: `181948b23e01`.)
> 4. **Arm C binary provenance & stale W4 worktree defect:** `/home/drakestapleton/.local/bin/qwen4-35b-nvrm` (`1897028` bytes, static `not a dynamic executable`, built `2026-12-22 06:25`) was compiled from sibling dirty `~/omega-mv` (`feat/arboris-unified-feedback`, 16 modified `om/gpu/engine/*.om` files). Meanwhile, the clean worktree `build.sh` (`origin/main`) builds the older W4 `omega-engine` (`1bf0ab7d...`, pinned by `OMEGA_ENGINE.lock`), which loaded cleanly in M4.4 (`80 s`, `XID_DELTA=0`, `nvrm_errors_delta=0`) but FAILED coherence (`unique_4gram_x1000=123/129`) and self-exactness (`r1 != r2`, `exit=10`) because it omits `runtime_qwen4_omnv4.om`, `emit_q4_sovereign_6pack.om`, `emit_moe_omma.om`, `emit_bf16_hmma.om`, and `uPleGate`/R19/7x `rd_bar=1` fixes.
> 5. **`a2` external contention (`CONTENDED_EXACTNESS_ONLY`):** During `abba-2` (`20261222T130943Z-735016`), external process `pid=754253` (`muse-glimmer-nvrm`, `18600 MiB`, from another lane, not killed) started at `07:15:19` CST. `a2` warmup (`07:15:49`) ran clean at `34.20` tok/s (`750.8 ms`), then `a2` `p0_128_r1..c4` ran at ~half speed (`17.86-19.96` tok/s, `c4 wall=22.861 s`). **`a2` is excluded from all Arm A speed averages**, yet stayed 100% bit-exact (`exact_ok=1`, matching `token_sha` and `content_sha256`).

## Workload Scope and Verdict

- verdict: FULL_WORKLOAD_GPU_PASS
- workload_kind: transformer
- model: qwen4-35b-a3b
- layers: 40
- tokens: 512
- payload_bytes: 60165780266
- xid_delta: 0
- XID_DELTA=0

Note: Arm A/B safetensors total `60165780266` bytes (`fp8-block128`); Arm C `qwen4_nvfp4.omnv4` instant-boot slab cache totals `22032572928` bytes (`NVFP4`). All `spark-window` runs returned `XID_DELTA=0` (`sudo -n dmesg` `NVRM: Xid` count = 0).

## Revision, Platform, and Binary Provenance

- **Host:** DGX Spark (`spark-b87b`, Linux `aarch64`, NVIDIA GB10, driver `580.173.02`)
- **Model architecture:** `qwen4_moe` / `qwen4_moe_text` (`num_hidden_layers=40`, `hidden_size=2048`, `num_experts=256`, `num_experts_per_tok=8`)
- **Isolated worktree commits (main `/home/drakestapleton/omega-mv` and existing `evidence/` untouched):**
  - `TensorFold` branch `feat/omega-backend`: `05640f579c208b7807b575ae4abdd717832f3f5b` (base `6e6305b384`, 17 files: `zig/build/product.zig`, `zig/src/families/qwen4/cuda_safetensors_experts.zig`, `zig/src/server/{cli,main,omega_backend}.zig`, `vendor/tensorfold-omega/*`)
  - `omega-mv` worktree branch `feat/tensorfold-omega-3way`: `42c5043db062cc1e232b0c5771f4e6872a037779` (prior `cdf8b7d38`, 1 file: `om/gpu/engine/cli.om`)
- **Plugin lock chain (`TensorFold/vendor/tensorfold-omega/TF_OMEGA.lock`):**
  - `FORMAT=TF_OMEGA_LOCK_V1`, `UNIT_NAME=tf_omega_unit`, `ABI_VERSION=2`, `PROFILE=OM-2`
  - `SOURCE_OM_SHA256`: `f0dfedb4b3367a0c7f09d95d902be9cc12b1ce6edfaaf38afdd71f5d47d1341b`
  - `OMC_SHA256`: `7a1069718f5cefff5affae888a74d5b0514619864b59a9bec27673bedf931b19`
  - `EGP3_SHA256`: `a383788c926d987d8262be7e8fcdc7689d60e18fdd293cbb1afd643d79771ae1`
  - `UNIT_BIN_SHA256`: `0300985f9ab57bc1784639e9bf722ee08f7598291d3b112b4397b3c6065028ef` (`16636` bytes)
  - `CHAIN_ROOT_SHA256`: `17637eb042d96158d33973f78812e96c1cb9d153c3c9ebfac55bd5459f4c8131`
- **Engine lock (`TensorFold/vendor/tensorfold-omega/OMEGA_ENGINE.lock`):**
  - Pins worktree W4 `omega-engine`: `1bf0ab7d1deb40207e4b769014ddf997b931420c9fedb3ac74ec371f92426298` (pending `build.sh` unification)

| Artifact | Role / Precision | SHA-256 |
|---|---|---|
| `bin/arm-a/tensorfold-native` | Arm A stock TensorFold 1.4.8 (`fp8-block128`) | `dbc38a4cf334bc8513f2ff057e62cae4b3752973bdd4431fb34c6b1b0d45248c` |
| `bin/arm-a/libclef_cuda.so` | Arm A CUDA library | `02e842453468830783c37f9ff596cb323c5c430ec059aabd42d6640ee777c373` |
| `bin/arm-b/tensorfold-native` | Arm B unified `-Dfatbins -Domega=true` (`--backend omega`) | `5e14f50f91d1914d4f839f1fdc21eddb636b94ee6a3ab5d63baf737fd9fc306c` |
| `bin/arm-c/tensorfold-native` | Arm C launcher (`--backend omega-foundation`, M4.4 W4 test) | `5e14f50f91d1914d4f839f1fdc21eddb636b94ee6a3ab5d63baf737fd9fc306c` |
| `omega-mv/build/omega-engine/omega-engine` | Superseded worktree W4 static engine (M4.4 defect) | `1bf0ab7d1deb40207e4b769014ddf997b931420c9fedb3ac74ec371f92426298` |
| `/home/drakestapleton/.local/bin/qwen4-35b-nvrm` | Arm C Zero-CUDA `NVFP4` static engine (`1897028` bytes, sibling dirty `~/omega-mv`) | `d6a3ee251e1cad988acc8906b8845e218d1200060d6a91c21d7520713a5d0b7c` |
| `omega-mv/bridge/tensorfold-omega/bench/out/tf_abba_bench` | Pure-OM-2 HTTP exactness & mutation harness | `a887dc35b9d1c7812eb8287a6f72ecf65933f9e49fb56497ecb9fbe71512c066` |
| `chat_template.jinja` | Official Qwen chat template | `33d8fe1cbc49b3320af4afe54b00b9cb14dbf26745e2284fa601bbf46eb958e0` |

## 3-Way Interleaved ABBA Benchmark (A1 -> B1 -> C1 -> C2 -> B2 -> A2)

All numbers below are MEASURED on DGX Spark GB10 inside exclusive `spark-window` leases and verified directly from copied raw JSONs under `raw/m5-abba/`. 4-stream aggregate E2E throughput is computed as `512 / (wall_us / 1e6)` (never summing staggered per-stream decode rates).

### Headline Clean Comparison (`a1` vs mean `b1/b2` vs mean `c1/c2`; `a2` excluded from speed)

| Metric | Arm A (`a1`, `fp8-block128`) | Arm B (mean `b1`/`b2`, `fp8-block128` + Omega) | Arm C (mean `c1`/`c2`, `NVFP4` Zero-CUDA) |
|---|---:|---:|---:|
| Load time (s) | 94.0 | 92.0 (`88` / `96`) | 52.0 (`50.77` / `50.27` ready ms) |
| Cold `MISS` TTFT (ms) | 767.2 (`p0_128` r1..r3); 779.8 (warmup) | 740.8 (`b1` 730.8, `b2` 750.9) | 1110.0 (warmup `MISS` `1021.0` / `1199.0`) |
| Warm `q4-pfx HIT` TTFT, `p0_128` (ms) | N/A (cold only) | N/A (cold only) | 22.5 (`c1` 22.3, `c2` 22.7; `saved=51/52`) |
| 1-stream `p0_128` mean decode (tok/s) | 33.75 (`33.53..33.92`) | 33.99 (`+0.7%` vs A1) | 45.51 (`+34.8%` vs A1) |
| 1-stream `p1_128` decode (tok/s) | 37.37 (`ptok=52`) | 37.64 (`ptok=52`) | 40.27 (`ptok=53`, `saved=12/53`) |
| 1-stream `p2_128` decode (tok/s) | 36.71 (`ptok=46`) | 36.55 (`ptok=46`) | 38.22 (`ptok=46`, `saved=12/46`) |
| 1-stream `p0_512` decode (tok/s) | 35.15 (`e2e 33.49`) | 34.95 (`-0.6%` vs A1) | 40.78 (`+16.0%` vs A1; `saved=12/52`) |
| 4-stream `p0_128` wall (s) | 9.716 | 10.179 (`9.680` / `10.677`) | 13.357 (`13.174` / `13.540`) |
| 4-stream aggregate E2E (`512 / wall_s`, tok/s) | 52.70 | 50.42 (`52.89` / `47.95`) | 38.34 (`38.87` / `37.81`; sync decode `51.76` excl. prefill) |
| Live Arboris hit rate (%) | N/A | 22.4% (`b1` and `b2` identical) | 40.3% to 44.2% (per-probe range) |
| Token-ID SHA-256 parity vs Arm A | Reference (10/10) | 10/10 bit-exact (`b1` & `b2`) | N/A (`token_sha256` omitted; `NVFP4`) |
| Internal self-exactness (`p0_128` r1/r2/r3) | 3/3 | 3/3 (`b1` & `b2`) | `c1`: 2/3 (`r1 != r2=r3`); `c2`: 3/3 (differs from `c1`) |
| Coherence (`unique_4gram_x1000`) | 792 to 896 | 792 to 896 | 808 to 944 |
| `XID_DELTA` | 0 | 0 | 0 |

### Per-Arm Verified Raw Results (`a1`, `b1`, `c1`, `c2`, `b2`, `a2`)

| Arm | Status | Load (s) | `p0_128` dec (tok/s) | `p0_128` e2e (tok/s) | `p0_128` TTFT (ms) | `p1` dec (tok/s) | `p2` dec (tok/s) | `p0_512` dec / e2e (tok/s) | `c4` wall (s) / `agg_wall` | Arboris | Self-exact / Parity |
|---|---|---:|---|---|---|---|---|---|---|---:|---|
| `a1` | CLEAN | 94 | 33.53 / 33.92 / 33.81 | 28.15 / 28.38 / 28.21 | 758.0 / 764.2 / 779.5 (cold) | 37.37 | 36.71 | 35.15 / 33.49 | 9.716 / 52.70 | N/A | 3/3 / Ref |
| `b1` | CLEAN | 88 | 35.12 / 34.34 / 33.94 | 29.38 / 29.05 / 28.51 | 739.6 / 705.9 / 746.9 (cold) | 37.92 | 36.86 | 35.58 / 33.87 | 9.680 / 52.89 | 22.4% | 3/3 / 10/10 exact |
| `c1` | CLEAN | 52 | 44.56 / 43.25 / 47.15 | 44.42 / 43.13 / 46.97 | 22.0 / 22.0 / 23.0 (HIT 51/52) | 40.17 | 36.01 | 39.49 / 37.12 | 13.174 / 38.87 (sync 52.76) | 40.3..43.8% | 2/3 / N/A (`c4` 4/4 distinct) |
| `c2` | CLEAN | 52 | 42.47 / 47.49 / 48.14 | 42.35 / 47.31 / 47.95 | 22.0 / 23.0 / 23.0 (HIT 51/52) | 40.36 | 40.42 | 42.08 / 39.60 | 13.540 / 37.81 (sync 50.76) | 40.5..44.2% | 3/3 / N/A (`c4` 4/4 distinct) |
| `b2` | CLEAN | 96 | 33.47 / 33.64 / 33.46 | 28.21 / 28.29 / 28.08 | 742.7 / 749.1 / 760.8 (cold) | 37.35 | 36.25 | 34.33 / 32.77 | 10.677 / 47.95 | 22.4% | 3/3 / 10/10 exact |
| `a2` | `CONTENDED_EXACTNESS_ONLY` | 95 | 18.14 / 17.92 / 17.86 | 16.36 / 15.07 / 15.12 | 822.1 / 1408.5 / 1353.7 (cold) | 19.96 | 19.32 | 18.84 / 17.93 | 22.861 / 22.40 | N/A | 3/3 / 10/10 exact |

Note on `c1`/`c2` `p0_128` cold TTFT: only warmup (`p0_32`) was a true `q4-pfx MISS` (`1021.0 ms` in `c1`, `1199.0 ms` in `c2`); `p1`/`p2`/`p0_512` saved `12` prefix tokens (`841.0`/`829.0`/`847.0 ms` in `c1`, `873.0`/`727.0`/`776.0 ms` in `c2`).
Note on `a1`/`b1`/`b2` `c4` decode rates: requests queued slightly inside the 4-lane scheduler (e.g. `a1` per-stream decode `14.43..19.70` tok/s), so aggregate throughput uses `512 / wall_s` (and `max_e2e` across streams: `a1=53.53`, `b1=53.73`, `b2=48.64`, `c1=39.32`, `c2=38.24`). Arm C's 4 streams ran lockstep (`c1`: `13.19 x 4 = 52.76` decode-only tok/s; `c2`: `12.69 x 4 = 50.76` decode-only tok/s, excluding prefill).

### Reference Token-ID SHA-256s (Matched Across `m2-arm-a`, `m3-arm-b`, `a1`, `b1`, `b2`, `a2`)

- `p0` 128-tok: `4f7d550bcb44613227ccdf8a19b89085cd33ad05d7e008c2fee2ac36032189cb` (content `bfdd718c20c8b49220212b9e19e11a3f088e671f11541cc69da9cd85bac6286a`)
- `p1` 128-tok: `7a20df302514290fe761b5b4cbcee1411e8e3b46acea445db0e4a7e0b1fbcd3a` (content `1d38506ec3c818f5d2d5ba65d57ca8360da7e84e126f69b19accb9c93cb709ff`)
- `p2` 128-tok: `ef12d0c871f5937378c71fa7d28829dd6af071f737cc8d51e515e462b0db6cc2` (content `33383eac383cc18361e407a498d77540664d13645748d7253cb9d54d9e08022f`)
- `p0` 512-tok: `0c8c42d43190e0a192fe6f5d3bd3e8e229b48e3db01ae0554015356614989ed6` (content `fd985830b78d471e8a2a36ddb9178f6d8a3db767460a0368b0e3e1904c8c0411`)

## Spark-Window Receipts and Driver Telemetry

All copied under `raw/spark-receipts/`.

| Stage | Receipt File | Window ID | Duration (s) | Exit | `XID_DELTA` | `nvrm_errors_delta` | Notes |
|---|---|---|---:|---:|---:|---:|---|
| M2 Arm A | `2026-12-22-tf-omega-m2-a.json` | `20261222T121943Z-adffb2` | 266.118 | 0 | 0 | 0 | `p0_128` 34.69-34.84, `p0_512` 24.16, `c4` wall 16.361 s (`31.29` agg) |
| M3.4 Arm B | `2026-12-22-tf-omega-m3-b.json` | `20261222T125014Z-40533f` | 162.535 | 0 | 0 | 27 | 10/10 bit-exact; `c4` wall 9.614 s (`53.25` agg); transient UMA `_memdescAllocInternal`/`kgrctxAllocMainCtxBuffer` `NV_ERR_NO_MEMORY` retries at `06:52:05-06`, 0 Xids |
| M4.4 Arm C W4 | `2026-12-22-tf-omega-m4-c.json` | `20261222T125458Z-010aa9` | 91.185 | 10 | 0 | 0 | FAIL (retained): stale `build.sh` W4 `u4=123/129`, `r1 != r2` (`31.52`/`31.59` dec tok/s) |
| M4.4 Arm C NVFP4 | `2026-12-22-tf-omega-m4-c-nvfp4.json` | `20261222T125906Z-df0eb2` | 108.219 | 0 | 0 | 0 | Coherent (`u4=810..944`), `p0_128` 42.97-48.41, `c4` wall 13.070 s (`39.17` agg); `r1 != r2/r3` drift |
| M5 ABBA 1 (`A1->B1->C1`) | `2026-12-22-tf-omega-abba-1.json` | `20261222T130227Z-4add85` | 410.324 | 0 | 0 | 1 | 2x transient `_memdescAllocInternal NV_ERR_NO_MEMORY` at `07:06:15-16`, 0 Xids |
| M5 ABBA 2 (`C2->B2->A2`) | `2026-12-22-tf-omega-abba-2.json` | `20261222T130943Z-735016` | 464.312 | 0 | 0 | 0 | Clean `c2`/`b2`; `a2` contended by external `pid=754253` `muse-glimmer-nvrm` starting `07:15:19` CST |

Note: `dmesg` `NV_ERR_OBJECT_NOT_FOUND` entries at `07:09:40` and `07:18:37` occurred between exclusive windows, outside `abba-1` and `abba-2`. Post-run check confirmed `omega-router :18090` healthy/`idle`, `:18091` DOWN, and zero stray `tensorfold-native`, `qwen4-35b-nvrm`, or `omega-engine` processes.

## Negative Controls, Lock Tamper Gates, and Mutation Self-Check

### Fail-Closed 1-Bit Lock Tamper Controls (`tf_lock_verify` on isolated temp copies)

| Control | Target Tampered | Expected Exit | Observed Exit | Output / Status |
|---|---|---:|---:|---|
| baseline | Untampered vendor lock + artifacts | 0 | 0 | `TF_OMEGA_VERIFY PASS chain_root=17637eb0...` |
| `lock_chain_root_1bit` | 1-bit flip in `CHAIN_ROOT_SHA256` | 108 | 108 | `TF_OMEGA_VERIFY REFUSED code=108` (PASS) |
| `unit_bin_1bit` | 1-bit flip at byte 16 of `tf_omega_unit.bin` | 106 | 106 | `TF_OMEGA_VERIFY REFUSED code=106` (PASS) |
| `static_lib_1bit` | 1-bit flip at byte 64 of `libtf_omega_native.a` | 106 | 106 | `TF_OMEGA_VERIFY REFUSED code=106` (PASS) |
| `unit_obj_1bit` | 1-bit flip at byte 64 of `tf_omega_native.o` | 106 | 106 | `TF_OMEGA_VERIFY REFUSED code=106` (PASS) |

### Host Verification and Mutation Self-Check

| Check / Mutant | Output | Result |
|---|---|---|
| `tf_abba_bench --self-test` | `sha256=2/2 cache_state=5/5` | PASS |
| `tf_abba_bench --mutate-test` | `caught=5/5` (`tok_1hex`, `content_1byte`, `cache_missing`, `cache_neg`, `cache_over`) | PASS |
| `tf_lock_verify verify` | `chain_root=17637eb042d96158d33973f78812e96c1cb9d153c3c9ebfac55bd5459f4c8131` (9/9 hashes match) | PASS |
| `ldd omega-engine` & `ldd qwen4-35b-nvrm` | `not a dynamic executable` | PASS |
| `cli.om` `ecShaKiv` | `72/72` FIPS 180-4 constants (`bad=0`) | PASS |

## Non-Blocking Audit Notes and Remaining Work

- `cuda_safetensors_experts.zig` static `om_ext.{pinned,alloc_tried,pending,pending_n}` assume single-thread dispatch plus per-step stream sync.
- `omega_backend.zig` falls back to the worktree `omc` path when `OMEGA_OMC` is unset.
- Unify worktree `om/gpu/engine/build.sh` with `runtime_qwen4_omnv4.om` and Sovereign 6-Pack so `OMEGA_ENGINE.lock` pins a clean-tree NVFP4 build instead of the superseded W4 build.
- Emit `token_sha256` and `cached_tokens` from `qwen4-35b-nvrm` and eliminate `c1` `r1 != r2/r3` and `c4` stream self-exactness drift before claiming deterministic parity.
- Re-run a clean `a2` if a balanced 2x Arm A speed pair is needed for publication (`a1` + `m2-arm-a` are the clean Arm A runs in this bundle).

## Bundled Files

- `RECEIPT.md` (this file)
- `raw/m5-abba/{a1,b1,c1,c2,b2,a2}/*.json` (48 raw JSONs: 8 per arm including `p0_32_warmup.json`)
- `raw/m2-arm-a/*.json`, `raw/m3-arm-b/*.json`, `raw/m4-arm-c-w4/*.json`, `raw/m4-arm-c-nvfp4/*.json` (13 pre-ABBA raw JSONs)
- `raw/spark-receipts/2026-12-22-tf-omega-*.json` (7 spark-window receipts, including early failed M2 attempt `2026-12-22-tf-omega-m2.json`, `exit=4`, retained honestly)
- `SHA256SUMS.txt` (verify with `cd docs/evidence/tensorfold-omega-3way-20261222 && sha256sum -c SHA256SUMS.txt`)
