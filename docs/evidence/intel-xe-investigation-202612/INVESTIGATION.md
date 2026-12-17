# Intel Xe2/Xe3 SWSB & DPAS Verifier Investigation (Offline Host Audit)

**What this unlocks for you:** Before shipping a single kernel to Intel Battlemage (`Xe2`), Lunar Lake (`Xe2`), or Panther Lake (`Xe3`) silicon, `omega-mv` now catches hardware synchronization races, register-aliasing faults, and proof-binder tampering automatically in pure seeded Omega (`OM-2`), backed by an independent Evidentia `OMEV02` proof (`0` axioms) and byte-exact `iga64` parity across `61` real GPU kernels.

**Honest Scope:** `HOST_OFFLINE_VERIFIED` (Apple Silicon MacBook `a64macos` + DGX Spark Grace ARMv9 `a64linux`). `physical_intel_gpu=NOT_RUN` (no physical Intel Xe2/Xe3 hardware is attached in this environment; all findings come from static binary decoding, `iga64 -d` differential comparison, dataflow/DPAS analysis, and source correlation against pinned Intel IGC and Mesa compilers).

## Executive Summary

| Metric / Outcome | Verified Result | Notes |
| --- | --- | --- |
| Decoder & `iga64` Parity | `61 / 61` (`0` mismatches) | Every real binary (`encode.om`, `emit_xe.om`, `ocloc`, `triton-spv+ocloc`, `mesa-jay`) matches `iga64 -d` |
| Pure-Omega Kernels (`encode.om` + `emit_xe.om`) | `15 / 15` `PASS_CLEAN` | Fixed 1 cross-pipe WAR in `emit_xe.om` (`math.log` `{A@1}` on `r45`); `tilec` & `tile_gate` green |
| Intel `ocloc 26.44.40734.8` (`IGC 2.43.9`) | `15 / 30` `PASS_CLEAN`, `15 / 30` `HAZARD` | `6/6` Triton `dot` SPIR-V kernels clean (incl. `64` TF32 DPAS each); `3` genuine IGC SWSB defects isolated |
| Mesa `Jay` Vulkan / `VK_NV_cooperative_vector` | `9 / 16` `PASS_CLEAN`, `7 / 16` `HAZARD` | `4/4` base shaders clean; `2` genuine Mesa Jay compiler defects isolated across `7` coopvec shaders |
| Formal Proof (`Evidentia OMEV02`) | `PASS` (`0` axioms, `70` decls) | Replayed independently via `evidentia_kernel_v2 --verify-v2 --no-axioms` on MacBook & Spark |
| Negative & Tamper Controls | `12 / 12` `PASS` (`xe_verify`), `11 / 11` (`xe_decode_gate`) | Catches stripped sync, RAW/WAR, DPAS alias, CFG join omission, undrained SBID, 1-bit `.xevb`/`.omev2` tamper |

## Compiler Sources & Tool Versions Audited

- **`omega-mv` HEAD:** `50232cc46fb1d0789b5ce2e3b0f0cc3a1b743782`
- **Intel IGC / `iga64` / `ocloc`:** `ocloc` `26.44.40734.8` (`IGC 2.43.9`, container `omega-intel-xe:26.44.40734.8-igc2.43.9`); pinned IGC source `/Users/drakestapleton/workspace/intel-ref/intel-graphics-compiler` commit `7d929913109308dde3bf6e7c6ca3bb69eb56bba2`
- **Intel Triton SPIR-V Input:** `/Users/drakestapleton/workspace/intel-ref/intel-xpu-backend-for-triton` commit `fbaf8511b93b39d67606fac3da10d36c10511337` (`utils/TritonKernelRunner/tests/dot/kernel.spv`, lowered via `ocloc -spirv_input` for `bmg`/`lnl`/`ptl` x `128`/`256` GRF)
- **Mesa `Jay`:** `/Users/drakestapleton/workspace/mesa` commit `8f90dc83b01125955d4646b78309533384cdce22` (base `jay_{bmg,ptl}_{120,raw}` + Phase 4 extracted `VK_NV_cooperative_vector` binaries under `docs/evidence/mesa-coopvec-202612/bins/{bmg,ptl}/*.norm.bin`)

## First-Party Finding Fixed in `omega-mv`

1. **`gpu/tile/emit_xe.om` (`tile_rmsnorm_mxfp4_moe`, resolved):**
   - `xe_verify` flagged instruction `92` for a cross-pipe WAR on `r45` (`math.log` in `PIPE_MATH` immediately preceded by `{A@1}` or followed without proper pipe serialization, plus a redundant `tx_waitdst 0` and an `eq opc 56` SBID check bypass).
   - Fixed the encoded SWSB token at `gpu/tile/emit_xe.om` (`0x80102038 -> 0x80100938`, `{A@1}` on `math.log`), removed the synthetic wait/bypass, and wired `xvAuditBinBuf` directly into `txAuditXeIsa` (`gpu/tile/emit_xe.om`).
   - Regenerated `gpu/intel/xe/corpus/tile_rmsnorm_mxfp4_moe.bin` (`4560` B, `285` instructions, SHA-256 `edc0939d18213045014058827f9fb116fe7080b5ddd981857d652800ad1df943`) and its `iga64 -p=2 -d` disassembly. All `15/15` Omega `encode.om` and `emit_xe.om` kernels now pass `rc=0`.

## Genuine Upstream Hazards Isolated & Root-Caused

Every `rc=72` hazard on external compiler output was manually cross-checked against `iga64` disassembly and pinned IGC/Mesa compiler sources before concluding. Zero heuristics were weakened to hide real bugs.

### 1. IGC 2.43.9: Non-Fallthrough `jmpi` Corrupts Linear Pipe-Distance Counters (`SWSB_G4IR.cpp:1769-1775, 8811`)
- **Affected Corpus Kernels:**
  - `ocloc_high_grf_256_{bmg,lnl,ptl}` (`err_inst=79`, `L1200: asr r4.0 r148.0 31 {Compacted,I@4}` after `mul r64.3 -> add r148.0 -> (W&~f0.0) jmpi L1200 -> [dead fallthrough L1176: mov r182; jmpi L1664]`)
  - `ocloc_dpas_gemm_{bmg,lnl,ptl}_{128,256}` (`err_inst=36`, `L448: shl r4.0 r1.7 6:w` missing required `{I@7}` after `(W) jmpi L448 -> [dead fallthrough L320..L400]`)
- **Mechanism:** `SWSBDepDistanceGenerator::run` (`visa/LocalScheduler/SWSB_G4IR.cpp:1769-1775, 8811`) passes mutable `indexes->integerIndex` and `LB` linearly from basic block `B` to `B+1` in layout order rather than joining CFG predecessors. In `high_grf_256`, the unreachable fallthrough instructions (`mov r182`, `jmpi L1664`) inflate `integerIndex` by `+2`, causing `{I@4}` to be emitted at actual `INT` distance `2`. In `dpas_gemm`, the intervening loop block adds `+8` to `integerIndex`, pushing `r1.7`'s last write past `SWSB_MAX_ALU_DEPENDENCE_DISTANCE = 11` and dropping the `{I@7}` wait completely.

### 2. IGC 2.43.9: Missing Cross-Pipe Flag-Register (`f0.0`) RAW Tracking (`SWSB_G4IR.cpp:8111`)
- **Affected Corpus Kernels:** `ocloc_flash_attn_{bmg,lnl,ptl}_{128,256}` (`err_inst=19` on Xe2 `bmg`/`lnl`, `err_inst=20` on Xe3 `ptl`).
- **Disassembly Evidence (`ocloc_flash_attn_bmg_128.iga:18-21`):**
  - Inst `16`: `cmp (32|M0) (lt)f0.0 null:d r24.0:d 0:w {I@1}` (`PIPE_INT` writes `f0.0`)
  - Inst `17`: `add (32|M0) r22.0:d ...` (`PIPE_INT`)
  - Inst `18`: `and (32|M0) r4.0:w ...` (`PIPE_INT`)
  - Inst `19`: `(~f0.0) mov (32|M0) r26.0:f r24.0:f` (`PIPE_FLOAT` reads `f0.0` at cross-pipe `INT` distance `3`, with no `{I@3}`).
- **Mechanism:** `visa/LocalScheduler/SWSB_G4IR.cpp:8111` skips RAW dependency insertion for non-GRF buckets (`if (curBucket < globalRegisterNum) // Only need track GRF RAW dependence`), whereas Mesa BRW (`mesa/src/intel/compiler/brw/brw_lower_scoreboard.cpp:1270-1277`) explicitly tracks cross-pipe `flags_read` RAW synchronization on Gfx12.5+. Note that inst `21` `(f0.0) add3 ... {F@1}` only receives `{F@1}` for the `r26.0` WAW, never synchronizing `f0.0`.

### 3. Mesa Jay: `may_tie = true` Permits Illegal DPAS `dst == src1` Aliasing (`jay_register_allocate.c:758-761, 1026`)
- **Affected Corpus Shaders (6 of 12 `VK_NV_cooperative_vector` binaries):**
  - `bmg/case_06` (`err_inst=1239`: `dpas.8x8 r56:f r48:f r56:hf r28.0:hf`)
  - `bmg/case_12` (`err_inst=341`: `dpas.8x8 r16:f null:f r16:hf r92.0:hf`)
  - `ptl/case_06` (`err_inst=1266`: `dpas.8x8 r16:f null:f r16:hf r44.0:hf`)
  - `ptl/case_12` (`err_inst=143`: `dpas.8x8 r16:f r32:f r16:hf r8.0:hf`)
  - `ptl/case_16` (`err_inst=418`: `dpas.8x8 r8:d null:d r8:b r32.0:b`)
  - `ptl/case_18` (`err_inst=150`: `dpas.8x8 r24:f r40:f r24:bf r8.0:bf`)
- **Mechanism:** `mesa/src/intel/compiler/jay/jay_register_allocate.c:758-761, 1026` enables `may_tie` on `JAY_OPCODE_DPAS`, allowing the register allocator to assign `dst` and `src1` to identical GRF ranges (`8`-register systolic weight span). Hardware requires `dst` and `src1` non-overlap (enforced in both `mesa/src/intel/compiler/brw/brw_reg_allocate.cpp:606-620` and IGC `visa/LocalRA.cpp:1600-1603`, `visa/LinearScanRA.cpp:1262-1264`). Note: for standalone non-macro DPAS, IGC permits `dst` overlapping `src0`/`src2` (`LocalRA.cpp:1602`), which `ocloc_triton_dot` exercises cleanly on TF32 (`6/6` `PASS_CLEAN`) after `xe_dpas.om` modeled standalone vs `{Atomic}` macro rules faithfully.

### 4. Mesa Jay: Conditional `if` Skip-Path Drops Prior `PIPE_INT` Distance (`jay_lower_scoreboard.c:777-792`)
- **Affected Corpus Shader:** `bmg/case_16.norm.bin` (`err_inst=130`, `L150: mov (16|M0) r109.16<1>:uw r110.0<4;2,2>:ub`).
- **Mechanism:** Immediately before `endif L2048`, an earlier `(f1.0) if` can skip the intervening block; `mesa/src/intel/compiler/jay/jay_lower_scoreboard.c:777-792` assumes control-flow branches drain pipelines or omits CFG edge propagation across the skip path, dropping `{I@7}`/`{I@8}` on `r110.0` (contrast `brw_lower_scoreboard.cpp:458-471, 1179-1218`).

## Negative & Cryptographic Tamper Controls

All `12` negative and tamper controls in `xe_verify` pass (`XE_VERIFY_SELFTEST PASS pos=29/29 neg=12/12`):
- `neg_strip_sync_nop` -> `rc=72` (`CLASS_ARCH_HAZARD`)
- `neg_missing_regdist_raw` -> `rc=72`
- `neg_dpas_dst_src1_alias` -> `rc=72`
- `neg_cfg_join_missing_sync` -> `rc=72`
- `neg_undrained_sbid_eot` -> `rc=72`
- `neg_xe3_missing_scalar_sync` -> `rc=72` (`S@N` scalar pipe on Xe3)
- `pos_bank_conflict_clean` -> `rc=0` with `bc=1` (bank conflict counted separately without false failure)
- `neg_tamper_xevb_1bit` -> `rc=61` (`XEVB01` trailing SHA-256 tamper rejection)
- `neg_tamper_omev_1bit` -> `rc=61` (`OMEV02` `.omev2` tamper rejection)
- Plus `3` explicit `expected_rc=72` IGC 256-GRF high-register regression cases (`ocloc_high_grf_256_{bmg,lnl,ptl}`) verified at `err_inst=79`.

## Artifacts in This Directory

- `xe_swsb_rules.omev2`: Compiled `Evidentia OMEV02` proof artifact (`slab_merkle_root=64a275917f3377e8ffe226e49e1ca7ef2eae9677eddc51fa26de35ef31d282d6`, `0` axioms, `70` decls).
- `CORPUS_RESULTS.tsv`: Machine-readable results table for all `61` real binary artifacts.
- `*.xevb`, `*.xevb.json`: `5` fail-closed `XEVB01` sealed receipts (`ocloc_xmx_dpas_bf16_bmg`, `ocloc_xmx_dpas_bf16_ptl`, `ocloc_triton_dot_bmg_128`, `ocloc_high_grf_256_bmg`, `jay_coopvec_bmg_case_12`).
- `RECEIPT.md`: Reproducible build/run commands, tool SHA-256s, and platform parity logs.
- `SHA256SUMS.txt`: Root-verified checksum manifest (`shasum -a 256 -c` / `sha256sum -c`).
