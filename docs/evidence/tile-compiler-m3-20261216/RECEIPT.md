# Verification Receipt: Pure-Omega Tile Compiler Milestone 3 (Native Intel Xe2/Xe3/Xe3P 128-bit EU ISA)

- **Date:** 2026-12-16
- **Base Commit (Interplane `main`):** `55b9474a444e00937e4ca0cd259fe5c26e56a6e8`
- **Compiler Pin (Spark AArch64 `seed/out/omc`):** `6ac2b1e7bd9b37f8800a0199960f9cb8170707d9fc58f51f3f00125a2d070173`
- **Scope:** `HOST_VERIFIED` / `ISA-VALIDATED` (Apple Silicon macOS `a64macos`, DGX Spark Linux `a64linux`, `EXERCISED_EMULATED` static `x86linux` ELF via `qemu-x86_64`)
- **Physical Intel GPU Execution:** `NOT_RUN`
- **Physical AMD GPU Execution:** `NOT_RUN`
- **Physical NVIDIA GB10 GPU Execution:** `NOT_RUN` (scheduled for Milestone 4)

## Deliverables

- `gpu/tile/emit_xe.om` — Proof-gated native Intel Xe2/Xe3/Xe3P 128-bit EU ISA backend for all 7 unified Tile IR recipes (`fp8_gemv`, `mxfp4_gemv`, `rope_f32`, `sdpa_tile`, `xmx_dpas_bf16`, `gdn_step`, `mxfp4_moe_gemm`) plus independent SWSB scoreboard, GRF-ceiling, L0I-cap, and EOT verifier (`txAuditXeIsa`).
- `gpu/tile/tilec.om` — Extended CLI with `emit-xe` and 16 positive/negative `selftest` controls.
- `gpu/tile/README.md` — Updated with Milestone 3 architecture and commands.

## Observed Verification Output

| Gate / Check | Host / Tool | Result |
| --- | --- | --- |
| `tilec` 2x deterministic rebuild | Spark `a64linux` | `PASS` (`SHA256=965770c45bfea45ff81cedf4e7075f34fbf125a4735da53645725fba2fa3474f`) |
| `tilec` 2x deterministic rebuild | Spark `x86linux` static ELF | `PASS` (`SHA256=2aa8f07b2850fde25d465dde1e7defad02c358e84c5fa863b07f67c4101732e9`) |
| `tilec selftest` | macOS `a64macos`, Spark `a64linux`, `qemu-x86_64` | `PASS` (`positive=46 controls=16/16 zero_spill=PROVED om3c01=96B tamper_kill=8/8 future_chip_2030=OK spv_emit=7/7 xe_isa=7/7 swsb_kill=PASS`) |
| Exact-byte parity vs IGA-verified `gpu/intel/xe/isa.om` | Spark `a64linux` | `PASS` (`XE_ISA_CHECK_FP8=BYTE_IDENTICAL_PASS`, `XE_ISA_CHECK_XMX_DPAS=BYTE_IDENTICAL_PASS`) |
| Cold-compile end-to-end latency across all 7 ops (`emit-xe` + `OM3C01` cert) | Spark `a64linux` | `1.29–1.97 ms` (`rope_f32` `1,297 us`, `xmx_dpas_bf16` `1,341 us`, `gdn_step` `1,367 us`, `fp8_gemv` `1,373 us`, `mxfp4_moe_gemm` `1,460 us`, `mxfp4_gemv` `1,824 us`, `sdpa_tile` `1,973 us`) |
| Flagship `mxfp4_moe_gemm` Xe2/Xe3P ISA metrics | macOS & Spark | `235` EU insts, `3,760 B` (`<= 16,384 B` L0I), `max_grf=41`, `sbid_sync=53/53`, `xe_sha256=9022b47cbefa6bf0d84133ce6ed7f73157916fc45e97ad45e11e7d8a546f16a7` |
| CLI Negative Controls (`--mutant` zero-SWSB, `intel-xe-alchemist` SG=8, `sm121`) | Spark `a64linux` | `PASS` (`rc=72` on all 3, `FAIL_CLOSED_ZERO_OUTPUT=PASS`) |
| `omega-inspector scan` (`emit_xe.om`, `tilec.om`) | macOS | `CLEAN` (`2/2`, `rc=0`, `spill_regs=0`, `unbounded_while=0`) |
