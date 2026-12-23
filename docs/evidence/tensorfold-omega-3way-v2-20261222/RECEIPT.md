# TensorFold + Omega 3-Way Foundation v2 Receipt (2026-12-22)

Defaults: workload_kind=transformer model=qwen4-35b-a3b layers=40 tokens=512 payload_bytes=60165780266 xid_delta=0 XID_DELTA=0

## What This Unlocks for You

On the exact same DGX Spark GB10 running `qwen4-35b-a3b`, our clean-tree Pure Seeded-OM-2 Zero-CUDA engine (`Arm C`, `qwen4-35b-nvrm`, static binary with zero CUDA runtime dependencies) now beats stock CUDA TensorFold 1.4.8 (`Arm A`) on **every measured cold metric**, with **100% deterministic repeatability** across both interleaved ABBA v2 sessions and **`XID_DELTA=0`** on every window:

- **Faster single-user decode:** **`50.80 tok/s`** mean `p0_128` (`+42.1%` vs Arm A `35.76 tok/s`) and **`48.14 tok/s`** `p0_512` (`+29.0%` vs `37.31 tok/s`).
- **Faster cold first token:** **`516.2 ms`** mean cold `MISS` TTFT (`-25.7%` vs Arm A `694.6 ms`); optional warm `q4-pfx HIT` cuts repeated-prefix TTFT to **`21.0 ms`** (`cached_tokens=51`, bit-identical to cold `MISS`).
- **Faster 4-stream batch serving:** **`8.586 s`** cold 4-stream wall time (**`59.63 tok/s`** aggregate wall E2E, `75.04` synchronized decode-only) vs Arm A **`9.186 s`** (`55.74` aggregate wall E2E, `-6.5%` wall time).
- **4x faster warm load:** **`20.0 s`** (`18.3 to 18.6 s` engine ready) vs Arm A **`81.0 s`**.
- **Zero-drift Omega plugin on CUDA FP8 (Arm B vs Arm A):** Turning on Pure Seeded-OM-2 Live Arboris inside TensorFold (`--backend omega`, thread-safe `om_ext` + advisory `cuMemPrefetchAsync_v2` hook) stays **20/20 bit-identical** to stock TensorFold (`token_sha` and `content_sha256`), holds a steady **`22.4%`** Live Arboris hit rate, and lands within `~1%` of stock speed (`p0_128` `35.35` vs `35.76`, `-1.2%`; `c4` wall `9.218 s` vs `9.186 s`, `+0.3%`).
- **Fail-closed tamper protection:** Any 1-bit flip in `OMEGA_ENGINE.lock` (`exit 106`), `TF_OMEGA.lock` (`exit 108`), or a 1-hex mutant in `tf_abba_bench` (`exit 10`) is rejected immediately.

> **Mandatory honesty & boundary disclosures (read before citing numbers):**
> 1. **Precision boundary:** Arm A and Arm B serve `qwen4-35b-a3b-fp8` (`fp8-block128`, safetensors total `60165780266` bytes). Arm C serves `qwen4_moe_text` via `qwen4-35b-nvrm --nvfp4` (`sm121-zero-cuda-nvfp4`: FP4 E2M1 + FP8 E4M3 block-16, 4.5 bpw, `qwen4_nvfp4.omnv4` `22032572928` bytes). Cross-arm bit-exact `token_sha` parity applies strictly to Arm B vs Arm A; Arm C is bit-exact against itself across `c1` and `c2` (6/6 `p0_128`, 2/2 `p1_128`, 2/2 `p2_128`, 2/2 `p0_512`, 8/8 `c4`).
> 2. **B=1 GEMV vs B=4 OMMA/HMMA rounding boundary:** Arm C B=1 default (`--mtp` off) produces `a75b8e75...`, B=4 (`c4`) produces `859ec6a8...`, and opt-in `--mtp` (`M=4` fused verify) produces `6b44bec2...` (7/7 self-exact in `m4v2-mtp`, 2/2 in `m4v2-optin-mtp`). Each path is deterministic and bit-exact with itself; outputs differ across paths solely due to B=1 GEMV vs B=4 OMMA/HMMA accumulation order.
> 3. **Arm B advisory UMA prefetch fallback:** `cuMemPrefetchAsync_v2` on GB10 non-managed/UMA allocations returned `rc=1` and fell back gracefully on a single shot (`OMEGA_PREFETCH_UNSUPPORTED rc=1 fallback=noop_advisory`; `prefetch_issued=1 prefetch_ok=0 prefetch_noop=1` in both `b1` and `b2`), with zero compute-stream sync or output change.
> 4. **Driver retries & router interference notes:** `session1` (`abba-v2-1`) and `clean-b2a2` had `nvrm_errors_delta=0` and `XID_DELTA=0`. Archived `session2` (`abba-v2-2`, whose `b2`/`a2` were contended by `omega-router` `gpu_pid=3490181` spawning after `c2_pfx`) had `nvrm_errors_delta=1` (transient `_memdescAllocInternal NV_ERR_NO_MEMORY` at `09:28:50/56`, `0` Xids). Those contended `b2`/`a2` runs were archived under `raw/m5v2-abba/*-contended-pid3490181/` (still 100% bit-exact!) and replaced by clean uncontended `b2 -> a2` (`clean-b2a2`). In clean `b2/apps-pre.csv`, `3490181, [Not Found], 29528 MiB` briefly appeared while `kill -TERM 3490181` finished exiting; `b2/apps-post.csv` was completely empty.
> 5. **Prior v1 bundle preserved:** The earlier v1 receipt remains untouched at `docs/evidence/tensorfold-omega-3way-20261222/` (commit `c7a4f23ef`).

## Workload Scope and Verdict

- verdict: FULL_WORKLOAD_GPU_PASS
- workload_kind: transformer
- model: qwen4-35b-a3b
- layers: 40
- tokens: 512
- payload_bytes: 60165780266
- xid_delta: 0
- XID_DELTA=0

Note: Arm A/B FP8 safetensors total `60165780266` bytes; Arm C `qwen4_nvfp4.omnv4` instant-boot slab cache totals `22032572928` bytes. All `spark-window` runs recorded `XID_DELTA=0` (`sudo -n dmesg` `NVRM: Xid` count = 0).

## Revision, Platform, and Binary Provenance

- **Host:** DGX Spark (`spark-b87b`, Linux `aarch64`, NVIDIA GB10, driver `580.173.02`)
- **Model architecture:** `qwen4_moe` / `qwen4_moe_text` (`num_hidden_layers=40`, `hidden_size=2048`, `num_experts=256`, `num_experts_per_tok=8`)
- **Worktree commit chains (main `/home/drakestapleton/omega-mv` and existing `evidence/` untouched):**
  - `omega-mv` (`feat/tensorfold-omega-3way`): HEAD `721f38909f95011b85418d9da908d3191d900e4b` (`M4` opt-in `--mtp`); chain: `1198a6e62` (Arboris bugfixes) -> `75c7e7f0a` (`M1` unified `qwen4-35b-nvrm`) -> `72a779141` (`M2` barrier fixes) -> `2de65a495` (`M3` chunked-8 prefill + `B=4` slots `19..22`) -> `721f38909` (`M4` opt-in `--mtp`).
  - `TensorFold` (`feat/omega-backend`): HEAD `c33b2f938c715dc604a780df404a3407b0b0aa05` (`M4C` lock); chain: `4cb5c2217` (`M1`) -> `b40c1d8aa` (`M2` lock) -> `b4fdb32c9` (`M4B` thread-safe `om_ext` + prefetch hook) -> `8a65d23dd` (`M3` lock) -> `c33b2f938` (`M4C` lock).

| Artifact | Role / Precision | SHA-256 |
|---|---|---|
| `bin/arm-a/tensorfold-native` | Arm A stock TensorFold 1.4.8 (`fp8-block128`) | `dbc38a4cf334bc8513f2ff057e62cae4b3752973bdd4431fb34c6b1b0d45248c` |
| `bin/arm-b/tensorfold-native` | Arm B unified `-Dfatbins -Domega=true` (`--backend omega`) | `9de662b19b754f4e9b16ba53740758f825269d78d1a1ccad5191218fe01f5080` |
| `bin/arm-c/tensorfold-native` | Arm C launcher (`--backend omega-foundation`, verifies locks) | `9de662b19b754f4e9b16ba53740758f825269d78d1a1ccad5191218fe01f5080` |
| `omega-mv/build/omega-engine/qwen4-35b-nvrm` | Arm C clean-tree static Pure-OM-2 Zero-CUDA engine (`sm121-zero-cuda-nvfp4`) | `cf15a31ea7706e788fb1ef30d8db0c6d83abcef48cb1493a54b21d57dc149c83` |
| `TensorFold/vendor/tensorfold-omega/OMEGA_ENGINE.lock` | Locks `qwen4-35b-nvrm` SHA-256 (fail-closed `exit 106`) | `289f45c9ca448144c1f2fc15a4aec265f5e3683ba006b1d511ca472935fa5086` |
| `TensorFold/vendor/tensorfold-omega/TF_OMEGA.lock` | Locks ABI v2 plugin chain root `17637eb0...` (fail-closed `exit 108`) | `1fe5bbccf93d11e95f32dce80d7e2f6849244f91105f6a51207077389c683a3a` |

## Root-Cause Summary (v1 -> v2)

Four isolated Pure-OM-2 fixes turned Arm C from a dirty-tree non-deterministic prototype into a clean-tree, deterministic engine beating CUDA TensorFold across the board:

1. **7 Arboris bugfixes (`1198a6e62`):** Fixed stride-8/10 over-read, `q36` scratch split, tie-breaking, reset, and rollback paths; lifted Arm C `c4` stability and Arboris hit rate (`41.2% to 45.2%` on v2 cold runs).
2. **Core barrier & race fixes (`72a779141`):** Fixed `uGdnStepCore` `qBar` synchronization and `q4B8EmitHcUpTail` barrier races discovered via `--diag-b8` (`stg=5`, `L=1..19` discrete divergence), eliminating all B=1 and B=8 non-determinism.
3. **Chunked-8 prefill + `Q4_UNIFIED_SLOT=17` separation (`2de65a495`):** Moved active `B=4` decode replay packets off colliding slot `17` (`84 MiB`) to free slots `19, 20, 21, 22` (`96 to 116 MiB`, `ENG_WORK_BYTES=134217728`), resolving the `</think>` loop and dropping cold TTFT from `~1110 ms` to `516.2 ms` while speeding `c4` from `13.36 s` to `8.586 s`.
4. **M4 opt-in `--mtp` bandwidth finding (`721f38909`):** Verified `M=4` MTP fused HTTP serving is 100% deterministic (`6b44bec2...`, `7/7` in `m4v2-mtp`, `2/2` in `m4v2-optin-mtp`), but measured **`63.8 ms/round`** for only `2.01 to 2.18` tokens (`34.49 tok/s` vs `50.98 tok/s` plain B=1 = `19.6 ms/tok`) on GB10 LPDDR5X UMA (`acceptance_rate=0.3399..0.3965`). Defaulting `engUseDrafts=0` and exposing opt-in `--mtp` preserves maximum default throughput while keeping lossless speculative decoding available on demand.

### v1 -> v2 Progression Table (Arm C Zero-CUDA, Cold Unless Noted)

| Stage / Binary | Load (s) | Cold `MISS` TTFT (ms) | `p0_128` dec (tok/s) | `p0_512` dec (tok/s) | `c4` wall (s) / `agg_wall` | Determinism / Coherence |
|---|---:|---:|---:|---:|---:|---|
| v1 W4 defect (`1bf0ab7d...`, M4.4) | 80 | 574.0 | 31.52 / 31.59 | N/A | N/A (`exit=10`) | FAIL (`r1 != r2`, `u4=123/129`) |
| v1 dirty `qwen4-35b-nvrm` (`d6a3ee25...`) | 52 | 1110.0 (warmup `MISS`; `p0_128` warm `22.5`) | 45.51 | 40.78 | 13.357 / 38.34 | `c1` 2/3, `c4` 4/4 distinct, `cached_tokens` omitted |
| v2 M3 `slotfix` (`83b6adcf...`) | 48 cold / 22 warm | 519 to 527 | 49.53 to 50.59 (`r1=42.94`) | 43.56 | 8.883 / 57.64 | 7/7 B=1 (`a75b8e75...`), 8/8 `c4` (`859ec6a8...`), `u4=837..912` |
| v2 M4 `M=4` MTP ON (`a027f451...`) | 20 | 518 to 526 | 34.49 (`63.8 ms/round`) | 27.67 | 8.706 / 58.81 | 7/7 `6b44bec2...`, 8/8 `c4` `859ec6a8...`, `u4=832..892` |
| **v2 M5 ABBA Arm C (`cf15a31e...`, `--mtp` off)** | **20** | **516.2** | **50.80** | **48.14** | **8.586 / 59.63** | **6/6 `p0_128` (`a75b8e75...`), 8/8 `c4` (`859ec6a8...`), `u4=837..912`** |

## 3-Way Interleaved ABBA v2 Benchmark (Clean Cold Apples-to-Apples)

All numbers below are MEASURED on DGX Spark GB10 inside exclusive `spark-window` leases and verified directly from copied raw JSONs under `raw/m5v2-abba/`. All three arms ran strictly cold (`cached_tokens=0`, `cache_state="cold"`, `--prompt-cache-gib 0` for A/B, `OMEGA_NO_PFX=1` for C). Aggregate 4-stream throughput uses `512 / (wall_us / 1e6)`.

### Clean Arm Means (`a1+a2` vs `b1+b2` vs `c1+c2`)

| Metric | Arm A (`fp8-block128`, stock v1.4.8) | Arm B (`fp8-block128`, +Omega ABI v2) | Arm C (`sm121-zero-cuda-nvfp4`, Zero-CUDA) |
|---|---:|---:|---:|
| Load time (s) | 81.0 (`82` / `80`) | 80.0 (`80` / `80`) | **20.0** (`18.6` / `18.3` s ready) |
| Cold `MISS` TTFT, `p0_128` (ms) | 694.6 | 701.8 (`+1.0%`) | **516.2 (`-25.7%`)** |
| Warm `q4-pfx HIT` TTFT (`c2_pfx`, separate) | N/A | N/A | **21.0** (`cached_tokens=51`, `hit == miss`) |
| 1-stream `p0_128` mean decode (tok/s) | 35.76 | 35.35 (`-1.2%`) | **50.80 (`+42.1%`)** |
| 1-stream `p1_128` mean decode (tok/s) | 39.65 (`ptok=52`) | 38.97 (`ptok=52`) | **48.05 (`ptok=52`)** |
| 1-stream `p2_128` mean decode (tok/s) | 38.43 (`ptok=46`) | 38.26 (`ptok=46`) | **49.19 (`ptok=46`)** |
| 1-stream `p0_512` mean decode (tok/s) | 37.31 | 36.50 (`-2.2%`) | **48.14 (`+29.0%`)** |
| 4-stream `c4` wall (s) | 9.186 | 9.218 (`+0.3%`) | **8.586 (`-6.5%`)** |
| 4-stream `agg_wall` (`512 / wall_s`, tok/s) | 55.74 | 55.55 (mean; `512/9.218=55.54`) | **59.63** (sync decode `75.04`) |
| Live Arboris hit rate (%) | N/A | 22.4% (`b1` & `b2` identical) | 41.2% to 45.2% (per-probe) |
| Parity / repeatability | 20/20 ref exact | 20/20 bit-exact vs Arm A | 6/6 `p0_128`, 8/8 `c4`, 2/2 `p1/p2/p0_512` |
| Coherence (`unique_4gram_x1000`) | 792 to 896 | 792 to 896 | 837 to 912 |
| `XID_DELTA` | 0 | 0 | 0 |

### Per-Arm Verified Raw Detail (All 6 Clean Arms + `c2_pfx` Warm Check)

| Arm | Load (s) | `p0_128` dec (tok/s) | `p0_128` TTFT (ms) | `p1_128` dec / TTFT | `p2_128` dec / TTFT | `p0_512` dec / e2e | `c4` wall (s) / `agg_wall` | `c4` sync dec | Exact |
|---|---:|---|---|---|---|---|---|---:|---|
| `a1` | 82 | 35.62 / 35.68 / 35.50 | 698.6 / 699.3 / 698.4 | 39.54 / 712.4 ms | 38.16 / 616.2 ms | 37.16 / 35.41 | 9.213 / 55.58 | 71.29 | 10/10 ref |
| `a2` | 80 | 35.91 / 35.81 / 36.06 | 692.2 / 688.6 / 690.8 | 39.75 / 691.8 ms | 38.70 / 600.0 ms | 37.47 / 35.74 | 9.159 / 55.90 | 71.70 | 10/10 ref |
| `b1` | 80 | 35.75 / 35.59 / 35.79 | 693.9 / 691.7 / 691.9 | 39.51 / 695.9 ms | 38.41 / 604.0 ms | 36.90 / 35.19 | 9.243 / 55.39 | 70.85 | 10/10 = A |
| `b2` | 80 | 34.93 / 34.75 / 35.29 | 716.8 / 702.3 / 714.2 | 38.42 / 725.5 ms | 38.11 / 610.4 ms | 36.11 / 34.43 | 9.193 / 55.70 | 71.24 | 10/10 = A |
| `c1` | 20 | 50.96 / 50.67 / 50.77 | 518.0 / 513.0 / 517.0 | 45.27 / 516.0 ms | 47.56 / 409.0 ms | 46.02 / 44.02 | 8.570 / 59.74 | 75.20 | 10/10 = C2 |
| `c2` | 20 | 50.86 / 50.73 / 50.84 | 514.0 / 514.0 / 521.0 | 50.82 / 521.0 ms | 50.82 / 416.0 ms | 50.26 / 47.88 | 8.602 / 59.52 | 74.88 | 10/10 = C1 |
| `c2_pfx` | warm | `miss` 48.28 / `hit` 48.90 | `miss` 551.0 / `hit` 21.0 | N/A | N/A | N/A | N/A | N/A | `hit == miss` (`cached=51`) |

Note: `c2_pfx` ran with `OMEGA_NO_PFX=0` on `p0_128` prompt (`52` tokens): `p2_miss.json` (`cached_tokens=0`, `cache_state="cold"`, `551 ms`) and `p2_hit.json` (`cached_tokens=51`, `cache_state="reused"`, `21 ms`) produced identical `token_sha` `a75b8e75...` and `content_sha256` `ed2df910...`. Archived contended `b2-contended-pid3490181` and `a2-contended-pid3490181` also matched 100% bit-exact (`exact_ok=1`, `4f7d550b...`) despite contention slowing decode to `15.02` and `18.29 tok/s`.

### Reference Token-ID SHA-256s

**Arm A / Arm B (`fp8-block128`, 20/20 match each):**
- `p0_128`: `4f7d550bcb44613227ccdf8a19b89085cd33ad05d7e008c2fee2ac36032189cb`
- `p1_128`: `7a20df302514290fe761b5b4cbcee1411e8e3b46acea445db0e4a7e0b1fbcd3a`
- `p2_128`: `ef12d0c871f5937378c71fa7d28829dd6af071f737cc8d51e515e462b0db6cc2`
- `p0_512`: `0c8c42d43190e0a192fe6f5d3bd3e8e229b48e3db01ae0554015356614989ed6`

**Arm C (`sm121-zero-cuda-nvfp4`, `c1 == c2` across every probe):**
- `p0_128` (`6/6` + `c2_pfx` miss/hit): `a75b8e753ae813d9111f24b710732cd687925d3eb10f544222654dbddedf2d00` (content `ed2df91054e2f791fb2b3f6d430ca5b65d4bc4ad9aa521667067f4e8101c67a4`)
- `p1_128` (`ptok=52`, `2/2`): `f6125f401ee528214c34bfadbcd0398e61aaf6171fa624390dd4452a5d956cb1`
- `p2_128` (`ptok=46`, `2/2`): `f5650b255b90682e46a639e4d1b643e5712071f5006ee0c07158fef37fa3fc3f`
- `p0_512` (`2/2`): `f4df3648f6304d432ae365c9900f06ec0c671725310525e952ac168f7487af14`
- `c4` (`8/8`): `859ec6a8653c070b3c197731d227b9ddd61c8910569033b225f57b30e9eb5e4a`
- Opt-in `--mtp` (`M=4` fused verify, separate rounding boundary): `6b44bec279b98863394747b8d41235c8954fe2f1e1f6a6c033e83aa317940ac0` (`p0_512`: `76de73ddfd18becbc063e8d736a7543b10d700ddb4f5e22d3acef7437121d295`)

## Spark-Window Receipts

All copied under `raw/spark-receipts/`.

| Stage | Receipt File | Window ID | Duration (s) | Exit | `XID_DELTA` | `nvrm_errors_delta` | Notes |
|---|---|---|---:|---:|---:|---:|---|
| M3 `slotfix` | `2026-12-22-tf-omega-m3v2-slotfix.json` | `20261222T150152Z-f436b8` | 143.442 | 0 | 0 | 0 | `83b6adcf...`, 7/7 B=1 + 8/8 `c4` exact |
| M4 `M=4` MTP ON | `2026-12-22-tf-omega-m4v2-mtp.json` | `20261222T150700Z-5a5537` | 180.186 | 0 | 0 | 0 | `a027f451...`, `rounds=59`, `accepted=68/177`, `2.15 tok/rnd` (`34.49` vs `50.98` plain) |
| M4 opt-in `--mtp` | `2026-12-22-tf-omega-m4v2-optin-mtp.json` | `20261222T151403Z-718b80` | 80.795 | 0 | 0 | 0 | `cf15a31e...`, default `50.88/51.12`, `c4` `8.499 s`, `--mtp` `34.47/34.55` (`accepted=69/174`) |
| M5 ABBA v2 Session 1 | `2026-12-22-tf-omega-abba-v2-1.json` | `20261222T151632Z-af9e50` | 339.335 | 0 | 0 | 0 | Clean `a1 -> b1 -> c1` |
| M5 ABBA v2 Session 2 | `2026-12-22-tf-omega-abba-v2-2.json` | `20261222T152238Z-ae58a8` | 493.025 | 0 | 0 | 1 | Clean `c2` + `c2_pfx`; `b2/a2` contended by `3490181` (archived); 1 transient `NV_ERR_NO_MEMORY` |
| M5 ABBA v2 Clean `b2 -> a2` | `2026-12-22-tf-omega-abba-v2-2-clean-b2a2.json` | `20261222T153456Z-f87139` | 271.010 | 0 | 0 | 0 | Clean uncontended `b2 -> a2`; post-run `:18090` idle, `:18091` DOWN |

## Negative Controls, Tamper Gates, and Mutation Self-Check

| Control | Expected | Observed | Status |
|---|---|---|---|
| `OMEGA_ENGINE.lock` 1-bit flip (`cf15a31e...` vs `bf15a31e...`) | Exit `106` | `OMEGA_ENGINE_LOCK_1BIT_RC=106` (`raw/m5v2-abba/tamper-controls.log`) | PASS |
| `TF_OMEGA.lock` `CHAIN_ROOT_SHA256` 1-bit flip | Exit `108` | `TF_OMEGA_LOCK_1BIT_RC=108` (`TF_OMEGA_VERIFY REFUSED code=108`) | PASS |
| `tf_abba_bench` 1-hex mutant | Exit `10` | `BENCH_1HEX_MUT_RC=10` (`EXACT FAIL m5v2_mut`) | PASS |
| SM121 Trap-9 control (`OMEGA_PLUGIN_READY`) | `trap9_control=OK` | `sm121_floor=6 trap9_control=OK egp3=OK` | PASS |
| `tests/arboris/bugfix-gate.sh` | PASS | `ALL_ARBORIS_BUGFIX_GATES_PASS` (commit `1198a6e62` / `721f38909`) | PASS |
| `check_nosync_hazards` | PASS | `NOSYNC_GATE_OK` (commits `72a779141` / `2de65a495` / `721f38909`) | PASS |
| Static binary check (`ldd qwen4-35b-nvrm`) | Static | `not a dynamic executable` | PASS |

## Bundled Files

- `RECEIPT.md` (this file)
- `raw/m5v2-abba/` (all 6 clean arms JSONs + `bench.log` + `apps-{pre,post}.csv`, `c2_pfx/`, archived `*-contended-pid3490181/` sample JSONs, `tamper-controls.log`, session summaries)
- `raw/m3v2-slotfix/`, `raw/m4v2-mtp/`, `raw/m4v2-optin-mtp/` (M3/M4 summary logs, `bin-sha256.txt`, `speculative` JSONs, plain comparison JSONs)
- `raw/spark-receipts/` (6 `spark-window` receipts)
- `SHA256SUMS.txt` (verify with `cd docs/evidence/tensorfold-omega-3way-v2-20261222 && sha256sum -c SHA256SUMS.txt`)
