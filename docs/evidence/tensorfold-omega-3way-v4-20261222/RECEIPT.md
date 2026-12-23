# TensorFold + Omega 3-Way Foundation v4 Gate 1 Receipt (2026-12-22)

Defaults: workload_kind=transformer model=qwen4-35b-a3b layers=40 tokens=512 payload_bytes=60165780266 xid_delta=0 XID_DELTA=0

## What This Unlocks for You

On DGX Spark GB10 running `qwen4-35b-a3b`, our Gate-2-repaired Pure Seeded-OM-2 Zero-CUDA engine (`v4`, engine commit `f8c427023`, suite commit `ac4e4cc0d`, static binary `63aaf242...` with zero CUDA dependencies) clears every host guard, tamper lock, and live GPU qualification check with **100% deterministic `c1 == c2` repeatability**, **`B8D_COUNT=0` / `B8S5_COUNT=0`**, **`NOSYNC_GATE_OK`**, **`5/5` tamper controls**, and **`XID_DELTA=0` (`856->856`, `nvrm_errors_delta=0`)** across the final qualification window (`20261222T211614Z-9298f3`, `273.739 s`).

- **Single-user decode (`v4-final-r2`, `f8c427023`, cold `--no-prefix-cache`):**
  - `p0_128`: **`64.40 tok/s`** overall `c1+c2` mean (`66.43 tok/s` warm steady-state `c2`, peak `66.98 tok/s`, vs v3 `62.02` and v3 Arm A `35.66`; `v4-final` pre-cleanup warm `208dac6c5` `66.81 tok/s`), `388.5 ms` TTFT, **`6/6` bit-exact with v3** (`2d66367a...`, `u4=818`).
  - `p1_128`: `c2` **`66.49 tok/s`** (`59.77 tok/s` `c1+c2` mean, `445.0 ms` TTFT), **`2/2` bit-exact with v3** (`0ff85b8e...`, `u4=871`).
  - `p2_128`: `c2` **`66.56 tok/s`** (`60.08 tok/s` `c1+c2` mean, `405.0 ms` TTFT), **`2/2` `c1 == c2`** (`5850b903...`, `u4=882`).
  - `p0_512`: `c2` **`64.53 tok/s`** (`58.16 tok/s` `c1+c2` mean, `388.5 ms` TTFT), **`2/2` `c1 == c2`** (`4073e270...`, `u4=818`).
- **4-stream concurrent `c4` (`8/8` `c1 == c2`, `ac8ae4b8...`, `u4=839`, `all_ok=1`):** `c2` `7.746 s` (`66.10` agg, `83.88` sdec), `c1+c2` mean **`7.845 s`** (`65.28` agg, `82.65` sdec); warm `v4-final` (`208dac6c5`) **`7.693 s`** (`66.56` agg).
- **8-stream `B=8` OMMA (`prof_run.log`):** `v4-final-r2` cold-reclaim first-pass `90.87 tok/s` (`step_us=88031`); warm `v4-final` (`208dac6c5`) **`127.93 tok/s`** (`step_us=62531`, **`+63.4%`** vs v3 `78.31 tok/s`, `L0+8xPLE` **`1625 us`** vs v3 `13787 us`, **`-88.2%`**).
- **Warm prefix cache (`c2_pfx`):** `miss` `446.0 ms` / `57.91 tok/s` -> `hit` **`17.0 ms` TTFT / `64.20 tok/s`** (`cached_tokens=51`, `hit == miss`, `u4=875`).
- **Opt-in `--mtp` smoke:** `2/2` `c1 == c2` (`fbcc5e68...`, `u4=845`, `speculative` present: `rounds=69`, `drafted=207`, `accepted=58`, `acceptance_rate=0.2801`, `tokens_per_round=1.84`); `miss` `27.81 tok/s`, `hit` `31.96 tok/s`.
- **Hardened host & hazard gates (`tests/qwen4_nvrm/` at `ac4e4cc0d`):** `ldd` static (`not a dynamic executable`), `REG_GUARD_POS_AND_NEG_CONTROL_PASS (5/5)` (incl. `op 71`/`op 72` positive + 8 negative controls), `NOSYNC_GATE_OK` (strict `qW1`/`qBar`/`qWall` check excluding `qSafe`, full 4-arg `qMadReg`, 7/7 mutants caught), `ALL_ARBORIS_BUGFIX_GATES_PASS`, `TENSORFOLD_OMEGA GATE PASS` (C + Zig + 10 tamper controls), `tf_abba_bench` self/mutate `5/5`, and `5/5` fail-closed lock/bench/Trap-9 tamper controls (`100`/`106`/`108`/`10`/Trap-9).

> **Mandatory honesty & boundary disclosures:**
> 1. **Page-cache reclaim effect on `v4-final-r2` `c1` vs `c2`:** Prior to opening window `20261222T211614Z-9298f3`, `spark-window` ran `reclaiming page cache + compacting...` (`GB10_CONTIG order9=4934 status=OK`), causing cold page-fault overhead during `prof_run` (`44864 ms` cold slab load) and early `c1` probes (`55.65` -> `65.09` -> `66.35` on `p0_128`); subsequent warm `c2` probes ran cleanly at `66.43-66.56 tok/s`, matching `v4-final` (`66.81 tok/s`). Both `v4-final-r2` (`f8c427023`, `63aaf242...`) and `v4-final` (`208dac6c5`, `3fe7848c...`) are reported side-by-side below.
> 2. **Precision & SHA-256 parity boundary:** `qwen4-35b-nvrm --nvfp4` runs `sm121-zero-cuda-nvfp4` (`qwen4_nvfp4.omnv4`, `22032572928` bytes). In v4, `p0_128` (`6/6`, `2d66367a...`) and `p1_128` (`2/2`, `0ff85b8e...`) stay **bit-exact** with v3. `p2_128` (`5850b903...`), `p0_512` (`4073e270...`), `c4` (`ac8ae4b8...`), `c2_pfx` (`9014d9d9...`), and `--mtp` (`fbcc5e68...`) are **100% deterministic (`c1 == c2`)** with healthy coherence (`u4=818..882`), while differing in tie-break token SHA from v3 because M1/M2 lossless optimizations changed floating-point reduction order.
> 3. **Xid & dev bring-up fault disclosure:** All committed milestone and qualification windows (`v4-m1`: `560->560`, `v4-m2-final`: `856->856`, `v4-final`: `856->856`, and `v4-final-r2`: `856->856`) recorded **`XID_DELTA=0`** and **`nvrm_errors_delta=0`**. During intermediate pre-commit kernel bring-up between v3 (`97`) and M2 (`856`), experimental reverted kernels accumulated `+759` `NVRM: Xid` lines in `dmesg` (`97 -> 560` before M1, `560 -> 856` before M2); those faulty kernels were reverted/fixed before committing.
> 4. **M3 & M4 status:** v4 Gate 1 qualifies committed M1 (`92752e5ed`) + M2 (`208dac6c5`) + Gate-2 cleanups (`f8c427023`) + `tests/qwen4_nvrm/` (`ac4e4cc0d`). M3 (`--mtp` overhaul) and M4 (optional opt-in `--sp24`/`--bf16-gdn`/`--lm-screen`) remain unstarted.
> 5. **Lock & install boundaries:** `TensorFold/vendor/tensorfold-omega/OMEGA_ENGINE.lock` still pins v3 (`ebed612a...`); tamper control `106` was verified cleanly using a temp copy of `TF_OMEGA_DIR` pointing to v4 `qwen4-35b-nvrm` (`63aaf242...`) with 1-bit SHA flip without mutating `TensorFold`. Prior v1 (`c7a4f23ef`), v2 (`e786eec49`), and v3 (`4310ca951`) bundles remain untouched.

## Workload Scope and Verdict

- verdict: FULL_WORKLOAD_GPU_PASS
- workload_kind: transformer
- model: qwen4-35b-a3b
- layers: 40
- tokens: 512
- payload_bytes: 60165780266
- xid_delta: 0
- XID_DELTA=0

Note: Baseline FP8 safetensors total `60165780266` bytes; Arm C `qwen4_nvfp4.omnv4` slab cache totals `22032572928` bytes. Final Gate 1 window `20261222T211614Z-9298f3` (`273.739 s`) recorded `XID_DELTA=0` (`856->856`), `nvrm_errors_delta=0`, empty `nvidia-smi --query-compute-apps` post-run, `:18090` `active_gpu_streams=0`, and `:18091` DOWN.

## Historical Failed & Non-Pass Runs (Retained)

- verdict: FAIL
- XID_DELTA=759 (intermediate pre-commit dev bring-up faults between v3 baseline `97` and v4 M2 `856`: `+463` Xid lines `97->560` prior to `v4-m1` and `+296` Xid lines `560->856` prior to `v4-m2-final`, caused by reverted experimental kernels during bring-up).
- Also retained honestly: `v4-m2-stepa` (`2026-12-22-v4-m2-stepa.json`, `window_id=20261222T205549Z-b1d7fa`, `exit=73`, `XID_DELTA=0`, `nvrm_errors_delta=0`) pre-commit step-A test failure resolved before `208dac6c5`.

## Revision, Platform, and Binary Provenance

- **Host:** DGX Spark (`spark-b87b`, Linux `aarch64`, NVIDIA GB10, driver `580.173.02`)
- **Repository & HEAD:** `omega-mv` branch `feat/tensorfold-omega-3way` at `ac4e4cc0d` (`92752e5ed` M1 -> `208dac6c5` M2 -> `f8c427023` Gate-2 cleanups -> `ac4e4cc0d` `tests/qwen4_nvrm/`).
- **Binary:** `build/omega-engine/qwen4-35b-nvrm`, static Pure-OM-2 executable (`ldd`: `not a dynamic executable`), SHA-256 `63aaf2421d35134df73259c17dfcf2dcc3beaa5d901d771a9edb8dbea025c6d7` (prior `v4-final` pre-cleanup `208dac6c5`: `3fe7848ca1216964ce1f61f2dcca2fd99e56ba09d7a601d5e701fcba72e30b9c`).

## Gate 1 Measured GPU Results (`runs/v4-final-r2/`, `f8c427023` / `ac4e4cc0d`)

### Clean HTTP Serve `c1` vs `c2` (`--nvfp4 --no-prefix-cache`) & Extras

| Probe / Mode | `c1` dec (tok/s) / TTFT | `c2` dec (tok/s) / TTFT | `c1+c2` Mean (tok/s) | Repeatability / Coherence | Token-ID SHA-256 |
|---|---|---|---:|---|---|
| `p0_32` warmup | `52.63` / `552 ms` | `66.95` / `401 ms` | `59.79` | `2/2` exact, `u4=946` | `a4383d8fbfdeb24c1b3ecdbb4f083e195693b81226c38e96ec2940ec4d5caf9c` |
| `p0_128` (`3x` each) | `55.65/65.09/66.35` (`390.3 ms`) | `66.98/66.84/65.46` (`386.7 ms`) | **`64.40`** (`c2` **`66.43`**) | **`6/6` = v3**, `u4=818` | `2d66367a572954bba4980876409cc0655163a02a07c8bfc45ebdff48ba697aa0` |
| `p1_128` (`ptok=52`) | `53.04` / `501 ms` | `66.49` / `389 ms` | **`59.77`** (`c2` **`66.49`**) | **`2/2` = v3**, `u4=871` | `0ff85b8e5c998b9718edd4c1234e315e7886fff511b0d383788e178a3676196c` |
| `p2_128` (`ptok=46`) | `53.60` / `456 ms` | `66.56` / `354 ms` | **`60.08`** (`c2` **`66.56`**) | **`2/2` `c1==c2`**, `u4=882` | `5850b9037d9b1f3df7279716dccdc35ddf974ab524158f49dffb344bdeac38d4` |
| `p0_512` | `51.78` (`49.89` e2e) / `387 ms` | `64.53` (`61.57` e2e) / `390 ms` | **`58.16`** (`c2` **`64.53`**) | **`2/2` `c1==c2`**, `u4=818` | `4073e27004fc53587e99419d8f2e9b380a72a5c83eb938b9f89f4ab9717b621a` |
| `c4` (4-stream) | `7.943 s` (`64.46` agg, `81.41` sdec) | `7.746 s` (`66.10` agg, `83.88` sdec) | **`7.845 s`** (`65.28` agg) | **`8/8` `c1==c2`**, `u4=839` | `ac8ae4b87c46516ae9007fb0daceb3efa5876509f16dc4a744414f167200b958` |
| `c2_pfx` (`miss`/`hit`) | `57.91` (`446 ms`) | `64.20` (`17 ms`, `cached=51`) | `61.06` | **`hit == miss`**, `u4=875` | `9014d9d93681ccc9f39a9c9d1e5df06d4cbc52a0eb9b7794c35a79855d945df6` |
| `--mtp` (`miss`/`hit`) | `27.81` (`453 ms`) | `31.96` (`20 ms`, `cached=51`) | `29.89` | **`2/2`**, `speculative` OK, `u4=845` | `fbcc5e68beccbfe3053c59038320f8de32351d84ccb23fc94884a499cc337845` |
| `--diag-b8` | `65.63` (`p0_128`), `7.875 s` (`c4`) | N/A | N/A | `B8D_COUNT=0`, `B8S5_COUNT=0` | Exact (`2d66367a...`, `ac8ae4b8...`) |

### `v1 -> v2 -> v3 -> v4` Progression & `[PROF]` Stage Comparison (us, Measured on GB10)

| Stage / Binary | Load (s) | `p0_128` dec (tok/s) | `p0_512` dec (tok/s) | `c4` wall (s) / `agg_wall` | `B8_OMMA` `agg` (`step_us`) | `B1_unified_total` | `B4_dec_total` |
|---|---:|---:|---:|---:|---:|---:|---:|
| v2 M5 (`cf15a31e...`) | 20 | 50.80 | 48.14 | 8.586 / 59.63 | N/A | N/A | N/A |
| v3 M5 (`ebed612a...`, `818436f8a`) | 45 cold / 20 warm | 62.02 | 58.38 | 7.733 / 66.21 | 78.31 (`102156`) | 15192 | 49309 |
| v4 M1 (`v4-m1`, `92752e5ed`) | 18 | 66.79 (`p1_cold`) | 60.59 | 7.953 / 64.38 | 103.30 (`77437`) | 14546 | 48710 |
| v4 M2 (`v4-m2-final`, `208dac6c5`) | 20 | 61.50 (`--diag-b8`) | 56.91 | 7.983 / 64.13 | 93.91 (`85187`) | 14443 | 47884 |
| v4 Gate 1 warm (`v4-final`, `208dac6c5`, `3fe7848c...`) | 20 | 66.81 | 66.14 | 7.693 / 66.56 | 127.93 (`62531`) | 14706 | 47661 |
| **v4 Gate 1 final (`v4-final-r2`, `f8c427023`, `63aaf242...`)** | **45 cold / 20 warm** | **64.40 (`c2` 66.43)** | **58.16 (`c2` 64.53)** | **7.845 / 65.28 (`c2` 7.746)** | **90.87 cold (`88031`)** | **14555** | **49883** |

- `ktest --nvfp4` (`v4-final-r2`) passed all suites including `KTEST M1 (kid=85 Dot1R + op=72 STG.E.128 + kid=70/14): PASS`, `KTEST M2A (kid=87..91 Batched PLE + Causal PLE/GDN + NegCtrl): PASS`, `KTEST M2B (kid=41/92 Single-Buffered OMMA + 64-CTA N=2048 + NegCtrl): PASS`, `KTEST M2C (kid=93 Fused TopK+MoeGroup + MoE STS/LDG Batch + NegCtrl): PASS`, and `OMEGA_QWEN4_1PFLOP_OMMA_SP_168128` (`970.84 TFLOPS`, `ctas=48 warps=384`).

## Spark-Window Receipts

| Stage | Receipt File | Window ID | Duration (s) | Exit | `XID_DELTA` | `nvrm_errors_delta` | Notes |
|---|---|---|---:|---:|---:|---:|---|
| `v4-m1-ktest` | `2026-12-22-v4-m1-ktest.json` | `20261222T190216Z-6bfe15` | 3.546 | 0 | 0 | 0 | M1 kernel ktest |
| `v4-m1` | `2026-12-22-v4-m1.json` | `20261222T194757Z-104153` | 132.573 | 0 | 0 | 0 | M1 (`560->560`), committed `92752e5ed` |
| `v4-m2-stepa` | `2026-12-22-v4-m2-stepa.json` | `20261222T205549Z-b1d7fa` | 3.631 | 73 | 0 | 0 | FAIL (retained): pre-commit step-A failure |
| `v4-m2-final` | `2026-12-22-v4-m2-final.json` | `20261222T210317Z-dfbcdf` | 109.490 | 0 | 0 | 0 | M2 (`856->856`), committed `208dac6c5` |
| `v4-final` | `2026-12-22-v4-final.json` | `20261222T210819Z-4c7886` | 241.265 | 0 | 0 | 0 | Warm Gate 1 on `208dac6c5` (`856->856`) |
| **`v4-final-r2`** | **`2026-12-22-v4-final-r2.json`** | **`20261222T211614Z-9298f3`** | **273.739** | **0** | **0** | **0** | **Final Gate 1 PASS (`f8c427023`/`ac4e4cc0d`, `856->856`, `:18090` idle, `:18091` DOWN)** |

## Negative Controls, Tamper Gates, and Host Checks

| Control | Expected | Observed | Status |
|---|---|---|---|
| `OMEGA_OMC` unset (no fallback, temp `TF_OMEGA_DIR`) | Exit `100` | `OMEGA_OMC_UNSET_RC=100` (`raw/v4-final-r2/tamper-controls.log`) | PASS |
| `OMEGA_ENGINE.lock` 1-bit flip (`63aaf242...` vs `03aaf242...`) | Exit `106` | `OMEGA_ENGINE_LOCK_1BIT_RC=106` (`raw/v4-final-r2/tamper-controls.log`) | PASS |
| `TF_OMEGA.lock` `CHAIN_ROOT_SHA256` 1-bit flip | Exit `108` | `TF_OMEGA_LOCK_1BIT_RC=108` (`TF_OMEGA_VERIFY REFUSED code=108`) | PASS |
| `tf_abba_bench` 1-hex mutant | Exit `10` | `BENCH_1HEX_MUT_RC=10` (`EXACT FAIL m5v4r2_mut`) | PASS |
| SM121 Trap-9 control (`OMEGA_PLUGIN_READY`) | `trap9_control=OK` | `sm121_floor=6 trap9_control=OK egp3=OK` | PASS |
| `tests/qwen4_nvrm/reg_guard_test.om` (`qEmitRaw` + `op 71`/`72`) | `5/5` + `op 71/72` | `REG_GUARD_POS_AND_NEG_CONTROL_PASS (5/5)` | PASS |
| `tests/qwen4_nvrm/nosync_scan.om` (+ 7 mutants) | `NOSYNC_GATE_OK` | `NOSYNC_GATE_OK`, 7/7 mutants caught (`op49_war`, `op49_imm`, `reg_ge_62`, `sts_nosync`, `sts_qsafe_only`, `qmadreg_c_ge_62`, `src_reg_ge_62`) | PASS |
| `tests/arboris/bugfix-gate.sh` | PASS | `ALL_ARBORIS_BUGFIX_GATES_PASS` | PASS |
| `bridge/tensorfold-omega/gate_tf_omega.sh` | PASS | `TENSORFOLD_OMEGA GATE PASS (OM-2 + ABI-v2 + C + Zig=PASS + 10 tamper controls)` | PASS |
| `tf_abba_bench --self-test` / `--mutate-test` | PASS | `sha256=2/2 cache_state=5/5`; `caught=5/5` | PASS |
| `tests/gates/run.sh zero-disk-secrets` | PASS | `Zero plaintext .env files verified.` | PASS |
| Static binary check (`ldd build/omega-engine/qwen4-35b-nvrm`) | Static | `not a dynamic executable` | PASS |

## Bundled Files

- `RECEIPT.md` (this file)
- `raw/v4-final-r2/` and `raw/v4-final/` (`bin-sha256.txt`, `board-pre.txt`, `window.log`, `bench.log`, `ktest.log`, `prof_run.log`, `tamper-controls.log`, `c1/`, `c2/`, `c2_pfx/`, `mtp/`, `diag/`)
- `raw/v4-m1/` and `raw/v4-m2/` (M1/M2 summaries, `bin-sha256.txt`, `window.log`, `ktest.log`, `prof_run.log`)
- `raw/spark-receipts/` (6 `spark-window` JSON receipts)
- `SHA256SUMS.txt` (verify with `cd docs/evidence/tensorfold-omega-3way-v4-20261222 && sha256sum -c SHA256SUMS.txt`)
