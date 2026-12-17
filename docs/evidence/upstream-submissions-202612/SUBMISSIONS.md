# Upstream Submissions & Disclosure Ledger (R1 / R3 / R5)

**What this unlocks for you:** Every compiler synchronization race, register-aliasing flaw, and cross-compiler clean audit uncovered across our Intel Xe2/Xe3 verification campaign (`R1` Phase 2, `R3` Phase 4, and `R5` Phase 5) is packaged into one verifiable ledger with pinned commit SHAs, local reproducers, and `Evidentia OMEV02`-sealed receipts, while keeping all external upstream issue trackers and pull requests strictly unsubmitted until you authorize submission and/or physical Intel silicon confirmation.

**Honest Scope & Disclosure Policy:** `HOST_OFFLINE_VERIFIED` (`a64macos` + `a64linux`). Physical Intel Battlemage (`BMG`), Lunar Lake (`LNL`), Panther Lake (`PTL`), and `Xe3P` hardware execution is `BLOCKED_HARDWARE` / `NOT_RUN`. Per repository policy, zero upstream GitHub issues or Mesa/IGC/Triton pull requests have been filed autonomously (`NONE_SUBMITTED`).

## Master Ledger

| Upstream Repository | Pinned Commit / Local Branch | Audit Scope & Evidence | Findings Summary | Submission Status |
| --- | --- | --- | --- | --- |
| `intel/intel-graphics-compiler` | `IGC 2.43.9` (`ocloc 26.44.40734.8`, IGC source `7d929913109308dde3bf6e7c6ca3bb69eb56bba2`) | Phase 2 (`INVESTIGATION.md`, `30` `ocloc` bins) + Phase 5 (`RECEIPT.md`, `12` Tile-SPV + `20` `.cl` bins) | `4` SWSB defects isolated (`jmpi` linear `integerIndex`, missing `f0.0` cross-pipe RAW, `shr a0.0` missing `{A@1}`, loop-backedge `PIPE_FLOAT` WAR); `15/30` P2 + `20/20` P5 `.cl` flagged (`12/12` Tile-SPV clean) | `PREPARED_AWAITING_USER_CONFIRMATION` (`NONE_SUBMITTED`) |
| `intel/intel-xpu-backend-for-triton` | `fbaf8511b93b39d67606fac3da10d36c10511337` | Phase 2 (`ocloc_triton_dot_{bmg,lnl,ptl}_{128,256}`, `utils/TritonKernelRunner/tests/dot/kernel.spv` via `ocloc -spirv_input`) | `6/6` kernels passed `xe_verify` (`0` hazards across `64` TF32 `dpas.8x8` instructions per binary, `0` `iga64` mismatches) | `NONE_REQUIRED_CLEAN` |
| `mesa/mesa` (`ANV` / `Jay`) | Base `d3833b65ac4afaaa97aa26cd38b9c3a40a1c910a`; local `coopvec-offline-r3` (`8f90dc8` + `7c5787cf2750ca9a879c00ced1f95e323c9591d9`) | Phase 2 (`16` bins), Phase 4 (`VERIFICATION_RECEIPT.md`, `38/38` clean post-fix), Phase 5 (`RECEIPT.md`, `18/20` clean) | Phase 4 fixes verified (`jay_register_allocate.c`, `jay_lower_scoreboard.c`, `intel_dev_info.c:196`, gated `VK_NV_cooperative_vector`); `1` remaining break-path SBID leak (`jay_quant_int4_gemm`) isolated in Phase 5 | `PREPARED_AWAITING_USER_CONFIRMATION` (`NONE_SUBMITTED`) |

---

## 1. Intel `intel/intel-graphics-compiler` (`IGC 2.43.9` / `7d929913`)

**Status:** `PREPARED_AWAITING_USER_CONFIRMATION` (`NONE_SUBMITTED`; exact reproducers, `iga64` disassemblies, `XEVB01` seals, and `xe_verify` logs pinned locally).

### Finding IGC-1: Non-Fallthrough `jmpi` Corrupts Linear Pipe-Distance Counters
- **Source Location:** `visa/LocalScheduler/SWSB_G4IR.cpp:1769-1775, 8811` (`SWSBDepDistanceGenerator::run`).
- **Root Cause:** Mutable `indexes->integerIndex` and `LB` propagate linearly across consecutive basic blocks in layout order rather than joining CFG predecessors. Unreachable fallthrough instructions immediately after an unconditional or divergent `jmpi` inflate `integerIndex`, producing stale `@N` distances or pushing live writes past `SWSB_MAX_ALU_DEPENDENCE_DISTANCE = 11`.
- **Local Reproducers (`Phase 2`, `docs/evidence/intel-xe-investigation-202612/INVESTIGATION.md`):**
  - `gpu/intel/xe/corpus/ocloc_high_grf_256_{bmg,lnl,ptl}.bin` (`err_inst=79`, `L1200: asr r4.0 r148.0 31 {Compacted,I@4}` after `mul -> add -> (W&~f0.0) jmpi L1200 -> [dead L1176: mov r182; jmpi L1664]`; sealed in `docs/evidence/intel-xe-investigation-202612/ocloc_high_grf_256_bmg.xevb`).
  - `gpu/intel/xe/corpus/ocloc_dpas_gemm_{bmg,lnl,ptl}_{128,256}.bin` (`err_inst=36`, `L448: shl r4.0 r1.7 6:w` missing `{I@7}` after `(W) jmpi L448 -> [dead L320..L400]`).

### Finding IGC-2: Missing Cross-Pipe Flag-Register (`f0.0`) RAW Tracking
- **Source Location:** `visa/LocalScheduler/SWSB_G4IR.cpp:8111` (`if (curBucket < globalRegisterNum) // Only need track GRF RAW dependence`).
- **Root Cause:** Non-GRF buckets (`ARF_F` flag registers) are skipped for RAW insertion, unlike Mesa BRW (`brw_lower_scoreboard.cpp:1270-1277`), so a `PIPE_FLOAT` consumer reading `f0.0` written by `PIPE_INT` lacks `@N` synchronization.
- **Local Reproducers (`Phase 2`):**
  - `gpu/intel/xe/corpus/ocloc_flash_attn_{bmg,lnl,ptl}_{128,256}.bin` (`err_inst=19` Xe2 / `err_inst=20` Xe3: `cmp (lt)f0.0` in `PIPE_INT` followed `3` `INT` ops later by `(~f0.0) mov r26.0:f r24.0:f` in `PIPE_FLOAT` with no `{I@3}`).

### Finding IGC-3: Indirect Address `shr a0.0` Missing `{A@1}` & Loop-Backedge `PIPE_FLOAT` WAR
- **Evidence Source:** Phase 5 (`docs/evidence/intel-unified-qual-202612/RECEIPT.md`), auditing OpenCL `.cl` compilations (`gpu/intel/qual_suite/workloads/sources/`):
  - **`shr a0.0` missing `{A@1}`:** `ocloc_tsnc_mlp_decode_*` (`tsnc_mlp_decode.cl`, `err_inst=620..660`) and `ocloc_flash_attn_coop_*` (`flash_attn_coop.cl`, `err_inst=31..47`) write indirect address `ARF` register `a0.0` via `shr a0.0 ...` without emitting `{A@1}` before the dependent integer instruction.
  - **Loop-backedge `PIPE_FLOAT` WAR:** `ocloc_matmul_dpas_bf16_*` (`matmul_dpas_bf16.cl`, `err_inst=44`), `ocloc_coop_vec_matvec_*` (`coop_vec_matvec.cl`, `err_inst=32..33`), and `ocloc_quant_int4_gemm_*` (`quant_int4_gemm.cl`, `err_inst=46..50`) read operand GRFs in `PIPE_FLOAT` (`mad :f`) right before backedge `jmpi`, while the loop header executes only `PIPE_INT` instructions and overwrites those GRFs on the next iteration without `{F@1}` or `{A@}` synchronization.
  - Contrast: All `12/12` Phase 5 `omega-tile` Tile-SPV binaries compiled through `ocloc` passed `xe_verify` cleanly (`rc=0`).

---

## 2. Intel `intel/intel-xpu-backend-for-triton` (`fbaf8511`)

**Status:** `NONE_REQUIRED_CLEAN` (negative-for-defects result documented for scientific completeness).

- **Input Artifact:** `/Users/drakestapleton/workspace/intel-ref/intel-xpu-backend-for-triton` commit `fbaf8511b93b39d67606fac3da10d36c10511337`, `utils/TritonKernelRunner/tests/dot/kernel.spv`, lowered via `ocloc 26.44.40734.8 -spirv_input` across `bmg`/`lnl`/`ptl` x `128`/`256` GRF (`gpu/intel/xe/corpus/ocloc_triton_dot_{bmg,lnl,ptl}_{128,256}.bin`).
- **Audit Result:** `6/6` binaries passed `xe_verify` (`rc=0`, `0` hazards) and `iga64` differential parity (`0` mismatches across `1,577` to `1,728` instructions and `64` TF32 `dpas.8x8` instructions per binary; sealed in `docs/evidence/intel-xe-investigation-202612/ocloc_triton_dot_bmg_128.xevb`). No upstream bug report is needed for this artifact.

---

## 3. Mesa `mesa/mesa` (`d3833b65`, Local `coopvec-offline-r3` `7c5787cf`)

**Status:** `PREPARED_AWAITING_USER_CONFIRMATION` (`NONE_SUBMITTED`; local commits `8f90dc8` and `7c5787cf2750ca9a879c00ced1f95e323c9591d9`, physical Intel hardware `BLOCKED_HARDWARE`).

### Baseline & Local Repair Patchset (`8f90dc8` + `7c5787cf`)
- **Base Jay (`4/4` clean):** `jay_{bmg,ptl}_{120,raw}` in `gpu/intel/xe/corpus/` passed `xe_verify` (`rc=0`).
- **Pre-fix CoopVec Findings (Phase 2 on early `8f90dc8` extraction):** `7/12` `VK_NV_cooperative_vector` bins exhibited `DPAS dst == src1` aliasing (`jay_register_allocate.c:758-761, 1026` `may_tie = true`; sealed sample `docs/evidence/intel-xe-investigation-202612/jay_coopvec_bmg_case_12.xevb`) and `bmg/case_16` exhibited conditional `if` skip-path `PIPE_INT` RegDist loss (`jay_lower_scoreboard.c:777-792`).
- **Local Fixes Verified in Phase 4 (`7c5787cf`, `docs/evidence/mesa-coopvec-202612/VERIFICATION_RECEIPT.md`):**
  1. `src/intel/compiler/jay/jay_register_allocate.c`: Disallow `DPAS` `dst` coalescing/aliasing with `src1` or `src2` while preserving `dst == src0` accumulator coalescing.
  2. `src/intel/compiler/jay/jay_lower_scoreboard.c`: Full physical-CFG forward RegDist dataflow (`IF -> ENDIF` `UIP` skip edges), `inst_def_footprint` expansion for `SEND` `UGPR` operands, and `a0` (`J_ADDRESS`) / `s0` (`GATHER`) `@1` tracking (`last_sync` preserved when `need_dist1` applies).
  3. `src/intel/tools/intel_dev_info.c:196`: Fixed `char c` -> `int c = getopt_long(...)` on `aarch64`.
  4. **Offline Gate Results (`7c5787cf`):** `spirv_tests` (`30/30`), `jay_tests` (`24/24`), `anv_tests` (`11/11`), `VK_NV_cooperative_vector` gated `false` by default in `anv_physical_device.c` (`ANV_EXPERIMENTAL_COOPVEC=1` tested on BMG + PTL stub across `19` pipelines), Fossilize `google-meet-clvk/{Relight,BgBlur}` (`10/10` each), and **`38/38` `xe_verify rc=0`** (`BMG 19/19`, `PTL 19/19`, `0` hazards).

### Remaining Mesa Jay Finding Isolated in Phase 5 (`RECEIPT.md`)
- **`jay_quant_int4_gemm_{xe2,xe3_ptl}` (`rc=72`, `err_inst=42` at `EOT`):** Instruction `12` (`send.ugm r12 r10 ... {$7}`) acquires `$7` before `L184`; when `k == 0` takes `(f0.1) break L472`, execution reaches `send.gtwy {EOT}` without draining `$7` (`quant_int4_gemm.vk.spv` / `.comp`).
- **Compacted `math.exp` disassembly note:** `jay_flash_attn_coop_{xe2,xe3_ptl}` passes `xe_verify` (`rc=0`), while `iga64 -d` errors on compacted `math.exp` (`0x38`) unless compaction is disabled (`iga64_diff=NA` in Phase 5).

## Pre-Submission Gate Checklist
Before opening any upstream Mesa MR or IGC issue:
1. Physical Intel Xe2/Xe3 hardware run (`BLOCKED_HARDWARE` here) confirming `VK_NV_cooperative_vector` CTS and live EU execution where applicable (`anv_physical_device.c` stays `false` by default).
2. Explicit user confirmation authorizing public upstream filing on `gitlab.freedesktop.org/mesa/mesa` and/or `github.com/intel/intel-graphics-compiler`.
