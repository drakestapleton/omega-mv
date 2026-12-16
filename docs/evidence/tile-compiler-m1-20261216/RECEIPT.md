# Verification Receipt: Pure-Omega Tile Compiler Milestone 1 (`gpu/tile/`)

- **Date:** 2026-12-16
- **Base Commit:** `116a4f7865a266d7e9516f87845a1384ebcec9b4`
- **Compiler Pin (Spark AArch64 `seed/out/omc`):** `6ac2b1e7bd9b37f8800a0199960f9cb8170707d9fc58f51f3f00125a2d070173`
- **Scope:** `HOST_VERIFIED` (Apple Silicon macOS `a64macos`, DGX Spark Linux `a64linux`, and `EXERCISED_EMULATED` static `x86linux` ELF via `qemu-x86_64`)
- **Physical Intel GPU Execution:** `NOT_RUN`
- **Physical AMD GPU Execution:** `NOT_RUN`
- **Physical NVIDIA GB10 GPU Execution:** `NOT_RUN` (scheduled for Milestone 4)

## Deliverables

- `seed/ng/target/chips.tsv` (extended to 27 chips: added `intel-xe-alchemist`, `intel-xe2-b60`, `intel-xe3p-cri`)
- `seed/ng/target/gate_chips_tsv.om` (updated for 27 chips + dynamic 28th `future-chip-2030` control)
- `gpu/tile/ir.om` (4 composable Tile IR primitives, 7 canonical LLM recipes, order-independent FIPS 180-4 SHA-256 `SEMANTIC_ID`, concrete SSA live-interval lowering)
- `gpu/tile/budget.om` (static zero-spill register-budget verifier composing `chips_tsv.om` + `target_desc.om` + `regalloc.om`, Omega X `<= 25%` L0I cap, OM-3 `ObserverMask=0x01` + unit-domain checks, 96-byte `OM3C01` certificate codec)
- `gpu/tile/tilec.om` (CLI: `check`, `verify-cert`, `matrix`, `selftest` with 46 positive checks and 12 positive/negative controls)
- `gpu/tile/README.md`

## Observed Verification Output

| Gate / Check | Host / Target | Result |
| --- | --- | --- |
| `seed/ng/target/gate_chips_tsv.om` | macOS `a64macos` & Spark `a64linux` | `PASS` (`NG-CHIPS-TSV-GATE PASS chips=27 controls=6`) |
| `seed/ng/target/gate_regalloc.om` | Spark `a64linux` | `PASS` (`NG-REGALLOC-GATE PASS checks=29 controls=5`) |
| `gpu/tile/tilec` 2x deterministic rebuild | macOS `a64macos` | `PASS` (`MAC_DET_2X=PASS`) |
| `gpu/tile/tilec` 2x deterministic rebuild | Spark `a64linux` | `PASS` (`SHA256=4cf43bbcb223690d0f4d6aa266b45d973928fbf7d13bd7314b66d4e8dfb46472`) |
| `gpu/tile/tilec` 2x deterministic rebuild | Spark `x86linux` static ELF | `PASS` (`SHA256=3e28b8d939fe5c19be64e5f1a52a1b7e0432e7728afe179bc647a0233d74342b`) |
| `tilec selftest --chips seed/ng/target/chips.tsv` | macOS `a64macos`, Spark `a64linux`, `qemu-x86_64` | `PASS` (`positive=46 controls=12/12 zero_spill=PROVED om3c01=96B tamper_kill=8/8 future_chip_2030=OK`) |
| `tilec check` (`intel-xe2`, `mxfp4_moe_gemm`) + `verify-cert` | macOS `a64macos` & Spark `a64linux` | `PASS` (bit-identical `semantic_id=9af61bf3c61170fceac27bc0b3087fa9a51a1672c5f1cc320c720a0be3391a05`, `cert_fnv64=0x95a78ac66402a2ed`, `peak_regs=48/128`, `spills=0`) |
| `tilec check` (`intel-xe3p-cri`, `xmx_dpas_bf16`) + `verify-cert` | Spark `a64linux` | `PASS` (`semantic_id=46a00148d06771cb9a3bfacb996b4bed4056d67dd48e85eb5297f0c525731fed`, `cert_fnv64=0x840bccad08300912`, `peak_regs=32/256`, `spills=0`) |
| CLI Negative Control: `intel-xe-alchemist` (SG=8) on `xmx_dpas_bf16` (SG=16) | Spark `a64linux` | `PASS` (fail-closed `rc=72`, `reason=CONTRACT_SUBGROUP`) |
| CLI Negative Control: 1-bit tampered 96-byte `OM3C01` cert | Spark `a64linux` | `PASS` (fail-closed `rc=61`, `OM3C01_TILE_VERIFY FAIL rc=61`) |
| `omega-inspector scan` (`ir.om`, `budget.om`, `tilec.om`, `gate_chips_tsv.om`) | macOS | `CLEAN` (`4/4`, `rc=0`, `reg_over=0`, `spill_regs=0`, `unbounded_while=0`) |

## Reproduction Commands

```bash
cat si/directives/om2.om seed/ng/sha256.om seed/ng/target/target_desc.om \
  seed/ng/target/chips_tsv.om seed/ng/target/regalloc.om \
  gpu/tile/ir.om gpu/tile/budget.om gpu/tile/tilec.om | seed/out/omc > /tmp/tilec
chmod +x /tmp/tilec
/tmp/tilec selftest --chips seed/ng/target/chips.tsv
```
