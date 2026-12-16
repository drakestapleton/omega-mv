# Pure-Omega Physics-Synthesizing, Proof-Carrying Tile Compiler (`gpu/tile/`)

**What this unlocks:** Describe an LLM inference kernel once using composable tile primitives, load any GPU or CPU row from `seed/ng/target/chips.tsv` (or 1-read `OMCH01` binary cache) without recompiling, remove arbitrary fixed compiler caps, prove zero register spills and physical contracts statically before emitting code, synthesize optimal branchless schedules against Shannon bit-entropy and live-calibrated Roofline physics floors, and emit verified machine binaries across Intel SPIR-V 1.2, native Intel Xe2/Xe3/Xe3P 128-bit EU ISA, native NVIDIA SM121 SASS, and native 128-bit AArch64 NEON SIMD (`a64linux` & `a64macos`).

Every compiler pass, physics synthesizer, verifier, oracle, and gate in `gpu/tile/` is authored in pure seeded OM-2 compiled by pinned `seed/out/omc` (`6ac2b1e7bd9b37f8800a0199960f9cb8170707d9fc58f51f3f00125a2d070173`), with zero C, zero LLVM, zero IGC, zero CUDA, and zero Python runtime scaffolding.

## Core Innovations Beyond Fixed-Cap Compilers

1. **Zero Artificial Caps & Zero Static BSS Bloat (`sha256_dyn.om`, `ir.om`, `budget.om`, `synth.om`):** Dynamically growing OM-2 `enlarge` pools remove fixed node (`16`), register (`64`), opcode (`<= 7`), and buffer (`16 MiB`) limits while keeping standard (`<= 64`-node) cold CLI runs down at `6` syscalls (`1 mmap`, `0 mremap`) and `0 B` static `sh_dat` BSS. Verified on a `256`-node Stress DAG for 256-GRF Arc Pro B60.
2. **OCP MXFP4 `E2M1` Binary32 Lower-16-Bit Zero Theorem + 4,368-State Superoptimizer (`synth.om`, `emit_a64.om`):** Proves `(binary32(q) & 0xffff) == 0` across all `16` `E2M1` states, all `4,096` `(E2M1, E8M0)` pairs, and all `256` `FP8 E4M3` states (`4,368/4,368` exhaustive `0-ULP`). Enables 2-register AArch64 NEON `TBL.16B + SHLL.4S #16` zero-branch decode (`28.4x` speedup on Spark Grace, `455-457 us` vs `12,960 us` old loop, `96.06%` Speed-of-Light; `10.69x` speedup on Apple Silicon, `1,780 us` vs `19,029 us`).
3. **Shannon Bit-Entropy + Live Silicon Clock Roofline Floor (`physics.om`):** Computes exact `94 B/tile` (`385,024 B` packed `9 B/tile/expert` for `4,096` tiles vs `409,600 B` 32-bit ABI vs `704,512 B` legacy), calibrates hardware clock dynamically (`3,878-3,890 MHz` Spark X925 / `2,797 MHz` Spark core / `3,182-3,201 MHz` Apple Silicon), and blocks constant/dead-code speed cheats fail-closed.
4. **Independent Proof Verification & Strict Pareto `OMGN01 v2` Ratchet (`gate.om`):** Verifies `EGP3` synthesis proofs independently via `seed/ng/verify/egp3_checker.om` (`1-bit` tamper kill `rc=61`), checks 8 OM-4 adversarial breakers, and enforces fail-closed `exit 74` on any latency, byte, or spill regression (`ratchet_fnv64=0xb63f9593550724d3` identical across `a64macos`, `a64linux`, and `x86linux`).
5. **Sub-millisecond Cold CLI + `OMEM` Proof-Gated Realization Cache (`chip_cache.om`, `tilec.om`):** `emit-spv` (`426 us` cold vs `1,283 us` old verified `old_llm_emit + omega-verify-spv` pipeline = `3.01x` faster) and `emit-xe` (`441 us` cold / `401 us` memo vs `659 us` prior H2H) plus `10/10` SPIR-V 1.2 validation (`spirv-val` + `omega-verify-spv`, including deterministic 4-step Newton-Raphson `rmsnorm_mxfp4_moe`).

## Honest Verification & Hardware Scope Ledger

- **Physical GPU execution status:** `physical_intel_gpu=NOT_RUN`, `physical_amd_gpu=NOT_RUN`, `physical_gb10_gpu=BLOCKED_HARDWARE` (DGX Spark host booted with `nvidia` blacklisted for IORT/VFIO work per `BOARD.md` `BLOCKED_BOOT_IORT_REQUIRED`; `XID_DELTA=0`).

| Milestone / Gate | Scope & Method | Key Verified Evidence |
| --- | --- | --- |
| **M1-M5 Baseline (`gpu/tile/`)** | `HOST_VERIFIED` across `a64macos`, `a64linux`, `EXERCISED_EMULATED` `x86linux` | `27` chips, `10/10` SPIR-V 1.2 (`v2025.4` + `v2026.4`), `0-ULP` `sha256=be721c85...`, `8/8` `OM3C01` tamper kills, `8/8` Xe2 EU + SWSB kill, `4/4` SM121 SASS (`monk_check` `hazards=0`, `rc=12`/`17` kills), `run_gb10 --host-only` |
| **Physics & Synthesis Upgrade (`2026-12-16`)** | `HOST_VERIFIED` on DGX Spark Grace (`a64linux`), Apple Silicon (`a64macos`), and `qemu-x86_64` (`x86linux`) | `tilec selftest` `positive=50 controls=22/22`, `tile_gate` `ratchet_fnv64=0xb63f9593550724d3`, `4,368/4,368` superopt + `EGP3` tamper kill, `256`-node no-caps DAG, `28.4x` NEON speedup (`455 us` vs `12,960 us`), `3.01x` verified cold CLI SPV speedup (`426 us` vs `1,283 us`), `385,024 B` Shannon floor (`docs/evidence/tile-physics-synth-20261216/RECEIPT.md`) |

## One-Command Reproduction

```bash
PREFIX="gpu/tile/sha256_dyn.om seed/ng/target/target_desc.om seed/ng/target/chips_tsv.om seed/ng/target/regalloc.om om/encoder/bw_enc_sm121.om gpu/tile/ir.om gpu/tile/budget.om gpu/tile/chip_cache.om gpu/tile/physics.om gpu/tile/synth.om gpu/tile/emit_spv.om gpu/tile/emit_xe.om gpu/tile/emit_sm121.om gpu/tile/emit_a64.om"
cat si/directives/om2.om $PREFIX seed/ng/verify/egp3_checker.om gpu/tile/gate.om | seed/out/omc > /tmp/tile_gate
chmod +x /tmp/tile_gate && /tmp/tile_gate
```
