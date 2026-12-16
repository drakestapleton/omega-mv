# Verification Receipt: Pure-Omega Tile Compiler Milestone 2 (Tile-to-SPIR-V 1.2 + 0-ULP Oracle)

- **Date:** 2026-12-16
- **Base Commit (Interplane `main`):** `87dd2e5aa231441a83f474474a2bd329959fbeb6`
- **Compiler Pin (Spark AArch64 `seed/out/omc`):** `6ac2b1e7bd9b37f8800a0199960f9cb8170707d9fc58f51f3f00125a2d070173`
- **Scope:** `HOST_VERIFIED` (Apple Silicon macOS `a64macos`, DGX Spark Linux `a64linux`, and `EXERCISED_EMULATED` static `x86linux` ELF via `qemu-x86_64`)
- **Physical Intel GPU Execution:** `NOT_RUN`
- **Physical AMD GPU Execution:** `NOT_RUN`
- **Physical NVIDIA GB10 GPU Execution:** `NOT_RUN` (scheduled for Milestone 4)

## Deliverables

- `gpu/tile/emit_spv.om` — Proof-gated Tile-to-SPIR-V 1.2 OpenCL Kernel backend unifying all 7 recipes (`fp8_gemv`, `mxfp4_gemv`, `rope_f32`, `sdpa_tile`, `xmx_dpas_bf16`, `gdn_step`, and flagship fused 2-expert top-2 gated `mxfp4_moe_gemm`) with chip-table `SubgroupSize=8/16` specialization and fail-closed budget gating before emission.
- `gpu/tile/oracle.om` — Standalone pure seeded OM-2 0-ULP IEEE-754 reference oracle and bit-exact comparator (`tile_oracle`) for `mxfp4_moe_gemm` (`4096` tiles).
- `gpu/tile/tilec.om` — Extended CLI with `emit-spv` and 14 positive/negative `selftest` controls.
- `gpu/tile/README.md` — Updated with Milestone 2 architecture and commands.

## Observed Verification Output

| Gate / Check | Host / Tool | Result |
| --- | --- | --- |
| `tilec` 2x deterministic rebuild | Spark `a64linux` | `PASS` (`SHA256=1cf08d41d2be8bbe0780c52c07c2c4227da982f11925f2e6b11b9e4b2314b8dd`) |
| `tilec` 2x deterministic rebuild | Spark `x86linux` static ELF | `PASS` (`SHA256=c2b6f0486bcab31c93bf76d0907d25d05fb60b57bd30778976ba85451f34696b`) |
| `tile_oracle` 2x deterministic rebuild | Spark `a64linux` | `PASS` (`SHA256=618745c5fd2233877316baaf13087294186261ea0a7824d6f6b4589b7da6f843`) |
| `tilec selftest` | macOS `a64macos`, Spark `a64linux`, `qemu-x86_64` | `PASS` (`positive=46 controls=14/14 zero_spill=PROVED om3c01=96B tamper_kill=8/8 future_chip_2030=OK spv_emit=7/7`) |
| `spirv-val --target-env opencl2.2` (9 modules: 7 `intel-xe2` + `intel-xe-alchemist` SG=8 + `sm121` portable) | macOS `v2026.4` & Spark `v2025.4` | `PASS` (`9/9` on both hosts) |
| `omega-verify-spv audit --json` (`gpu/spirv/verify.om`) | Spark `a64linux` | `PASS` (`9/9`, `hazard_mask=0` on all 9 modules) |
| KernelFoundry PR #15 Python scanner (`audit_spirv_bytes`) | macOS | `PASS` (`9/9`, `hazard_mask=0`, matching float/mutable op counts) |
| 0-ULP Bit-Exact Parity (`llm_run` + `llm_conform` across 6 kernels) | Spark `a64linux` | `PASS` (`wrong=0 unwritten=0` on `fp8_gemv`, `mxfp4_gemv`, `rope_f32`, `sdpa_tile`, `gdn_step`, `xmx_dpas_bf16`) |
| 0-ULP Bit-Exact Parity (`mxfp4_moe_gemm` across `intel-xe2` SG=16, `intel-xe-alchemist` SG=8, `sm121`) | Spark `a64linux` | `PASS` (`3/3` bit-identical `n=4096 wrong=0 unwritten=0 sha256=be721c85a7f5382d669766bd53201cba66a6df4506c74df8863202d7ce834be2`) |
| Single-Instruction Mutant Sweep (`mxfp4_moe_gemm`) | Spark `a64linux` (`verify mutate` + `llm_run` + `tile_oracle check`) | `PASS` (`67/67` single-instruction float mutants killed + `1/1` built-in `--mutant` killed = `68/68`) |
| `omega-inspector scan` (`emit_spv.om`, `oracle.om`, `tilec.om`) | macOS | `CLEAN` (`3/3`, `rc=0`, `spill_regs=0`, `unbounded_while=0`) |
