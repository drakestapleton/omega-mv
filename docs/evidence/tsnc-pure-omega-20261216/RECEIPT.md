# Receipt: Pure-Omega Intel TSNC v2 Codec, Multi-Backend Tile IR Decoder, and Offline Trainer

- **Date (UTC):** `2026-12-16`
- **Repository:** `omega-mv`
- **Scope:** `gpu/tsnc/` (`tsnc_codec.om`, `tsnc_bc1.om`, `tsnc_mlp.om`, `tsnc_gate.om`, `tsnc_train.om`) + `gpu/tile/` (`ir.om`, `emit_spv.om`, `emit_xe.om`, `emit_sm121.om`)
- **Language:** 100% pure seeded OM-2 (zero C, zero Python, zero DX12, zero PyTorch)

## Verified Checks

### 1. Pure-Omega `.tsnc` v2 Codec, BC1 Decoder, and 3-Layer MLP (`gpu/tsnc/tsnc_gate.om`)
- **Apple Silicon (`~/.local/bin/omc`, `target a64macos`, `exit 0`):**
  `TSNC_GATE: f16_65536=0_err bc1=OK v2_roundtrip=OK neg_controls=6/6 neg_1ulp=OK sha256=7c90fc7e97e12e9a2cc0383a85ea2bf33f56fa8167ad3c554c5440d6103e5d6f`
- **DGX Spark Grace ARMv9 (`~/omega-mv/seed/out/omc`, `a64linux`, `exit 0`):**
  `TSNC_GATE: f16_65536=0_err bc1=OK v2_roundtrip=OK neg_controls=6/6 neg_1ulp=OK sha256=7c90fc7e97e12e9a2cc0383a85ea2bf33f56fa8167ad3c554c5440d6103e5d6f`
- **Cross-implementation interop vs Intel C++ SDK (`intel/tsnc`, `exit 0`):**
  `INTEL_CPP_INTEROP: bytes=1497 byte_exact_roundtrip=EXACT px0=bdf0b9c4 (-0.117542)` (bit-exact `0-ULP` match with `TSNC_FILE: layers=3 latents=4 px0=bdf0b9c4`).

### 2. Unified Tile Gate (Host CPU)
- `gpu/tile/gate.om` (`a64macos`, host CPU verification, `exit 0`):
  `locks=3/3 positive=61 spv=10/10 xe_isa=8/8 sm121=4/4 sm90=7/7 a64_neon=OK superopt=4368 egp3=OK nocaps=256node om4_breaker=8/8 omgn01_pareto_v2=OK reg_kill=4/4`

### 3. Offline Multi-Backend Emission (`gpu/tile/`, `tsnc_mlp_decode`, Physical GPU `NOT_RUN` / `BLOCKED_HARDWARE`)
- Byte-identical offline emission across Apple Silicon (`a64macos`) and DGX Spark (`a64linux`):
  - `semantic_id`: `ee239cd39d6b4bee0f0e108fb68699cb39514f732cb05f359b6264a5f9e3ec14`
  - `OM3C01`: `peak_regs=40 avail_regs=128 spills=0 smem=0 l2_kb=16 cryst_b=4096`
  - SPIR-V (`intel-xe2`): `words=2862 bytes=11448 spv_sha256=644943a66cf259e071a472e165dde5233fbeabceebb9f982d45357961f811671` (`spirv-val` OK)
  - SPIR-V (`sm121`): `words=2856 bytes=11424 spv_sha256=64220c674b1050aeffeec31f01dac5637ab43a077b779cc63670e42797766a4f` (`spirv-val` OK)
  - Intel Xe2 EU ISA (`intel-xe2`): `eu_insts=360 bytes=5760 max_grf=42 sbid_sync=75/75 xe_sha256=f15ba00b43820fc40ef3dad35f6f528322376560b236e56c04eb5f97c88f3b47` (`txAuditXeIsa` OK; physical Intel GPU execution: `NOT_RUN`)
  - Blackwell SM121 SASS (`sm121`): `sass_insts=244 bytes=3968 max_reg=36 sass_sha256=22ce07b7f8b577180b2c4ca69378c3790f885121eb9650acb513fb5938085a54` (`HXP1` offline emit OK; physical GB10 execution: `BLOCKED_HARDWARE`, `XID_DELTA=0`)
  - AArch64 NEON (`apple-m` / `grace-x925`): `taAuditA64Isa` OK (`a64_sha256=b781481f0f4921b31ee51d0a6b4857196833dd8937255013f1480334142bdc88` on Grace)

### 4. Pure-Omega `.tsnc` v2 Offline Trainer (`gpu/tsnc/tsnc_train.om`)
- **Apple Silicon (`~/.local/bin/omc`) & DGX Spark (`~/omega-mv/seed/out/omc`) bit-exact match (`exit 0`):**
  `TSNC_TRAIN: steps=250 mse_init=383834e-6 mse_final=3442e-6 mse_exported_tsnc=3441e-6 neg_broken_grad=OK bytes=1593 sha256=f6a281ee0fedb0a1fd4ce006dc7fca445da379f2f9b6a9132198554f6ed5713e`
- **Intel C++ SDK verification on trained output (`exit 0`):**
  `INTEL_SDK_TRAINED_VERIFY: bytes=1593 layers=3 latents=4 outTex=3 roundtrip=BYTE_EXACT`

## Honest Hardware Scope
- Host & CPU execution verified live on Apple Silicon (`a64macos`) and DGX Spark Grace ARMv9 (`a64linux`).
- Physical Intel GPU execution: `NOT_RUN`.
- Physical AMD GPU execution: `NOT_RUN`.
- Physical NVIDIA GB10 GPU execution: `BLOCKED_HARDWARE` (`BLOCKED_BOOT_IORT_REQUIRED` per `gpu/tile/README.md`; `xid_delta=0`, `XID_DELTA=0`, zero GPU touched).
