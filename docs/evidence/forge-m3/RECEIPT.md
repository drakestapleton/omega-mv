# Forge Milestone 3 Evidence Receipt: Pure Seeded-OM-2 MoE, MR-MoE 128-Wide Compaction, OM4 Reversible Feistel, Tile Recipes 26..30 & Evidentia Proofs (`train/forge/`, `gpu/tile/`)

- **Date:** 2026-12-18
- **Repository:** `omega-mv` (`https://interplane.io/drakestapleton/omega-mv`)
- **Base Commit:** `9f89f4e5f` (Milestone 2 landed on Interplane `main`)
- **Scope Labels:**
  - `host_cpu_macos_a64=HOST_VERIFIED` (Apple Silicon M2 macOS)
  - `host_cpu_spark_a64=HOST_VERIFIED` (NVIDIA DGX Spark Grace ARMv9 Linux)
  - `qemu_x86_64=EXERCISED_EMULATED` (`qemu-x86_64` on Spark)
  - `physical_gb10_gpu=MICROKERNEL_SASS_PASS` (`run_gb10` 4096-tile `mxfp4_moe_gemm` x 100 launches on live 48-SM DGX Spark GB10 SM121 inside `spark-window` `20261219T004718Z-8fa30f`; `XID_DELTA=0`; `q36-serve` `:18091` verified `HTTP 200` after release)

## What Changed

1. **Pure OM-2 MoE, 128-Wide MR-MoE & OM4 Reversible Feistel (`train/forge/moe/router.om`, `compact_mrmoe.om`, `rev_feistel.om`):**
   - `router.om`: Softmax top-k, DeepSeek-V3 sigmoid routing + unbiased weight normalization, shared & fine-grained experts, router z-loss, sequence aux loss, adaptive bias update, and node-limited two-level hierarchical routing.
   - `compact_mrmoe.om`: 128-wide causal prefix-sum compaction (`100%` active tile occupancy, zero future-token peek), async causal-lag scheduler (`FG_COMPACT_ERR_ACAUSAL=2` on `lag=0`), and static-shape padded-slot PP+MoE packer/unpacker.
   - `rev_feistel.om`: Exact integer OM4 reversible Feistel residual layers (0-ULP drift across 1,024 steps) and explicit 4/3 iso-FLOP accounting.
2. **Tile IR & Zero-CUDA GPU Dispatch (`gpu/tile/{ir.om,emit_sm121.om,emit_sm90.om,oracle.om,gate.om}`, `train/forge/core/gpu_dispatch.om`):**
   - Extended `gpu/tile/` with recipes 26..30 (`bf16_block_gemm`, `fp8_e4m3_block_gemm`, `fp8_e5m2_block_gemm`, `fp8_moe_grouped_gemm`, `fsdp2_fp8_cast`) preserving `ratchet_fnv64=0x514d53b95bfdb670`.
   - Added `gpu_dispatch.om` for Zero-CUDA NVRM ioctl / VFIO-PCI primary dispatch on Spark GB10 plus optional x86_64 `libcuda.so.1` fallback.
3. **Evidentia OMEV02 Proofs (`train/forge/proofs/`):**
   - `mrmoe_prefix_causality.evp` / `.omev2`: axiom-free (`decls=50`, `axiom_mask=0`, root `e9d77a099a2e9fbb8a0428a59826efe0c7b5dafa559366ca13c3c293bdf2861a`).
   - `om4_feistel_exact_inv.evp` / `.omev2`: axiom-free (`decls=58`, `axiom_mask=0`, root `5fddd9c9b2485e5bd697ecded86d3adde4fc960362ad0a17fd44925833757ab0`).
   - Negative controls: both `*_bad.evp` rejected (`rc=86`) and both 1-bit tampered `.omev2` copies rejected (`rc=74`).
4. **M3 Gate, Tests & Units (`train/forge/tests/test_m3.om`, `train/forge/gate_m3.sh`, `train/units.tsv`):**
   - Registered `forge_m3_test` in `train/units.tsv` and verified 53 checks across MoE routing, 128-wide compaction, PP+MoE padding, 1,024-step 0-ULP Feistel inversion, and Zero-CUDA dispatch.

## 3-Platform Verification, Live GB10 & Audit Results

| Check | Platform | Result |
|---|---|---|
| `sh train/forge/gate_m3.sh` (`test_m3` + `tile_gate`) | Apple M2 `a64macos` (`HOST_VERIFIED`) | `TEST_M3 PASS checks=53`, `TILE_UNIFIED_GATE PASS ratchet_fnv64=0x514d53b95bfdb670`, `x86_64` ELF `716836 B` |
| `sh train/forge/gate_m3.sh` (`test_m3` + `tile_gate`) | Spark `a64linux` (`HOST_VERIFIED`) | `TEST_M3 PASS checks=53`, `TILE_UNIFIED_GATE PASS ratchet_fnv64=0x514d53b95bfdb670` |
| `sh train/forge/gate_m3.sh` (`test_m3`) | `qemu-x86_64` (`EXERCISED_EMULATED`) | `TEST_M3 PASS checks=53` |
| Live 48-SM GB10 (`run_gb10`, `spark-window` `20261219T004718Z-8fa30f`) | Spark GB10 SM121 (`MICROKERNEL_SASS_PASS`) | `GB10_TILE_PASS op=mxfp4_moe_gemm tiles=4096 sass_insts=604 sass_bytes=9728 max_reg=54 single_us=170 batch100_us=5516 out_sha256=4e803616615dee0f4261064c7a5926eff6c694a892c17f277c9df173ec58efdf`, `XID_DELTA=0`, `:18091` `HTTP 200` |
| 21.9M dense+MoE host step (`params=21896448`) | Spark `a64linux` (`HOST_VERIFIED`) | `GB10_20M_FORGE params=21896448 router_optim_10steps_us=16` |
| `omega-inspector scan --strict` + 672B `OMSC01` capsule | Apple M2 `a64macos` | `CLEAN` (`reg_over=0`, `param_over6=0`), 672B capsule `PASS`, 1-bit tamper `rc=61` |
| `evidentia_kernel_v2 --verify-v2 --no-axioms` (2 proofs + 4 negative controls) | Apple M2 `a64macos` | Both `OMEV02_KERNEL_V2_PASS` (`axiom_mask=0`), both `*_bad.evp` `rc=86`, both tampered `.omev2` `rc=74` |
| `train/units-gate.om` (`forge_m3_test` vs `seed/out/omc.sha256`) | Spark `a64linux` | `ok unit forge_m3_test bytes=275084 sha256=e6d69a2f60b9fc68f56c5d0971a982488d66fc589a7222ae38cb9cf03ec731ac` |
| 4-mutant self-check (router bias sign, causal non-peek, Feistel inversion, PP+MoE padding) | Apple M2 `a64macos` | 4/4 mutants caught (`rc=1`), clean suite restored and re-passed |
