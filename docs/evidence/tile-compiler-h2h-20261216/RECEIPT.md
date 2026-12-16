# Head-to-Head Benchmark Receipt: New `gpu/tile/` Stack vs Old Stack (`gpu/spirv/llm_emit.om`, `gpu/intel/xe/isa.om`, `gpu/spirv/verify.om`)

- **Date:** 2026-12-16
- **Base Commit (Interplane `main`):** `bb9455e895c836149085c2d90a3d4e30c08258d7`
- **Compiler Pin (Spark AArch64 `seed/out/omc`):** `6ac2b1e7bd9b37f8800a0199960f9cb8170707d9fc58f51f3f00125a2d070173`
- **Scope:** `HOST_VERIFIED` on DGX Spark Grace ARMv9 (`a64linux`) and Apple Silicon MacBook (`a64macos`)
- **Physical Intel GPU Execution:** `NOT_RUN`
- **Physical AMD GPU Execution:** `NOT_RUN`
- **Physical NVIDIA GB10 Execution:** `BLOCKED_HARDWARE` (`nvidia` kernel driver blacklisted per `BOARD.md` `BLOCKED_BOOT_IORT_REQUIRED`; `XID_DELTA=0`, zero GPU touched)

## 1. Real CLI Cold-Start Compile Head-to-Head (DGX Spark Grace CPU, 20-Run Average)

| Benchmark | Old Stack | New `gpu/tile/tilec` | Delta & What You Gain |
| --- | --- | --- | --- |
| Xe2 `fp8_gemv` 128-bit EU ISA | `659 us/call` (`old_xe_isa`) | `703 us/call` (`emit-xe`) | `+44 us` (`+6.7%`) adds 27-chip `chips.tsv`, zero-spill proof, SWSB audit, SHA-256, `OM3C01`; output byte-identical (`XE_FP8_BYTE_PARITY=EXACT`) |
| SPIR-V 1.2 `mxfp4_gemv` | `715 us/call` (`old_llm_emit`) | `1,004 us/call` (`emit-spv`) | `+289 us` adds 27-chip `chips.tsv`, zero-spill proof, `SG=16` specialization, `SEMANTIC_ID`, `OM3C01` |
| SPIR-V 1.2 Fused `mxfp4_moe_gemm` + 96B `OM3C01` cert | `NOT_SUPPORTED` | `1,163 us/call` (`emit-spv --cert`) | Single-pass 2-expert fused MoE + 96B tamper-evident cert |
| Static binary size | `96,352 B` across 3 binaries (`46,764 + 12,536 + 37,052`) | `213,472 B` single `tilec` | Adds SM121 SASS backend, 27-chip table, linear-scan regalloc, SWSB auditor, `OM3C01`/`HXP1` codecs |

## 2. In-Process Nanosecond Compiler Speed (`gpu/tile/bench_h2h.om`, 500 Iterations via `monons`)

| Pass | Spark Grace (`a64linux`) | Apple Silicon (`a64macos`) |
| --- | --- | --- |
| Static zero-spill proof + `SEMANTIC_ID` + 96B `OM3C01` | `41 us/call` | `29 us/call` |
| Xe2 `xmx_dpas_bf16` 128-bit EU ISA + SWSB audit | `42 us/call` | `83 us/call` |
| Xe2 `fp8_gemv` 128-bit EU ISA + SWSB audit | `83 us/call` | `128 us/call` |
| Xe2 fused `mxfp4_moe_gemm` 128-bit EU ISA + SWSB audit | `96 us/call` | `159 us/call` |
| SPIR-V 1.2 `mxfp4_gemv` (`SG=16`) | `218 us/call` | `250 us/call` |
| SM121 `mxfp4_moe_gemm` SASS (`604` insts, `9,728 B`) + `HXP1` | `260 us/call` | `339 us/call` |
| SPIR-V 1.2 fused `mxfp4_moe_gemm` (`SG=16`) | `364 us/call` | `484 us/call` |

## 3. Real 4,096-Tile 2-Expert MXFP4 MoE Workload Head-to-Head (0-ULP Bit-Exact Parity)

Both stacks produced the identical 0-ULP IEEE-754 SHA-256 digest `be721c85a7f5382d669766bd53201cba66a6df4506c74df8863202d7ce834be2` (`wrong=0 unwritten=0`).

| Metric | Old Stack (Unfused 2x `mxfp4_gemv` + Combine) | New Stack (Fused `mxfp4_moe_gemm`) | Delta |
| --- | --- | --- | --- |
| Real SPIR-V 1.2 execution on `gpu/spirv/llm_run` (5-rep avg, Spark) | `32 ms` (2x `llm_run`, before combine) | `28 ms` (1x `llm_run`, includes gates + combine) | **`1.14x` faster** (`-12.5%` wall time) |
| Kernel launches / dispatches per MoE layer | `3` (Expert 0 + Expert 1 + Combine) | `1` (Fused single-pass) | **`3.0x` fewer launches** (`-66.7%`) |
| Exact DRAM traffic per 4,096 tiles | `704,512 B` (`2x X` + `2x W` + `2x tmp` R/W + `g` + `Y`) | `409,600 B` (`1x X` + `2x W` + `g` + `Y`, `0` intermediates) | **`-41.9%` DRAM bytes (`1.72x` bandwidth efficiency)** |
| SPIR-V 1.2 module words (loaded across dispatches) | `4,990` words (`2 x 2,495`) | `4,361` words (`1` module) | **`-12.6%` SPIR-V words** |
| Xe2 128-bit EU `send.ugm` memory ops | `68+` (`2 x 34` + combine) | `53` | **`-22%+` UGM memory ops** |
| SM121 SASS global `LDG`/`STG` ops | `40+` (`2 x 19` + combine) | `25` | **`-37.5%` global mem ops** |
| L1/L2-hot scalar CPU loop (`25 x 4,096` tiles, `bench_h2h`) | `12.96 ms` Spark / `16.04 ms` MacBook | `14.19 ms` Spark / `17.06 ms` MacBook | **`-8.6%` Spark / `-5.9%` MacBook** (honest note: scalar CPU keeps `X` in L2 cache so dual-accumulator scalar register pressure dominates; memory-bound GPU dispatch benefits from `-41.9%` DRAM traffic) |
| Safety & proof coverage | `0` pre-emit spill/SWSB/Monk gates, `308/308` mutants (6 ops) | Static zero-spill `OM3C01` (`rc=61`/`72`), SWSB audit (`rc=72`), Monk #1-#17 (`rc=17`), OM-4 breaker (`8/8`), `OMGN01` ratchet, `376/376` mutants (7 ops) | Full fail-closed mechanical proof chain |
