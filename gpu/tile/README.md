# Pure-Omega Table-Driven, Proof-Carrying Tile Compiler (`gpu/tile/`)

**What this unlocks:** Describe any inference kernel once using four hardware-agnostic tile primitives, load any GPU or CPU datasheet row from `seed/ng/target/chips.tsv` without recompiling the compiler, and prove statically before code generation that the kernel fits registers with zero spills, stays inside shared memory, L2 cache, and L0 instruction-cache caps, and carries a tamper-evident 96-byte `OM3C01` certificate.

Built in pure seeded OM-2 compiled by pinned `seed/out/omc` (zero C, zero LLVM, zero Python scaffolding).

## Architecture (Milestones 1-5: Complete Proof-Carrying Tile Compiler & 3-Lock Gate)

| Unit | Role |
| --- | --- |
| `seed/ng/target/chips.tsv` | Runtime 27-chip hardware dictionary including `intel-xe-alchemist` (SG=8, 128 GRF), `intel-xe2` (Battlemage B580, SG=16, 128 GRF), `intel-xe2-b60` (Arc Pro B60, SG=16, 256 GRF), `intel-xe3-ptl` (Panther Lake Xe3), `intel-xe3p-cri` (Crescent Island Xe3P, 256 GRF, 32 MiB L2), `sm121` (GB10, 64 regs / 2 scratch, 24 MiB L2), and `amd-mi300x` (`gfx942`). |
| `gpu/tile/ir.om` | Four composable Tile IR primitives (`BIT_UNPACK`, `SYSTOLIC_MMA`, `ORDERED_REDUCE`, `PERSISTENT_LOOP`), seven unified inference recipes (`fp8_gemv`, `mxfp4_gemv`, `rope_f32`, `sdpa_tile`, `xmx_dpas_bf16`, `gdn_step`, `mxfp4_moe_gemm`), order-independent FIPS 180-4 SHA-256 `SEMANTIC_ID`, and concrete SSA live-interval lowering into `seed/ng/target/regalloc.om`. |
| `gpu/tile/budget.om` | Static zero-spill register-budget verifier (`raRunWithBudget` + `raVerifyComplete`), physical contract gate (`SMEM`, `NGPR`, `SUBGROUP`, `MMA`, `L2`, Omega X `<= 25%` L0I crystallization cap, OM-3 `ObserverMask=0x01` + unit-domain checks), and 96-byte `OM3C01` certificate emitter/verifier (`rc=61` on any 1-bit tamper or invariant breach). |
| `gpu/tile/emit_spv.om` | Proof-gated Tile-to-SPIR-V 1.2 OpenCL backend for all 7 unified recipes, including flagship fused 2-expert top-2 gated `mxfp4_moe_gemm` (single-pass register-resident `x[0..15]`, register-only E2M1+E8M0 bit-shift unpack, `ContractionOff`, chip-table `SubgroupSize=8/16`). Refuses fail-closed (`rc=72`) before emission if any physical budget fails. |
| `gpu/tile/emit_xe.om` | Proof-gated native Intel Xe2/Xe3/Xe3P 128-bit EU ISA backend (`IGC ModelXe2.hpp` opcodes, `Op::DPAS=0x59`, `< 2 ms` cold compile) with independent SWSB scoreboard, GRF-ceiling, L0I-cap, and EOT verifier (`txAuditXeIsa` kills zero-SWSB mutants with `rc=72`). |
| `gpu/tile/emit_sm121.om` | Proof-gated native NVIDIA Blackwell SM121 128-bit SASS backend (`om/encoder/bw_enc_sm121.om`, zero CUDA/PTX/nvcc) emitting `mxfp4_moe_gemm` (`604` insts, `9,728 B`, `max_reg=54 < 62`), `mxfp4_gemv`, and `rope_f32` plus `HXP1` certificates verified by `seed/helix/monk_check.om` (Antibodies #1-#17, `hazards=0`). |
| `gpu/tile/run_gb10.om` | Static Zero-CUDA AArch64 ELF executor (`ldd: not a dynamic executable`) for live 48-SM GB10 dispatch (`--host-only` safe check + `run` mode on physical GB10). |
| `gpu/tile/oracle.om` | Standalone 0-ULP IEEE-754 CPU reference oracle and bit-exact comparator (`tile_oracle`) for `mxfp4_moe_gemm` (`4096` tiles, `67/67` + `1/1` mutant extinction). |
| `gpu/tile/tilec.om` | Standalone CLI (`check`, `emit-spv`, `emit-xe`, `emit-sm121`, `verify-cert`, `matrix`, `selftest`) runnable on Linux AArch64, Apple Silicon macOS, and static Linux x86-64. |
| `gpu/tile/gate.om` | Unified 3-lock verification gate combining Lock 1 (static zero-spill + `OM3C01`), Lock 2 (SPIR-V + Xe2/Xe3/Xe3P + SM121), and Lock 3 (8-attack OM-4 adversarial breaker + Immortal Omega `OMGN01` zero-regression ratchet). |

## Build & Verify

### Linux AArch64 (DGX Spark / `seed/out/omc`)

```bash
cat si/directives/om2.om \
  seed/ng/sha256.om \
  seed/ng/target/target_desc.om \
  seed/ng/target/chips_tsv.om \
  seed/ng/target/regalloc.om \
  om/encoder/bw_enc_sm121.om \
  gpu/tile/ir.om \
  gpu/tile/budget.om \
  gpu/tile/emit_spv.om \
  gpu/tile/emit_xe.om \
  gpu/tile/emit_sm121.om \
  gpu/tile/tilec.om | seed/out/omc > /tmp/tilec
cat si/directives/om2.om seed/ng/sha256.om gpu/tile/oracle.om | seed/out/omc > /tmp/tile_oracle
chmod +x /tmp/tilec /tmp/tile_oracle
/tmp/tilec selftest --chips seed/ng/target/chips.tsv
/tmp/tilec emit-spv --chips seed/ng/target/chips.tsv --chip intel-xe2 --op mxfp4_moe_gemm --out /tmp/moe_xe2.spv --cert /tmp/moe.om3c
/tmp/tilec emit-xe --chips seed/ng/target/chips.tsv --chip intel-xe2 --op mxfp4_moe_gemm --out /tmp/moe_xe2.bin
/tmp/tilec emit-sm121 --chips seed/ng/target/chips.tsv --chip sm121 --op mxfp4_moe_gemm --out /tmp/moe_sm121.sass --hxp /tmp/moe_sm121.hxp
/tmp/tilec verify-cert /tmp/moe.om3c
/tmp/tile_oracle selftest
```

### Apple Silicon macOS (`~/.local/bin/omc`)

```bash
{ printf 'target a64macos\nom2\n'; cat \
  seed/ng/sha256.om \
  seed/ng/target/target_desc.om \
  seed/ng/target/chips_tsv.om \
  seed/ng/target/regalloc.om \
  om/encoder/bw_enc_sm121.om \
  gpu/tile/ir.om \
  gpu/tile/budget.om \
  gpu/tile/emit_spv.om \
  gpu/tile/emit_xe.om \
  gpu/tile/emit_sm121.om \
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

## Honest Hardware Scope (Milestones 1-5)

- Milestones 1-5 (`gpu/tile/{ir,budget,emit_spv,emit_xe,emit_sm121,run_gb10,oracle,tilec,gate}.om`) are `HOST_VERIFIED` / `ISA-VALIDATED` across Apple Silicon macOS (`a64macos`), DGX Spark Linux (`a64linux`), and `EXERCISED_EMULATED` static `x86linux` ELF (`qemu-x86_64`), including formal SM121 Monk Antibodies #1-#17 verification (`hazards=0`), 8-attack OM-4 adversarial breaker, and `OMGN01` zero-regression ratchet.
- Physical Intel GPU execution: `NOT_RUN`.
- Physical AMD GPU execution: `NOT_RUN`.
- Physical NVIDIA GB10 SM121 execution: `BLOCKED_HARDWARE` (on 2026-12-16, Spark booted with `nvidia` kernel module blacklisted for IORT/VFIO boot work per `BOARD.md` `BLOCKED_BOOT_IORT_REQUIRED`; static Zero-CUDA `run_gb10` binary is built and `--host-only` verified ready for live 48-SM dispatch once GB10 driver/VFIO is active).
