# Verification Receipt: Pure-Omega Tile Compiler Milestone 5 (Unified 3-Lock Gate + OM-4 Breaker + OMGN01 Ratchet + UXL Brief)

- **Date:** 2026-12-16
- **Base Commit (Interplane `main`):** `27916614dc5a6d6c829b9b36f8fcf5e07d3f7b4a`
- **Compiler Pin (Spark AArch64 `seed/out/omc`):** `6ac2b1e7bd9b37f8800a0199960f9cb8170707d9fc58f51f3f00125a2d070173`
- **Scope:** `HOST_VERIFIED` / `ISA-VALIDATED` across Apple Silicon macOS (`a64macos`), DGX Spark Linux (`a64linux`), and `EXERCISED_EMULATED` static `x86linux` ELF (`qemu-x86_64`)
- **Physical Intel GPU Execution:** `NOT_RUN`
- **Physical AMD GPU Execution:** `NOT_RUN`
- **Physical NVIDIA GB10 Execution:** `BLOCKED_HARDWARE` (Spark `nvidia` kernel module blacklisted on 2026-12-16 per `BOARD.md` `BLOCKED_BOOT_IORT_REQUIRED`; `XID_DELTA=0`, zero GPU touched)

## Deliverables

- `gpu/tile/gate.om` — Unified 3-lock verification gate combining Lock 1 (static zero-spill + `OM3C01` + `SEMANTIC_ID`), Lock 2 (SPIR-V 1.2 + Intel Xe2/Xe3/Xe3P 128-bit EU ISA + NVIDIA SM121 SASS), and Lock 3 (8-attack OM-4 adversarial breaker + Immortal Omega `OMGN01` zero-regression ratchet).
- `docs/TILE-COMPILER-UXL.md` — Executive brief, architecture summary, honest verification ledger, and reproduction commands for Intel / UXL Foundation.
- `gpu/tile/README.md` — Updated for complete Milestones 1-5 coverage.

## Observed Verification Output

| Gate / Check | Host / Target | Result |
| --- | --- | --- |
| `gpu/tile/gate.om` 2x deterministic rebuild | macOS `a64macos` | `PASS` (`MAC_GATE_DET_2X=PASS`) |
| `gpu/tile/gate.om` 2x deterministic rebuild + static ELF check | Spark `a64linux` | `PASS` (`SHA256=fd6d242bf41b5a1e61994e9fda722b9a8e0392e5b2298d8c256c0d9a15939e4b`, `ldd: not a dynamic executable`) |
| `gpu/tile/gate.om` 2x deterministic rebuild | Spark `x86linux` static ELF | `PASS` (`SHA256=dbaccdf878dcfe7df77384650d04a57e2f0ceca1d829d17e975eb414318ae0ab`) |
| `tile_gate` unified 3-lock run | macOS `a64macos`, Spark `a64linux`, `qemu-x86_64` | `PASS` (bit-identical `TILE_UNIFIED_GATE PASS locks=3/3 positive=46 spv=9/9 xe_isa=7/7 sm121=3/3 om4_breaker=8/8 omgn01_ratchet=PASS reg_kill=2/2 ratchet_fnv64=0xfffd436db6445613`) |
| `omega-inspector scan gpu/tile/gate.om` | macOS | `CLEAN` (`rc=0`, `max_regs=7`, `reg_warn=0`, `reg_over=0`, `spill_regs=0`, `unbounded_while=0`) |
