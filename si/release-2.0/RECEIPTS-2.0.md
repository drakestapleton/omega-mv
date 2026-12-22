<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# Sovereign Intelligence 2.0 Master Receipt Index (v2.0.0, 2026-12-10)

> **Historical snapshot note:** This file records the 2026-12-10 `v2.0.0` release pin (`omc` `1,012,856 B`, SHA-256 `6ac2b1e7...`), not the current `HEAD` `seed/out/omc` pin. New proofs in `omega-mv` use native Evidentia `OMEV02`; the Lean 4 proofs below are preserved for historical replay.
> **Status:** `STAMP 2.0-READY` (`HOST-VERIFIED` + `LAN-EXERCISED` + `QUALIFIED_SILICON` `MICROKERNEL_SASS_PASS`).
> **Policy:** Host, emulated, and micro-kernel runs are never relabeled as full bare-metal OS or external-GPU qualification. Every commit SHA, binary SHA-256, and Lean 4 proof digest below was reproduced on DGX Spark (Linux AArch64), Apple Silicon MacBook (Darwin arm64), and Raspberry Pi 5 with zero telemetry and zero UEFI/SPI writes.

---

## 1. Pinned Repository Commits & Unified Compiler Anchor

| Repository | Branch | Pinned Commit SHA | Evidence Class |
|---|---|---|---|
| `omega-mv` | `main` | `45b2825ccaa9f10cd318af8d9564adedaea5e2a8` | `QUALIFIED_HOST` |
| `aienux` | `main` | `5ae3aa73f4bb720e3b69f3330480ef96a4c496a8` | `QUALIFIED_HOST` |
| `omega-gpu-vfio` | `main` | `fc6277332e071a6fd90672d7033c681002393eb2` | `QUALIFIED_SILICON` (`MICROKERNEL_SASS_PASS`) |
| `omega-helix` | `main` | `e9fb210f436762346490a80d32a9a1e274d090f3` | `EXERCISED_HOST` |
| `omega-seats` | `main` | `b249b02c05dea44f3f585ba84a1b2d7d4b4f552d` | `EXERCISED_HOST` |
| `aienos.com` | `main` | `ccd60a69467356a3e55e6b4e1c6bb188b068ae4d` | `QUALIFIED_HOST` |
| `interplane.io` | `main` | `a139382ecd40777abb750053146bbe1c8bbf18c4` | `QUALIFIED_HOST` |

### Unified Compiler & 2x Deterministic Pure-OM-2 Digests (2026-12-10)

| Artifact | Bytes | SHA-256 | Determinism |
|---|---:|---|---|
| `omega-mv/seed/out/omc` (historical `v2.0.0` pin, 2026-12-10) | `1,012,856` | `6ac2b1e7bd9b37f8800a0199960f9cb8170707d9fc58f51f3f00125a2d070173` | Historical `seed/out/omc.sha256` at `v2.0.0` |
| `ng` (`seed/ng/ng.units`, 15 units) | `604,855` | `8346d8f39d21ace344a6615cda9ba58262f9da490f5e7cbef81c995c7ab8a257` | `2x cmp` bit-identical |
| `si2_live` (`apps/si2-live/si2_live_main.om`) | `543,616` | `53175738ecfffa622a5a26248d99cd019a7cafbfad96f9e8bda52866ef759d8b` | `2x cmp` bit-identical |
| `si2_mac_peer` (`a64macos` Mach-O via `ng`) | `114,728` | `48e4cf563077810b95f0a4616ece238b4141e11cad1b044ac6f111b5644221bf` | `2x cmp` bit-identical |
| `si2_serve_hook` (`om/gpu/q36/serve/si2_serve_hook.om`) | `5,524` | `e43a82329bfd4a6b426936793cb3d76f35049b5c7f29636fdbe289ca5a52e08b` | Static AArch64 ELF |
| `aienux si2_runtime` (`native/si2/si2_runtime.om`) | `5,076` | `a9599cec49931846040b73d1e1ae4f0bf97a9c341b4efe4dd07339cd90b99e67` | Static AArch64 ELF |
| `omega-reflex-client` (`omega-gpu-vfio src/omega_reflex_client.om`) | `13,424` | `226c0ec9eb463cb0e10fd74820a7138e4ce52c57f89f0f046d85217aedb9fccb` | Static AArch64 ELF |

---

## 2. Formal Lean 4 Proofs (4/4 PASS, `0 sorry`, `0 native_decide`, Standard Axioms Only)

Verified on DGX Spark with standalone `~/.elan/bin/lean` (`Lean 4.36.0`). Verified `#print axioms: [propext, Classical.choice, Quot.sound]` with `broken_model_controls: 18` (`negative_controls: 18`) executed across the 4 proof files:

| Proof File (`omega-mv`) | SHA-256 | Broken-Model Controls | Verdict |
|---|---|---:|---|
| `seed/helix/proofs/PhysicsDispatch.lean` | `9902d7c097963275ee6e74f4ac82dff6ef7a20a80df9b3f15e1f090da07225c6` | `6` | `PASS` (`sorry_count=0`, `native_decide_count=0`) |
| `seed/helix/proofs/WattCBF.lean` | `0c6c3855efc51440ddff54cf70dd8ef126e2863efa52afed105e4d801031f904` | `5` | `PASS` (`sorry_count=0`, `native_decide_count=0`) |
| `seed/helix/proofs/NgEGraphIR.lean` | `a7acc02e15db1023e18bc15d6412e6f2b8f3d828fe7a6b098eed5e923db34763` | `5` | `PASS` (`sorry_count=0`, `native_decide_count=0`) |
| `seed/helix/proofs/Antibody17.lean` | `c0629273a5d6f744fb9b57adfd058282d0cf08d28c297c9ff37bb59fe4584daa` | `2` | `PASS` (`sorry_count=0`, `native_decide_count=0`) |

---

## 3. Pure Seeded-OM-2 Full-Stack Gates (10/10 PASS on Pinned `omc` `6ac2b1e7...`)

Full immutable log recorded in `omega-mv` at `evidence/SI2-RELEASE-2.0-20261210/RECEIPT.txt` (SHA-256 `f57be819...`), with its content-addressed index `evidence/SI2-RELEASE-2.0-20261210/SI2-RELEASE-2.0-20261210.1ac75419a2bb3945ab04fe57ba448908f244f2cc0174de645c513de0049a8fa1.json`:

| # | Gate | Scope | Exact Observed Verdict |
|---:|---|---|---|
| 1 | `seed/ng/gate-ir.om` | `HOST-VERIFIED` | `NGIRGATE PASS cases=302` (`1000` random seeds, `34` mutants killed) |
| 2 | `seed/ng/gate_ir_v2.om` (Stage 0) | `HOST-VERIFIED` | `GATE-IR-V2 PASS checks=49 neg_controls=19 cli_checks=15 cli_neg=16` |
| 3 | `seed/ng/memo/gate_memo.om` (Stage 1) | `HOST-VERIFIED` | `GATE-MEMO PASS checks=72 neg_controls=19 xproc=3 entries=129 cli_checks=5 cli_neg=1` |
| 4 | `seed/ng/replay/gate_replay.om` (Stage 2) | `HOST-VERIFIED` | `GATE-REPLAY PASS checks=55 neg_controls=11 live_checks=17 live_neg=1` (`534x` delta compression) |
| 5 | `seed/ng/physics/gate_physics.om` (Stage 3) | `HOST-VERIFIED` (`DRY_RUN_READONLY`) | `GATE_PHYSICS PASS checks=10/10 neg_controls=10 hw_writes=0` |
| 6 | `apps/omega-metabd/gate_metabd.om` (Stage 4) | `HOST-VERIFIED` | `GATE-METABD PASS checks=93 neg_controls=8 mut_kills=5 swaps=3 rollbacks=2 rwx_refusals=6 cli_checks=4` |
| 7 | `apps/omega-mesh/gate_mesh.om` (Stage 5) | `HOST-VERIFIED` | `GATE_MESH PASS checks=7/7 neg_controls=34 hw_writes=0` |
| 8 | `apps/si2-live/gate_si2_live.om` | `HOST-VERIFIED` | `GATE_SI2_LIVE PASS checks=6 neg_controls=6 killed_mutants=3` |
| 9 | `om/gpu/q36/serve/si2_serve_hook.om` | `HOST-VERIFIED` | `Q36_SERVE_SI2_HOOK: PASS (5/5 hooks, 4/4 neg_ctrls, hw_writes=0)` |
| 10 | `aienux` `native/si2/si2_runtime.om` (upstream `aienux` repo, not in `omega-mv`) | `HOST-VERIFIED` | `AIENUX_SI2_RUNTIME: PASS (5/5 pillars, 6/6 neg_ctrls, hw_writes=0)` |

---

## 4. Cross-Machine & Physical GB10 Silicon Qualification

- **2026-12-10 Cross-Machine Verification (Pinned `omc` `6ac2b1e7...`):**
  - Native MacBook Apple Silicon (`Darwin arm64`) `si2_mac_peer`: `SI2-MAC SELFCHECK PASS ompk_v2=1 ed25519=1 tamper_quarantine=1 hw_writes=0`.
  - Pi 5 Hub (`192.168.1.192`) to DGX Spark (`192.168.1.108:14321`) physical LAN soak: `HUB_LAN_PASS ops=100/100 ms=7104 errors=0`.
  - MacBook Apple Silicon to DGX Spark (encrypted SSH tunnel `127.0.0.1:18595`) live Ed25519 cycle: `CALL1` (`y=1008`, `dec=2`, `hw_writes=0`), `CALL2` (`OMEGA_MEMO_HIT`, `recompute=0`), `CALL3` (`OOD_ROLLBACK`, `y=3335`, `ckpt_rewound=1`), `MEMO_UNPOISONED`, plus `5/5` negative controls refused (`SI2-MAC PASS checks=9`).
- **2026-11-29 Physical GB10 VFIO Silicon & 3-Host LAN/WireGuard Soak (`omega-mv` `evidence/SI2-PRODUCTION-QUAL-20261129/RECEIPT.txt`):**
  - **GB10 VFIO Reflex (`MICROKERNEL_SASS_PASS`, `payload_bytes=256`, `workload_kind=vfio_bar0_doorbell_reflex`):** Zero `nvidia.ko`, `vfio-pci` IOMMU group 20, `256` live BAR0 doorbell ticks (`min=5,952 ns`, `p50=9,376 ns`, `p99=16,896 ns`, `fault_st=0x00000000`, `DMESG_BASE=1510`, `XID_DELTA=0`, `DMESG_FAULTS=0`, `7/7` read-only thermal zones `hw_writes=0`).
  - **3-Host LAN + WireGuard Soak (`LAN_AND_WIREGUARD_SOAK_PASS`):** `490/490` live Ed25519 operations across MacBook, DGX Spark, and Raspberry Pi 5 (`90` MacBook LAN checks + `200` Pi 5 LAN dispatches + `200` Pi 5 WireGuard dispatches, `0` errors).

---

## 5. Honest Open Physical Boundaries (`NOT_RUN`)

1. **`DRA-938` Physical Bare-Metal `SPARK.EFI` Cold-Boot:** `PHYSICAL_SILICON=NOT_RUN` (20-core QEMU/EDK2 boot is `EXERCISED_EMULATED` only).
2. **External Consumer & Datacenter GPUs (RTX 5090 `sm_120`, AMD MI300X `gfx942`, Strix Halo `gfx1151`, Intel Arc Xe2):** `PHYSICAL_SILICON=NOT_RUN` for live SI 2.0 dispatch.
3. **Bare-Metal x86-64 Linux Hardware:** `PHYSICAL_SILICON=NOT_RUN` (`EXERCISED_EMULATED` under `qemu-x86_64`).
4. **2026-12-10 Repeat Live GB10 VFIO Probe:** `omega-reflex-client` rebuilt cleanly on pinned `omc` `6ac2b1e7...` (`226c0ec9...`), while a repeat live GPU run was `NOT_RUN` in this window to respect an active concurrent GB10 board claim (`rung1-gen2-crystallize-gb10`, PID `118126`).
