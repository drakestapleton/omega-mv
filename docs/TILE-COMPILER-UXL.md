# Pure-Omega Table-Driven, Proof-Carrying Tile Compiler (`gpu/tile/`)

**What this unlocks:** Describe an LLM inference kernel once in four hardware-agnostic tile primitives, load any new GPU or CPU row from a 15-column text table (`seed/ng/target/chips.tsv`) with zero compiler recompile, prove statically before code generation that the kernel fits physical registers with zero spills and zero cache or scoreboard hazards, and emit verified binaries across Intel SPIR-V 1.2 (Alchemist SG=8 through Battlemage/Xe3/Crescent Island SG=16), native Intel Xe2/Xe3/Xe3P 128-bit EU ISA (under 2 ms cold compile, zero IGC/LLVM), and native NVIDIA Blackwell SM121 SASS (zero CUDA/PTX/nvcc).

Every compiler pass, verifier, oracle, and gate in `gpu/tile/` is authored in pure seeded OM-2 compiled by pinned `seed/out/omc` (`6ac2b1e7bd9b37f8800a0199960f9cb8170707d9fc58f51f3f00125a2d070173`), with zero C, zero LLVM, zero IGC, zero CUDA, and zero Python runtime scaffolding.

## Why This Matters for UXL Foundation & Intel Arc / Crescent Island

Current GPU inference stacks pay three compounding taxes:

1. **Per-SKU kernel rewrites:** Every new Intel generation (Alchemist SG=8, Battlemage B580 128 GRF, Arc Pro B60 256 GRF, Panther Lake Xe3, Crescent Island Xe3P) and every cross-vendor target (NVIDIA Blackwell SM121, AMD MI300X) forces duplicate kernel trees and fragile compiler tuning.
2. **Silent register spills and multi-second JIT stalls:** When an FP8 or MXFP4 MoE kernel overflows registers or shared local memory (SLM), general-purpose JITs silently spill to scratch memory, collapsing decode throughput while taking 2 to 15 seconds per cold compile.
3. **Unverifiable kernel benchmarks:** Reward-hacking bugs (fast-math shortcuts, uninitialized reads, hardcoded constants, missing bounds checks, or shaved synchronization stalls) slip past standard unit checks.

`gpu/tile/` closes all three gaps mechanically inside one inspectable pipeline:

- **One table (`seed/ng/target/chips.tsv`, 27 chips):** Adding a future chip (`future-chip-2030`) requires appending one TSV row, with zero compiler recompile.
- **Static zero-spill proof before emission (`gpu/tile/budget.om`):** Runs linear-scan allocation (`seed/ng/target/regalloc.om`) + physical hardware contracts (`SMEM`, `NGPR`, `SUBGROUP`, `MMA`, `L2`, Omega X `<= 25%` L0I cap, OM-3 `ObserverMask=0x01`) and fails closed (`exit 72`) with zero bytes emitted on any overflow. Every passing compile seals a tamper-evident 96-byte `OM3C01` certificate (`exit 61` on any 1-bit flip or forged spill count).
- **Order-independent `SEMANTIC_ID` (`gpu/tile/ir.om`):** Independent DAG stages inserted as `(A, B)` or `(B, A)` hash to the exact same 32-byte FIPS 180-4 SHA-256 `SEMANTIC_ID`, proving cross-vendor semantic identity across Intel Xe1/Xe2/Xe3P, NVIDIA SM121, and AMD MI300X.
- **Sub-2 ms native Intel Xe2/Xe3/Xe3P emission + SWSB audit (`gpu/tile/emit_xe.om`):** Emits 128-bit EU ISA (IGC `ModelXe2.hpp` opcodes + `Op::DPAS=0x59`) in `1.29 to 1.97 ms` end-to-end cold compile and runs an independent SWSB scoreboard auditor (`txAuditXeIsa`) that kills zero-SWSB mutants (`exit 72`).
- **Flagship fused 2-expert MXFP4 MoE GEMM (`mxfp4_moe_gemm`):** Loads activations once into 16 registers, unpacks both experts' OCP MXFP4 E2M1 nibbles strictly in registers via integer bit-shifts (zero LUTs, zero SLM spills), and applies E8M0 shared exponents + top-2 router gates in a single pass with `67/67` + `1/1` (`68/68`) mutant extinction and 0-ULP IEEE-754 parity.

## Honest Verification & Hardware Scope Ledger

- **Physical GPU execution status:** `physical_intel_gpu=NOT_RUN`, `physical_amd_gpu=NOT_RUN`, `physical_gb10_gpu=BLOCKED_HARDWARE` (all verification results below are strictly `HOST_VERIFIED`, `ISA-VALIDATED`, or `EXERCISED_EMULATED`).

| Milestone / Gate | Scope & Verdict | Verified Evidence |
| --- | --- | --- |
| **M1: Universal 27-chip table + Tile IR + Static Zero-Spill Proof + `OM3C01` certs** | `HOST_VERIFIED` across macOS `a64macos`, Spark `a64linux`, `EXERCISED_EMULATED` `x86linux` | `NG-CHIPS-TSV-GATE` `chips=27 controls=6`, `NG-REGALLOC-GATE` `checks=29 controls=5`, `46` positive matrix checks, `8/8` 1-bit `OM3C01` tamper kills (`rc=61`), zero-recompile `future-chip-2030` verified (`docs/evidence/tile-compiler-m1-20261216/RECEIPT.md`) |
| **M2: Proof-Gated Tile-to-SPIR-V 1.2 Backend (All 7 Ops) + 0-ULP Oracle** | `HOST_VERIFIED` across macOS `a64macos`, Spark `a64linux`, `EXERCISED_EMULATED` `x86linux` | `9/9` `spirv-val --target-env opencl2.2` verified (`v2025.4` + `v2026.4`), `9/9` `omega-verify-spv` + KernelFoundry PR #15 scanner `hazard_mask=0`, `7/7` kernels `wrong=0 unwritten=0` 0-ULP parity, `mxfp4_moe_gemm` `67/67 + 1/1` mutant extinction (`sha256=be721c85...` identical across `intel-xe2` SG=16, `intel-xe-alchemist` SG=8, and `sm121`) (`docs/evidence/tile-compiler-m2-20261216/RECEIPT.md`) |
| **M3: Native Intel Xe2/Xe3/Xe3P 128-bit EU ISA Backend + SWSB Auditor** | `HOST_VERIFIED` / `ISA-VALIDATED` | All 7 ops emitted in `1.29 to 1.97 ms` cold compile; `fp8_gemv` and `xmx_dpas_bf16` byte-identical to IGA-verified `gpu/intel/xe/isa.om`; `mxfp4_moe_gemm` `235` EU insts (`3,760 B`, `max_grf=41`, `sbid_sync=53/53`); zero-SWSB mutant killed (`rc=72`, zero bytes written) (`docs/evidence/tile-compiler-m3-20261216/RECEIPT.md`) |
| **M4: Native NVIDIA SM121 Blackwell SASS Backend + Monk Antibodies #1-#17 + Zero-CUDA GB10 Runner** | `HOST_VERIFIED` / `ISA-VALIDATED`; live physical GB10 execution `BLOCKED_HARDWARE` | `mxfp4_moe_gemm` (`604` insts, `9,728 B`, `max_reg=54 < 62`), `mxfp4_gemv` (`319` insts), `rope_f32` (`29` insts) all `MONK` `hazards=0`; stall-underflow mutant killed (`rc=17`); 1-bit tamper killed (`rc=12`); static `run_gb10` (`ldd: not a dynamic executable`) `--host-only` verified (`docs/evidence/tile-compiler-m4-20261216/RECEIPT.md`) |
| **M5: Unified 3-Lock Gate + OM-4 Adversarial Breaker + Immortal Omega `OMGN01` Ratchet** | `HOST_VERIFIED` across macOS `a64macos`, Spark `a64linux`, `EXERCISED_EMULATED` `x86linux` | `TILE_UNIFIED_GATE` `locks=3/3 positive=46 spv=9/9 xe_isa=7/7 sm121=3/3 om4_breaker=8/8 omgn01_ratchet=OK reg_kill=2/2` (`docs/evidence/tile-compiler-m5-20261216/RECEIPT.md`) |

### Explicit Physical Hardware Boundaries

- **Physical Intel GPU execution (Arc A770M / B580 / B60 / Panther Lake / Crescent Island):** `NOT_RUN` (no physical Intel GPU attached to build hosts; ready for external Intel hardware execution using the emitted SPIR-V 1.2 modules and Xe2/Xe3 binaries).
- **Physical AMD GPU execution (MI300X `gfx942`):** `NOT_RUN`.
- **Physical NVIDIA GB10 SM121 execution:** `BLOCKED_HARDWARE` on 2026-12-16 (DGX Spark host booted with `nvidia` kernel module blacklisted for IORT/VFIO work per `BOARD.md` `BLOCKED_BOOT_IORT_REQUIRED`; `XID_DELTA=0`, zero GPU touched; `run_gb10` is built and `--host-only` verified ready to run once the driver/VFIO window is active).

## One-Command Reproduction

```bash
# Build and run the unified 3-lock gate on Linux AArch64 (DGX Spark)
cat si/directives/om2.om seed/ng/sha256.om seed/ng/target/target_desc.om \
  seed/ng/target/chips_tsv.om seed/ng/target/regalloc.om \
  om/encoder/bw_enc_sm121.om gpu/tile/ir.om gpu/tile/budget.om \
  gpu/tile/emit_spv.om gpu/tile/emit_xe.om gpu/tile/emit_sm121.om \
  gpu/tile/gate.om | seed/out/omc > /tmp/tile_gate
chmod +x /tmp/tile_gate
/tmp/tile_gate
```
