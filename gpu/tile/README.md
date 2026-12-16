# Pure-Omega Table-Driven, Proof-Carrying Tile Compiler (`gpu/tile/`)

**What this unlocks:** Describe any inference kernel once using four hardware-agnostic tile primitives, load any GPU or CPU datasheet row from `seed/ng/target/chips.tsv` without recompiling the compiler, and prove statically before code generation that the kernel fits registers with zero spills, stays inside shared memory, L2 cache, and L0 instruction-cache caps, and carries a tamper-evident 96-byte `OM3C01` certificate.

Built in pure seeded OM-2 compiled by pinned `seed/out/omc` (zero C, zero LLVM, zero Python scaffolding).

## Architecture (Milestone 1: IR + Hardware Table + Static Zero-Spill Budget Proof)

| Unit | Role |
| --- | --- |
| `seed/ng/target/chips.tsv` | Runtime 27-chip hardware dictionary including `intel-xe-alchemist` (SG=8, 128 GRF), `intel-xe2` (Battlemage B580, SG=16, 128 GRF), `intel-xe2-b60` (Arc Pro B60, SG=16, 256 GRF), `intel-xe3-ptl` (Panther Lake Xe3), `intel-xe3p-cri` (Crescent Island Xe3P, 256 GRF, 32 MiB L2), `sm121` (GB10, 64 regs / 2 scratch, 24 MiB L2), and `amd-mi300x` (`gfx942`). |
| `gpu/tile/ir.om` | Four composable Tile IR primitives (`BIT_UNPACK`, `SYSTOLIC_MMA`, `ORDERED_REDUCE`, `PERSISTENT_LOOP`), seven unified inference recipes (`fp8_gemv`, `mxfp4_gemv`, `rope_f32`, `sdpa_tile`, `xmx_dpas_bf16`, `gdn_step`, `mxfp4_moe_gemm`), order-independent FIPS 180-4 SHA-256 `SEMANTIC_ID`, and concrete SSA live-interval lowering into `seed/ng/target/regalloc.om`. |
| `gpu/tile/budget.om` | Static zero-spill register-budget verifier (`raRunWithBudget` + `raVerifyComplete`), physical contract gate (`SMEM`, `NGPR`, `SUBGROUP`, `MMA`, `L2`, Omega X `<= 25%` L0I crystallization cap, OM-3 `ObserverMask=0x01` + unit-domain checks), and 96-byte `OM3C01` certificate emitter/verifier (`rc=61` on any 1-bit tamper or invariant breach). |
| `gpu/tile/tilec.om` | Standalone CLI (`check`, `verify-cert`, `matrix`, `selftest`) runnable on Linux AArch64, Apple Silicon macOS, and static Linux x86-64. |

## Build & Verify

### Linux AArch64 (DGX Spark / `seed/out/omc`)

```bash
cat si/directives/om2.om \
  seed/ng/sha256.om \
  seed/ng/target/target_desc.om \
  seed/ng/target/chips_tsv.om \
  seed/ng/target/regalloc.om \
  gpu/tile/ir.om \
  gpu/tile/budget.om \
  gpu/tile/tilec.om | seed/out/omc > /tmp/tilec
chmod +x /tmp/tilec
/tmp/tilec selftest --chips seed/ng/target/chips.tsv
/tmp/tilec check --chips seed/ng/target/chips.tsv --chip intel-xe2 --op mxfp4_moe_gemm --cert /tmp/moe.om3c
/tmp/tilec verify-cert /tmp/moe.om3c
/tmp/tilec matrix --chips seed/ng/target/chips.tsv --op mxfp4_moe_gemm
```

### Apple Silicon macOS (`~/.local/bin/omc`)

```bash
{ printf 'target a64macos\nom2\n'; cat \
  seed/ng/sha256.om \
  seed/ng/target/target_desc.om \
  seed/ng/target/chips_tsv.om \
  seed/ng/target/regalloc.om \
  gpu/tile/ir.om \
  gpu/tile/budget.om \
  gpu/tile/tilec.om; } | ~/.local/bin/omc > /tmp/tilec
chmod +x /tmp/tilec && codesign -s - -f /tmp/tilec
/tmp/tilec selftest --chips seed/ng/target/chips.tsv
```

## Fail-Closed Exit Codes

| Exit Code | Meaning |
| --- | --- |
| `0` | Static zero-spill proof and all physical contracts passed; 96-byte `OM3C01` certificate verified. |
| `61` | `OM3C01` certificate tamper or invariant failure (1-bit flip, forged spill count, bad observer mask). |
| `72` | Physical budget refusal (register spill, SMEM overflow, L2 overflow, subgroup/MMA mismatch, or L0I cap breach). |
| `73` | `chips.tsv` missing or malformed. |
| `75` | OM-3 unit-domain overflow (`dom_units > 1`). |
| `76` | OM-3 `ObserverMask` violation (`obs_mask != 0x01`). |

## Honest Hardware Scope (Milestone 1)

- Milestone 1 (`gpu/tile/{ir,budget,tilec}.om`) is `HOST_VERIFIED` across Apple Silicon macOS (`a64macos`) and DGX Spark Linux (`a64linux`).
- Physical Intel GPU execution: `NOT_RUN`.
- Physical AMD GPU execution: `NOT_RUN`.
- Physical NVIDIA GB10 SM121 GPU execution of emitted tile kernels: `NOT_RUN` in Milestone 1 (scheduled for Milestone 4).
