# TensorFold + Omega 3-Way Foundation v3 Receipt (2026-12-22)

Defaults: workload_kind=transformer model=qwen4-35b-a3b layers=40 tokens=512 payload_bytes=60165780266 xid_delta=0 XID_DELTA=0

## What This Unlocks for You

On the exact same DGX Spark GB10 running `qwen4-35b-a3b`, our clean-tree Pure Seeded-OM-2 Zero-CUDA engine (`Arm C`, `qwen4-35b-nvrm`, static binary with zero CUDA runtime dependencies) now beats stock CUDA TensorFold 1.4.8 (`Arm A`) across **every measured cold metric**, with **100% deterministic repeatability** across both interleaved ABBA v3 sessions (`c1 == c2`) and **zero new Xid faults** (`97->97`) on every verified window:

- **+73.9% faster single-user decode:** **`62.02 tok/s`** mean `p0_128` (`c1=61.64`, `c2=62.40`; peak `63.97 tok/s`) vs Arm A **`35.66 tok/s`** (and **`+22.1%`** vs v2 Arm C `50.80 tok/s`).
- **-44.7% faster cold first token:** **`383.8 ms`** mean cold `MISS` TTFT vs Arm A **`693.6 ms`** (and **`-25.6%`** vs v2 `516.2 ms`); warm `q4-pfx HIT` (`c2_pfx`, separate) drops repeated-prefix TTFT to **`16.0 ms`** (`64.01 tok/s`, `cached_tokens=51`, `hit == miss`).
- **+57.1% faster 512-token decode:** **`58.38 tok/s`** mean `p0_512` (`c2=61.38 tok/s`) vs Arm A **`37.17 tok/s`** (and **`+21.3%`** vs v2 `48.14 tok/s`).
- **+19.1% faster 4-stream batch serving:** **`7.733 s`** cold `c4` wall (**`66.21 tok/s`** aggregate wall E2E, `83.44` lockstep sync decode) vs Arm A **`9.212 s`** (`55.58` aggregate wall E2E, **`-16.1%`** wall time; **`-9.9%`** vs v2 `8.586 s`).
- **Fast cold/warm boot:** `c1` loaded in **`45 s`** (`43477 ms`, cold page cache) and `c2` loaded in **`20 s`** (`18388 ms`, warm page cache), mean **`32.5 s`** vs Arm A/B **`83.0 s`**.
- **Zero-drift Omega plugin on CUDA FP8 (Arm B vs Arm A):** Turning on Pure Seeded-OM-2 Live Arboris inside TensorFold (`--backend omega`, thread-safe `om_ext` + advisory `cuMemPrefetchAsync_v2` hook) stays **20/20 bit-identical** to stock TensorFold, holds a steady **`22.4%`** Live Arboris hit rate, and tracks stock speed closely (`p0_128` `35.05` vs `35.66`, `-1.7%`; `c4` wall `9.244 s` vs `9.212 s`, `+0.4%`).
- **Mechanical guardrails & tamper locks:** Every register operand is statically bounded (`<62`, 64-bit pair `<61`, 128-bit dst `<59`), `op 49/50` (`LDS`/`STS`) reject silent non-zero immediates at emit time, and 1-bit lock tampers fail closed (`exit 100 / 106 / 108 / 10`).

> **Mandatory honesty & boundary disclosures (read before citing numbers):**
> 1. **Precision boundary:** Arm A and Arm B serve `qwen4-35b-a3b-fp8` (`fp8-block128`, safetensors total `60165780266` bytes). Arm C serves `qwen4_moe_text` via `qwen4-35b-nvrm --nvfp4` (`sm121-zero-cuda-nvfp4`: FP4 E2M1 + FP8 E4M3 block-16, 4.5 bpw, `qwen4_nvfp4.omnv4` `22032572928` bytes). Cross-arm bit-exact `token_sha` parity applies strictly to Arm B vs Arm A; Arm C is 100% deterministic with itself across `c1` and `c2`.
> 2. **Rounding boundaries inside Arm C:** B=1 cold default (`--no-prefix-cache`, `--mtp` off) gives `2d66367a...`; warm prefix-cache ON (`c2_pfx`, keeps `sysEnd` split) gives `09e26859...` (`hit == miss`); B=4 (`c4`) gives `29ecac68...` (`8/8` exact); opt-in `--mtp` (`M=4` fused verify) gives `0beee9e5...`. Differences stem from B=1 GEMV vs B=4 OMMA/HMMA accumulation order and the `sysEnd` prefill split boundary.
> 3. **Historical `Xid 13` disclosure (`v3-M3 pass 1` only):** During development, reverted `v3-M3 pass 1` (`7f35504c...`) hit `Xid 13: Out Of Range Register` (97 Xid lines, `R62/R63` collision with SM121 `B0` convergence barrier inside experimental `kid 84`; see `## Historical Failed Runs (Retained)` below). Both `kid 83/84` were reverted under the 2-strike rule and replaced by mechanical `qEmitRaw` guards (`<62` + `op 49/50 imm=0`). Every subsequent window recorded zero new Xid faults (`97->97`).
> 4. **Driver retry & contention archive notes:** `abba-v3-1` and `abba-v3-clean-a2` recorded `nvrm_errors_delta=0` and `XID_DELTA=0`. In `abba-v3-2`, `c2`, `c2_pfx`, and `b2` ran completely uncontended (`apps-pre/post` empty), while `a2` was contended by `omega-router` `gpu_pid=2822860` (`29096 MiB`, `nvrm_errors_delta=1` benign `_memdescAllocInternal NV_ERR_NO_MEMORY` retry, `0` Xids); that contended `a2` was archived under `raw/m5v3-abba/a2-contended-pid2822860/` (still exact `4f7d550b...`) and replaced by clean uncontended `abba-v3-clean-a2` (`nvrm_errors_delta=0`).
> 5. **Arm B advisory UMA prefetch fallback:** `cuMemPrefetchAsync_v2` returned `rc=1` on GB10 non-managed/UMA allocations and fell back gracefully on a single shot (`OMEGA_PREFETCH_UNSUPPORTED rc=1 fallback=noop_advisory`; `prefetch_issued=1 prefetch_ok=0 prefetch_noop=1` in both `b1` and `b2`).
> 6. **Prior v1 & v2 bundles preserved:** `docs/evidence/tensorfold-omega-3way-20261222/` (`c7a4f23ef`) and `docs/evidence/tensorfold-omega-3way-v2-20261222/` (`e786eec49`) remain untouched.

## Workload Scope and Verdict

- verdict: FULL_WORKLOAD_GPU_PASS
- workload_kind: transformer
- model: qwen4-35b-a3b
- layers: 40
- tokens: 512
- payload_bytes: 60165780266
- xid_delta: 0
- XID_DELTA=0

Note: Arm A/B FP8 safetensors total `60165780266` bytes; Arm C `qwen4_nvfp4.omnv4` instant-boot slab cache totals `22032572928` bytes. All verified ABBA v3 and clean v3-M3 windows recorded `XID_DELTA=0` (`97->97`, baseline `97` from reverted `v3-M3 pass 1`).

## Historical Failed Runs (Retained)

- verdict: FAIL
- XID_DELTA=97 (strictly on reverted `v3-m3-prefill-c4`, binary `7f35504c...`, window `20261222T162851Z-b510d0`, `exit=25`, `nvrm_errors_delta=98`)
- **Root cause:** Experimental `uGdnStepCausal8` (`kid 84`) used `R62`/`R63`, reserved for SM121 `B0` convergence barrier under 64-reg QMD. Both `kid 83/84` were reverted under the 2-strike rule and replaced by mechanical `qEmitRaw` register-bounds (`<62`, 64-bit pair `<61`, 128-bit dst `<59`) and `op 49/50 imm=0` guards.
- Also retained honestly as non-pass development runs (all `0` new Xids): `v3-m3-prefill-c4-v2` (`44cd5ae5...`, `u4=263` prefill corruption) and `v3-m3-clean` (`56f62a2e...`, 5 `rd_bar=1` address-register WAR hazards, `B8D_COUNT=4`).

## Revision, Platform, and Binary Provenance

- **Host:** DGX Spark (`spark-b87b`, Linux `aarch64`, NVIDIA GB10, driver `580.173.02`)
- **Model architecture:** `qwen4_moe` / `qwen4_moe_text` (`num_hidden_layers=40`, `hidden_size=2048`, `num_experts=256`, `num_experts_per_tok=8`)
- **Worktree commit chains (main `/home/drakestapleton/omega-mv` and existing `evidence/` untouched):**
  - `omega-mv` (`feat/tensorfold-omega-3way`): HEAD `818436f8acf83a279eb179689e57ecdaedd57ca1` (`v3-M3`); chain: `721f38909` (`v2 M4`) -> `e786eec49` (`v2` receipt) -> `9f92c115d` (`v3-M2`) -> `818436f8a` (`v3-M3`).
  - `TensorFold` (`feat/omega-backend`): HEAD `9ca0730299a155ef1d6033ef98eb829e96693290` (`v3-M3` lock); prior `c33b2f938` (`v2 M4C` lock).

| Artifact | Role / Precision | SHA-256 |
|---|---|---|
| `bin/arm-a/tensorfold-native` | Arm A stock TensorFold 1.4.8 (`fp8-block128`) | `dbc38a4cf334bc8513f2ff057e62cae4b3752973bdd4431fb34c6b1b0d45248c` |
| `bin/arm-b/tensorfold-native` | Arm B unified `-Dfatbins -Domega=true` (`--backend omega`) | `9de662b19b754f4e9b16ba53740758f825269d78d1a1ccad5191218fe01f5080` |
| `bin/arm-c/tensorfold-native` | Arm C launcher (`--backend omega-foundation`, verifies locks) | `9de662b19b754f4e9b16ba53740758f825269d78d1a1ccad5191218fe01f5080` |
| `omega-mv/build/omega-engine/qwen4-35b-nvrm` | Arm C clean-tree static Pure-OM-2 Zero-CUDA engine (`sm121-zero-cuda-nvfp4`) | `ebed612ae29bcf1b6e58e1734651d1c2bdec9198dcb8feda14e3df4318e5d271` |
| `TensorFold/vendor/tensorfold-omega/OMEGA_ENGINE.lock` | Locks `qwen4-35b-nvrm` SHA-256 (fail-closed `exit 106`) | `b4641960d50bf40d2e11d0b035ce33fbf11d8ef0e93433147aea6c5274a53efd` |
| `TensorFold/vendor/tensorfold-omega/TF_OMEGA.lock` | Locks ABI v2 plugin chain root `17637eb0...` (fail-closed `exit 108`) | `1fe5bbccf93d11e95f32dce80d7e2f6849244f91105f6a51207077389c683a3a` |

## 3-Way Interleaved ABBA v3 Benchmark (Clean Cold Apples-to-Apples)

All numbers below are MEASURED on DGX Spark GB10 inside exclusive `spark-window` leases and verified directly from copied raw JSONs under `raw/m5v3-abba/`. All three arms ran strictly cold (`cached_tokens=0`, `cache_state="cold"`, `--prompt-cache-gib 0` for A/B, `OMEGA_NO_PFX=1` for C). Fair 4-stream aggregate throughput is `agg_wall = 512 / (wall_us / 1e6)`.

### Clean Arm Means (`a1+a2` vs `b1+b2` vs `c1+c2`)

| Metric | Arm A (`fp8-block128`, stock v1.4.8) | Arm B (`fp8-block128`, +Omega ABI v2) | Arm C (`sm121-zero-cuda-nvfp4`, Zero-CUDA) |
|---|---:|---:|---:|
| Load time (s) | 83.0 (`86` / `80`) | 83.0 (`82` / `84`) | **32.5** (`45` cold / `20` warm page cache) |
| Cold `MISS` TTFT, `p0_128` (ms) | 693.6 | 703.1 (`+1.4%`) | **383.8 (`-44.7%`)** |
| Warm `q4-pfx HIT` TTFT (`c2_pfx`, separate) | N/A | N/A | **16.0** (`64.01 tok/s`, `cached_tokens=51`, `hit==miss`) |
| 1-stream `p0_128` mean decode (tok/s) | 35.66 | 35.05 (`-1.7%`) | **62.02 (`+73.9%`)** |
| 1-stream `p1_128` mean decode (tok/s) | 39.42 (`ptok=52`) | 39.26 (`ptok=52`) | **59.14 (`ptok=52`)** |
| 1-stream `p2_128` mean decode (tok/s) | 38.54 (`ptok=46`) | 37.77 (`ptok=46`) | **58.60 (`ptok=46`)** |
| 1-stream `p0_512` mean decode (tok/s) | 37.17 | 36.66 (`-1.4%`) | **58.38 (`+57.1%`)** |
| 4-stream `c4` wall (s) | 9.212 | 9.244 (`+0.4%`) | **7.733 (`-16.1%`)** |
| 4-stream `agg_wall` (`512 / wall_s`, tok/s) | 55.58 | 55.38 | **66.21 (`+19.1%`)** |
| 4-stream `sdec` (staggered A/B; lockstep C) | 71.13 | 70.99 | **83.44** (`82.88` / `84.00`) |
| Live Arboris hit rate (%) | N/A | 22.4% (`b1` & `b2` identical) | 41.1% to 45.4% (per-probe) |
| Parity / repeatability | 20/20 ref exact | 20/20 bit-exact vs Arm A | 6/6 `p0_128`, 8/8 `c4`, 2/2 `p1/p2/p0_512` |
| Coherence (`unique_4gram_x1000`) | 792 to 896 | 792 to 896 | 818 to 888 |
| `Xid delta` (`97->97`) | 0 | 0 | 0 |

### Per-Arm Verified Raw Detail (All 6 Clean Arms + `c2_pfx` Warm Check)

| Arm | Load (s) | `p0_128` dec (tok/s) | `p0_128` TTFT (ms) | `p1_128` dec / TTFT | `p2_128` dec / TTFT | `p0_512` dec / e2e | `c4` wall (s) / `agg_wall` | `c4` `sdec` | Exact |
|---|---:|---|---|---|---|---|---|---:|---|
| `a1` | 86 | 35.52 / 35.62 / 35.61 | 691.8 / 689.7 / 688.9 | 39.29 / 698.4 ms | 38.33 / 605.1 ms | 37.06 / 35.34 | 9.233 / 55.45 | 70.97 | 10/10 ref |
| `a2` | 80 | 35.74 / 35.72 / 35.78 | 697.5 / 694.2 / 699.2 | 39.56 / 698.1 ms | 38.75 / 606.0 ms | 37.27 / 35.56 | 9.191 / 55.71 | 71.30 | 10/10 ref |
| `b1` | 82 | 35.63 / 35.42 / 35.45 | 691.5 / 694.8 / 689.7 | 39.49 / 693.1 ms | 38.44 / 594.6 ms | 36.96 / 35.25 | 9.231 / 55.46 | 70.91 | 10/10 = A |
| `b2` | 84 | 35.22 / 33.84 / 34.74 | 695.2 / 729.8 / 717.8 | 39.03 / 700.3 ms | 37.10 / 601.2 ms | 36.36 / 34.63 | 9.258 / 55.30 | 71.07 | 10/10 = A |
| `c1` | 45 | 57.33 / 63.97 / 63.62 | 378.0 / 384.0 / 379.0 | 55.38 / 377.0 ms | 53.99 / 357.0 ms | 55.37 / 53.25 | 7.764 / 65.94 | 82.88 | 10/10 = C2 |
| `c2` | 20 | 61.77 / 63.05 / 62.37 | 395.0 / 387.0 / 380.0 | 62.90 / 386.0 ms | 63.21 / 359.0 ms | 61.38 / 58.73 | 7.702 / 66.48 | 84.00 | 10/10 = C1 |
| `c2_pfx` | warm | `miss` 58.41 / `hit` 64.01 | `miss` 445.0 / `hit` 16.0 | N/A | N/A | N/A | N/A | N/A | `hit==miss` (`cached=51`) |

### Reference Token-ID SHA-256s

- **Arm A == Arm B (`fp8-block128`, 20/20 each):** `p0_128=4f7d550bcb44613227ccdf8a19b89085cd33ad05d7e008c2fee2ac36032189cb`, `p1_128=7a20df302514290fe761b5b4cbcee1411e8e3b46acea445db0e4a7e0b1fbcd3a`, `p2_128=ef12d0c871f5937378c71fa7d28829dd6af071f737cc8d51e515e462b0db6cc2`, `p0_512=0c8c42d43190e0a192fe6f5d3bd3e8e229b48e3db01ae0554015356614989ed6`.
- **Arm C v3 (`sm121-zero-cuda-nvfp4`, `c1 == c2` across all probes):**
  - `p0_128` (`6/6`): `2d66367a572954bba4980876409cc0655163a02a07c8bfc45ebdff48ba697aa0` (`u4=818`)
  - `p1_128` (`ptok=52`, `2/2`): `0ff85b8e5c998b9718edd4c1234e315e7886fff511b0d383788e178a3676196c` (`u4=871`)
  - `p2_128` (`ptok=46`, `2/2`): `ad120da55f05e10c9c5d17da56045f7ef9cd5085c3b770089487ff19b5e7ccc1` (`u4=853`)
  - `p0_512` (`2/2`): `a0ffa82735f39d935d2b27e900a3aa7563b1cfd0b9001b2242f6022be5c26e1a` (`u4=818`)
  - `c4` (`8/8`): `29ecac68f24e1bb03287ab71509c688d2666c216db1d9c72e2906de0d569d291` (`u4=888`)
  - `c2_pfx` (`miss == hit`, `cached=51`, `reused`): `09e26859e7be541d5287802e29e90d6f6f34b44ed33a388e1d4f3dd5a08d1ca4` (`u4=876`)

## Full `v1 -> v2 -> v3` Progression & `[PROF]` Breakdown

### `v1 -> v2 -> v3` Arm C Progression (Zero-CUDA, Cold Unless Noted)

| Stage / Binary | Load (s) | Cold TTFT (ms) | `p0_128` dec (tok/s) | `p0_512` dec (tok/s) | `c4` wall (s) / `agg_wall` | Outcome |
|---|---:|---:|---:|---:|---:|---|
| v1 W4 defect (`1bf0ab7d...`) | 80 | 574.0 | 31.52 / 31.59 | N/A | N/A (`exit=10`) | FAIL (`r1 != r2`, `u4=123/129`) |
| v1 dirty `nvfp4` (`d6a3ee25...`) | 52 | 1110.0 (warm `22.5`) | 45.51 | 40.78 | 13.357 / 38.34 | `c1` 2/3, `c4` 4/4 distinct |
| v2 M5 ABBA (`cf15a31e...`, `--mtp` off) | 20 | 516.2 | 50.80 | 48.14 | 8.586 / 59.63 | 6/6 `a75b8e75...`, 8/8 `859ec6a8...` |
| v3-M2 `pass3b` (`756dca3c...`, `9f92c115d`) | 20 | 436 to 444 | 64.64 (`r2..r5`) | 57.92 (`404` EOS) | 7.790 / 65.72 | 7/7 `89ad286b...`, 8/8 `64342525...` |
| **v3 M5 ABBA (`ebed612a...`, `818436f8a`)** | **45 cold / 20 warm** | **383.8 (`-25.6%` vs v2)** | **62.02 (`+22.1%` vs v2)** | **58.38 (`+21.3%` vs v2)** | **7.733 / 66.21 (`-9.9%` vs v2)** | **6/6 `2d66367a...`, 8/8 `29ecac68...`** |

### `[PROF]` Stage Breakdown Before/After (us, Measured on GB10)

| Stage / Run | `B1_unified_total` | `topk_sw` | `HC_L1_inj` | `GDN_L1_conv_step` | `B8_pfx_total` | `B4_dec_total` | Key Note |
|---|---:|---:|---:|---:|---:|---:|---|
| `v3-m1-profile` pass 1 (`679810ce...`) | 19401 | N/A | N/A | 56 | 57686 | 54159 | Baseline before v3-M2 |
| `v3-m1-profile` pass 2 (`--b1-omma`) | 24478 | N/A | N/A | 57 | 57993 | 54125 | `-20.7%` throughput; **ruled out** |
| `v3-m2-b1` (`c3791899...`) | 18678 | 84 | 22 | 57 | 56730 | 55510 | Added sub-stage profiling |
| `v3-m2-topk` (`0848a71b...`) | 15676 | **13** | 22 | 57 | 52258 | 51038 | `uRouterTopK256Core` warp-parallel 0-SMEM |
| `v3-m2-pass3` (`f23ee8d9...`) | 15670 | 13 | **9** | 53 | 51875 | 50152 | Retained intermediate (`X`-major + `uHcInjSplit`) |
| `v3-m2-pass3b` (`756dca3c...`, `9f92c115d`) | **15177** | 13 | 9 | **42** | 51495 | **49133** | `uGdnStepCore` 2x unroll + `R39` fix |
| `v3-m3-prefill-c4` (`7f35504c...`) | FAULT | N/A | N/A | N/A | 250 | 0 | **FAIL:** `Xid 13` (`R62/R63` in `kid 84`, +97 Xid lines) |
| `v3-m3-prefill-c4-v2` (`44cd5ae5...`) | 14998 | 13 | 9 | 43 | 50104 | 49102 | **FAIL:** `u4=263` prefill corruption (`kid 83/84` reverted) |
| `v3-m3-clean` (`56f62a2e...`) | 15081 | 13 | 9 | 42 | 50984 | 49294 | **FAIL:** 5 `rd_bar=1` WAR hazards (`B8D_COUNT=4`) |
| **`v3-m3-clean2` (`ebed612a...`, `818436f8a`)** | **15192** | **15** | **8** | **44** | **51751** | **49309** | **PASS:** `B8D=0`, `B8S5=0`, `16/16` `c4` = `29ecac68...` |

Note: `v3-m3-clean2` Step 1 ran at CPU `load1=9.31` (explaining tiny `15177 -> 15192 us` / `13 -> 15 us` variance vs `v3-m2-pass3b`).

### Engineering & RCCA Summary (`v3-M2` + `v3-M3`)

1. **Warp-parallel 0-SMEM top-K (`uRouterTopK256Core`):** cut `topk_sw` from `84 -> 13 us` (`-84.5%`).
2. **X-major NVFP4 (`kid 34/36/37`) + `uHcInjSplit` (`kid 80`) + `uHcDnSiluNv4` (`kid 73`):** cut `HC_L1_inj` from `22 -> 8-9 us` and helped cut `B4_dec_total` from `54159 -> 49309 us` (`-9.0%`).
3. **`uGdnStepCore` 2x unroll + `R39` fix:** cut `GDN_L1_conv_step` from `57 -> 42-44 us` (`-22.8% to -26.3%`).
4. **RCCA on `Xid 13` (`7f35504c...`, +97 Xid lines):** `kid 84` used `R62/R63` (reserved for SM121 `B0` convergence barrier under 64-reg QMD). Reverted `kid 83/84` under the 2-strike rule and added mechanical `qEmitRaw` register-bounds guards (`<62`, 64-bit pair `<61`, 128-bit dst `<59`, `REG_GUARD_POS_AND_NEG_CONTROL_PASS 5/5`).
5. **RCCA on `enc_d` `op 49/50` (`LDS`/`STS`) silent immediate drop + 5 `rd_bar=1` WAR hazards:** discovered `enc_d` silently drops non-zero immediates on `op 49/50`; converted all 8 in `uGdnStepCore` to explicit `qIadd` + `imm=0`, added a hard `exit 4` emit-time guard for non-zero `op 49/50` immediates, then eliminated all 5 `rd_bar=1` address-register WAR hazards using distinct registers (`c4` matched `16/16` bit-exact `29ecac68...` across split and merged packets!).
6. **Cold TTFT & `c4` wins kept in `v3-M3`:** skip `sysEnd` split under `--no-prefix-cache` (cold TTFT `436 -> 383.8 ms`), and merge `B=4` replay `20+21 -> 20` when `engDiagB8==0` (`c4` wall `7.834 -> 7.663 s` in `clean2`, `7.733 s` mean in ABBA v3).

## Spark-Window Receipts

All 10 receipts copied under `raw/spark-receipts/`.

| Stage | Receipt File | Window ID | Duration (s) | Exit | `XID_DELTA` | `nvrm_errors_delta` | Notes |
|---|---|---|---:|---:|---:|---:|---|
| `v3-m1-profile` | `2026-12-22-tf-omega-v3-m1-profile-2.json` | `20261222T155902Z-87e08a` | 81.442 | 0 | 0 | 0 | Baseline + `--b1-omma` ruled out |
| `v3-m2-topk` | `2026-12-22-tf-omega-v3-m2-topk.json` | `20261222T160951Z-824a5c` | 148.138 | 0 | 0 | 0 | `topk_sw` `84 -> 13 us` |
| `v3-m2-pass3b` | `2026-12-22-tf-omega-v3-m2-pass3b.json` | `20261222T162100Z-95be80` | 112.590 | 0 | 0 | 0 | Committed `9f92c115d` |
| `v3-m3-prefill-c4` | `2026-12-22-tf-omega-v3-m3-prefill-c4.json` | `20261222T162851Z-b510d0` | 50.629 | 25 | **97** | 98 | FAIL (retained): `Xid 13` (`R62/R63` in `kid 84`) |
| `v3-m3-prefill-c4-v2` | `2026-12-22-tf-omega-v3-m3-prefill-c4-v2.json` | `20261222T163334Z-32d667` | 201.791 | 0 | 0 | 0 | FAIL (retained): `u4=263` (`kid 83/84` reverted) |
| `v3-m3-clean` | `2026-12-22-tf-omega-v3-m3-clean.json` | `20261222T164308Z-4cf830` | 209.183 | 0 | 0 | 0 | FAIL (retained): 5 `rd_bar=1` WAR hazards |
| `v3-m3-clean2` | `2026-12-22-tf-omega-v3-m3-clean2.json` | `20261222T165020Z-ab68df` | 210.583 | 0 | 0 | 0 | PASS, committed `818436f8a` |
| ABBA v3 Session 1 | `2026-12-22-tf-omega-abba-v3-1.json` | `20261222T170108Z-661ce7` | 363.260 | 0 | 0 | 0 | Clean `a1 -> b1 -> c1` |
| ABBA v3 Session 2 | `2026-12-22-tf-omega-abba-v3-2.json` | `20261222T170734Z-5de462` | 398.526 | 0 | 0 | 1 | Clean `c2`, `c2_pfx`, `b2`; `a2` contended (archived) |
| ABBA v3 Clean `a2` | `2026-12-22-tf-omega-abba-v3-clean-a2.json` | `20261222T171814Z-f666cc` | 135.123 | 0 | 0 | 0 | Clean uncontended `a2`; `:18090` idle, `:18091` DOWN |

## Negative Controls, Tamper Gates, and Mutation Self-Check

| Control | Expected | Observed | Status |
|---|---|---|---|
| `OMEGA_OMC` unset (no fallback) | Exit `100` | `rc=100` (`OMEGA_OMC not set and .../clean/omc not found`) | PASS |
| `OMEGA_ENGINE.lock` 1-bit flip (`ebed612a...` vs `dbed612a...`) | Exit `106` | `OMEGA_ENGINE_LOCK_1BIT_RC=106` (`raw/m5v3-abba/tamper-controls.log`) | PASS |
| `TF_OMEGA.lock` `CHAIN_ROOT_SHA256` 1-bit flip | Exit `108` | `TF_OMEGA_LOCK_1BIT_RC=108` (`TF_OMEGA_VERIFY REFUSED code=108`) | PASS |
| `tf_abba_bench` 1-hex mutant | Exit `10` | `BENCH_1HEX_MUT_RC=10` (`EXACT FAIL m5v3_mut`) | PASS |
| SM121 Trap-9 control (`OMEGA_PLUGIN_READY`) | `trap9_control=OK` | `sm121_floor=6 trap9_control=OK egp3=OK` | PASS |
| `qEmitRaw` reg-bounds + `op 49/50 imm=0` guard | `5/5` | `REG_GUARD_POS_AND_NEG_CONTROL_PASS (5/5)`; 0 file violations | PASS |
| `tests/arboris/bugfix-gate.sh` | PASS | `ALL_ARBORIS_BUGFIX_GATES_PASS` | PASS |
| `check_nosync_hazards` | PASS | `NOSYNC_GATE_OK` | PASS |
| Static binary check (`ldd qwen4-35b-nvrm`) | Static | `not a dynamic executable` | PASS |

## Bundled Files

- `RECEIPT.md` (this file)
- `raw/m5v3-abba/` (all 6 clean arms JSONs + `bench.log` + `apps-{pre,post}.csv`, `c2_pfx/`, archived `a2-contended-pid2822860/`, `tamper-controls.log`, session summaries)
- `raw/v3-m1-profile/` through `raw/v3-m3-clean2/` (9 run summaries, `bin-sha256.txt`, key proof JSONs for `v3-m2-pass3b` and `v3-m3-clean2`)
- `raw/spark-receipts/` (10 `spark-window` receipts)
- `SHA256SUMS.txt` (verify with `cd docs/evidence/tensorfold-omega-3way-v3-20261222 && sha256sum -c SHA256SUMS.txt`)
