# Omega Forge 4-Arm Apples-to-Apples Representation Comparison Receipt (Raw `.om` vs `BPE-1024` vs `.omg` vs `.omk-1024`)

- **Date (UTC):** 2026-12-19
- **GPU Verdict:** `FULL_WORKLOAD_GPU_PASS` (`workload_kind=training`, `payload_bytes=344064000`, `gemm_shape=4096x384x1536`, `model=14.36M-14.65M-looped-core-ollmck03`, `layers=8`, `tokens=49152000`, `XID_BEFORE=0`, `XID_AFTER=0`, `XID_DELTA=0`).
- **Host / Silicon:** DGX Spark (`spark-b87b`, NVIDIA GB10 SM121, 48 SMs, 121 GiB unified RAM, driver `580.173.02`)
- **Spark Window:** `20261219T105918Z-a4511b` (`gb10=exclusive`, `XID_PRE=0`, `XID_POST=0`, `XID_DELTA=0`)
- **Workload Details:** `layers=8` (`12` effective layers via Looped-Core `loop_start=2, loop_end=5, loop_count=2`), `hidden=384`, `heads=6`, `ffn=1536`, `seq_len=256`, `batch_size=16`, `dtype=bf16`, `steps_per_arm=3000`, `tokens_per_arm=12288000`, `total_tokens=49152000`
- **Engine:** `train/forge/gb10_runner.om` (`forge_gb10_train`, `629,808` B static AArch64 ELF64, `SHA-256 63bd0d7ba4d24d3d108a8cede7994d869459b6bec7d4ad6ab86580f03e82edc6`, bit-identical across macOS cross-compile and Spark Linux native `seed/out/omc`, `omega-inspector scan --strict` `CLEAN`, `FORGE_GB10_SELFTEST PASS checks=32`)
- **Custom Frontier Generator:** `train/forge/omega_frontier_gen.om` (`44,292` B static AArch64 ELF64, `omega-inspector scan --strict` `CLEAN`, `1,600/1,600` programs compiled and executed with `exit 0` both directly and after `omg pack -> omg decode -> omc`)
- **Zero-CUDA & Tamper Integrity:** `allow_libcuda=0`, `backend=1 (NVRM ioctl)`, all 8 train/held datasets cryptographically sealed in `OMGS01` strands (`forge-pack-strand` / `forge-verify-strand`, 1-bit tamper `rc=61`), all 4 runs sealed with `OMPS01` (`tamper_rc=61`), `0` NaN skips across all 12,000 combined GB10 BF16 steps.

## 1. Exact Lossless Corpus & 2x2 Factorial Setup

Every arm trains and evaluates on the **exact same 2,078 unique, compiler-verified Pure-OM-2 programs** (`1,869` train, `209` held, `SID_OVERLAP=0` across 64-bit `SEMANTIC_ID`), combining our 1,600 oracle-verified witness-paired frontier programs (`8` algorithmic families) with compatible pure-functional `omega-mv` and `helix-science-omg` programs. Because `om_canon <-> .omg <-> .omk` is a 100% lossless bijection (`ARMB_LOSSLESS_RT=OK`, `ARMD_LOSSLESS_RT=OK`), every arm encodes identical mathematical information with zero comment or identifier confounds.

Initial checkpoints are bit-identical within each vocabulary tier (`INIT_AC_BIT_IDENTICAL=OK` at `14,358,912` params; `INIT_BD_BIT_IDENTICAL=OK` at `14,653,824` params).

| Arm | Representation | Vocab `V` | Params | Train Tokens | Held Tokens | Compression vs `.om` | Programs / `T=256` Ctx |
| :--- | :--- | :---: | :---: | :---: | :---: | :---: | :---: |
| **Arm A** | Raw canonical `.om` bytes (`L0`) | `256` | `14,358,912` | `810,131` | `81,057` | `1.00x` | `0.59` |
| **Arm B** | `BPE-1024` on `.om` (`L0+BPE`) | `1024` | `14,653,824` | `334,067` | `32,546` | `2.42x` | `1.43` |
| **Arm C** | `.omg` Canonical AST Strand (`L2`, `OMGC`) | `256` | `14,358,912` | `196,182` | `20,215` | `4.13x` | `2.44` |
| **Arm D** | `.omk-1024` Motif DAG Strand (`L3`, on `.omg`) | `1024` | `14,653,824` | `144,794` | `15,016` | `5.60x` | `3.30` |

## 2. Live 48-SM GB10 BF16 Training Results (`3,000` Steps / Arm, `XID_DELTA=0`, `0` NaN Skips)

Normalized held-out bits per canonical `.om` byte:
`BPB_canon = (loss_nats * held_toks) / (81057 * ln(2))`

| Arm | Sustained `tok/s` | Effective Raw `.om` KB/s | `BPB_canon` @ Step 300 (`24 s`) | `BPB_canon` @ Step 600 (`47 s`) | Best `BPB_canon` (`best.ck`) | Step / Wall Time to Best | `nan_skips` |
| :--- | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| **Arm A (`raw .om`, `V=256`)** | `54,371` | `53.1` | `0.6620` | `0.3960` | `0.1937` | `2,850` (`215 s`) | `0` |
| **Arm B (`BPE-1024`, `V=1024`)** | `55,351` | `131.0` | `0.4622` | `0.2685` | `0.1947` | `2,100` (`162 s`) | `0` |
| **Arm C (`.omg` AST, `V=256`)** | `59,362` | `239.4` | `0.3299` | `0.2077` | **`0.1919`** | **`1,050` (`80 s`, `2.7x` faster)** | `0` |
| **Arm D (`.omk-1024`, `V=1024`)** | `59,362` | **`324.4`** | **`0.3078`** | `0.2111` | `0.2038` | **`900` (`69 s`, `3.1x` faster)** | `0` |

## 3. Live Synthesis & Held-Out Witness Completion (`seed/out/omc` + Native Execution)

Evaluated on `best.ck` for each arm (`N=50` unconditional samples at `temp=0.7`, `30 s` per-sample CPU timeout; `N=40` strictly unseen `HELD` witness completions at greedy `temp=0`, `30 s` timeout):

| Arm | Uncond `omc` Compile (`N=50`) | Uncond Novel Compile | Uncond Unique `SEMANTIC_ID` | Uncond `avg_ms` | Strict `pass_with_main_f0` (`N=50`) | Held-Out `omc` Compile (`N=40`) | Held-Out `avg_ms` | Held-Out Exact Witness Pass (`N=40`) |
| :--- | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| **Arm C2 (`.omg` + `O(1)` grammar mask)** | **`50/50 (100%)`** | **`50/50`** | **`49/50`** | `4,636 ms` | `0/50` (`6/50` `ret 0` stubs) | — | — | — |
| **Arm C1 (`.omg` unmasked)** | `34/50 (68%)` | `32/50` | `34/50` | `4,323 ms` | `0/50` | `37/40 (92%)` | `3,863 ms` | `0/40` |
| **Arm D (`.omk-1024`, unmasked)** | `38/50 (76%)` | `37/50` | `38/50` | **`3,798 ms`** | `0/50` | `39/40 (98%)` | **`3,332 ms`** | `0/40` |
| **Arm B (`BPE-1024`)** | `47/50 (94%)` | `44/50` | `47/50` | `7,014 ms` | `0/50` | `40/40 (100%)` | `5,415 ms` | `0/40` |
| **Arm A (`raw .om`, `V=256`)** | `4/50 (8%)` | `3/50` | `4/50` | `27,025 ms` | `0/50` | `0/40 (0%)` | `30,179 ms` | `0/40` |

**Honest Audit Findings:**
1. Comparing `Arm C1` (`68%` compile) vs `Arm C2` (`100%` compile) on the **exact same `armC/best.ck` checkpoint** isolates the causal impact of the `O(1)` grammar mask (`+32` percentage points compile rate).
2. `Arm D` (`.omk-1024`) delivers the highest training throughput (`324.4` effective canonical KB/s, `6.11x` Arm A) and fastest inference (`3,332 ms` held-out, `3,798 ms` uncond) with `98%` held-out compile even without a grammar mask.
3. Strict inspection of `fn main` showed that the `6/50` `exit 0` runs in `Arm C2` (and `1/50` in `Arm A`/`Arm B`/`Arm C1`) were valid repo-style `fn main -> ret 0` stubs without `f0` witness calls; all 4 arms scored **`0/50`** unconditional and **`0/40`** held-out on exact single-shot open-loop 64-bit arithmetic witness prediction. Representation solves density, convergence speed, latency, and `100%` syntax validity; exact arithmetic correctness requires closed-loop `omc` execution / RLVR / CEGIS.

## 4. Mutation Self-Checks (Rule 24)

All 4 new mutants targeting our new `OMGS01` dataset-strand commands and `omega_frontier_gen.om` were deliberately injected one at a time, caught cleanly, and reverted (in addition to `M1..M5` already verified in prior Forge receipts):

- **`M6_skip_strand_verify` (`gb10_runner.om`):** Removed `exit int OMGS_TAMPER_RC` in `fgr_cmd_verify_strand` -> tamper test returned `rc=0` instead of `61` -> **CAUGHT**.
- **`M7_wrong_sec_type` (`gb10_runner.om`):** Changed packed section type from `OMGS_SEC_OMG_AST` to `OMGS_SEC_TILE_IR` -> `forge-verify-strand` rejected with `rc=61` -> **CAUGHT**.
- **`M8_perturb_oracle` (`omega_frontier_gen.om`):** Added `+1` to oracle output in `of_fam0_t0` -> compiled `p_0000.om` returned `rc=1` instead of `0` -> **CAUGHT**.
- **`M9_break_held_split` (`omega_frontier_gen.om`):** Set `is_held = false` -> `omega_frontier_gen dump <dir> 2` emitted `FRONTIER_DUMP count=0` instead of `160` -> **CAUGHT**.

## 5. Reproduction Commands

```sh
sh train/forge/gate_gb10_host.sh
seed/out/omc < train/forge/omega_frontier_gen.om > build/omega_frontier_gen
chmod +x build/omega_frontier_gen && build/omega_frontier_gen dump build/gen_all 0
# On DGX Spark inside exclusive spark-window:
sh ~/work/forge-omg-compare/build_4arms.sh
sh ~/work/forge-omg-compare/run_4arms_gb10.sh
sh ~/work/forge-omg-compare/eval_5arms_fast.sh
```
