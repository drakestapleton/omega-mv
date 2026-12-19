# Omega Forge Milestone 6 & M1-M6 Final Verification Receipt

**What this unlocks for you:** Omega Forge now provides end-to-end observability, flamegraph profiling, and Principia-ready bundle sealing on top of the M1-M5 Pure Seeded OM-2 training stack, verified by a single-command M1-M6 regression sweep across MacBook Apple Silicon, DGX Spark AArch64 Linux, and `qemu-x86_64`, with all 6 Evidentia OMEV02 proofs (`--no-axioms`) and 672-byte `OMSC01` capsules passing.

## Scope & Honest Status

- **Verified (MacBook `a64macos` + `x86linux` cross-compile):** `sh train/forge/gate_all.sh` passed all 6 milestones (`GATE_ALL PASS milestones=6 (M1..M6)`): `ORACLE_M1 PASS checks=72`, `TEST_M2 PASS checks=247`, `TEST_M3 PASS checks=53` + `gpu/tile/gate.om` (`TILE_UNIFIED_GATE PASS`), `TEST_M4 PASS checks=90`, `TEST_M5 PASS checks=199`, `TEST_M6 PASS checks=71`.
- **Verified (DGX Spark `a64linux` + `qemu-x86_64`):** `sh train/forge/gate_all.sh` passed all 6 milestones (`GATE_ALL PASS milestones=6 (M1..M6)`) natively on `a64linux` and emulated on `qemu-x86_64` (`ORACLE_M1 PASS checks=72`, `TEST_M2 PASS checks=247`, `TEST_M3 PASS checks=53` + `TILE_UNIFIED_GATE PASS`, `TEST_M4 PASS checks=90`, `TEST_M5 PASS checks=199`, `TEST_M6 PASS checks=71`).
- **Verified (`train/units-gate.om` on Spark):** `forge_m6_test` compiled twice identically against `seed/out/omc.sha256` (`ok unit forge_m6_test bytes=453472 sha256=34f052b92c9b2457e58f99ddd1c4b81ba32aee2645a3efc8b7d89e874614d323`; `ok control omc-plus-one caught`; `forge_m1_oracle` through `forge_m5_test` also `ok unit`).
- **Verified (`omega-inspector scan --strict`):** All 35 `.om` files under `train/forge/` scanned `CLEAN` (`fails=0`, `reg_over=0`, `param_over6=0`), plus 672-byte `OMSC01` capsule verification and 1-bit tamper `rc=61`.
- **Verified (Evidentia OMEV02 `--no-axioms`):** All 6/6 proof roots verified (`axiom_mask=0`, `declared_axioms=NONE`) with negative controls rejected (`rc=86` bad `.evp`, `rc=74` 1-bit tampered `.omev2`).
- **NOT_RUN:** Multi-droplet H100/DigitalOcean cluster runs (`multi_droplet_h100_do=NOT_RUN`), physical Intel Arc B390 (`physical_intel_gpu=NOT_RUN`), and physical AMD MI300X (`physical_amd_gpu=NOT_RUN`) remain `NOT_RUN` in this milestone.

## Check Matrix

| Check | Scope | Result |
| --- | --- | --- |
| `sh train/forge/gate_all.sh` (MacBook) | M1-M6 `a64macos` + `x86linux` ELF + `gpu/tile/gate.om` | `GATE_ALL PASS milestones=6 (M1..M6)` |
| `sh train/forge/gate_all.sh` (Spark) | M1-M6 `a64linux` + `qemu-x86_64` + `gpu/tile/gate.om` | `GATE_ALL PASS milestones=6 (M1..M6)` |
| `train/units-gate.om` (Spark) | `forge_m1_oracle`..`forge_m6_test` + `omc-plus-one` | `forge_m6_test` `453472` bytes `sha256=34f052b9...` |
| `omega-inspector scan --strict` | All 35 `.om` files in `train/forge/` + `OMSC01` capsule | `35/35 CLEAN`, `672B`, tamper `rc=61` |
| `evidentia_kernel_v2 --verify-v2 --no-axioms` | All 6/6 OMEV02 proofs + negative controls | `6/6 PASS`, `axiom_mask=0`, `rc=86`/`rc=74` |
| Deliberate Mutation Self-Check (Rule #24) | 3 mutants (`event_log.om`, `flamegraph.om`, `principia_seal.om`) | `3/3` caught (`rc=1`), clean restored |

## Evidentia OMEV02 Proof Roots (`--no-axioms`)

| Milestone | Proof | Root SHA-256 | Decls |
| --- | --- | --- | --- |
| M1 | `loss_scale_progress.omev2` | `4b5798a7b9a69fdb7ff658353929195a5c3a17db4a0764282efdccef8843efa6` | `64` |
| M3 | `mrmoe_prefix_causality.omev2` | `e9d77a099a2e9fbb8a0428a59826efe0c7b5dafa559366ca13c3c293bdf2861a` | `50` |
| M3 | `om4_feistel_exact_inv.omev2` | `5fddd9c9b2485e5bd697ecded86d3adde4fc960362ad0a17fd44925833757ab0` | `58` |
| M4 | `cp_ring_online_softmax.omev2` | `0fb9d2019126aa82f224122785cd84d8a04ab3f588fd562689ad0f11e6709e6f` | `44` |
| M4 | `grad_ef_residual_bound.omev2` | `908cfc51a1123f9f3a33ab71715fd52cf0ac57400a195919aa46616df9b74351` | `23` |
| M5 | `elastic_epoch_mono.omev2` | `a6edf2b87222bfa772848a3e6dfaf795d5e9a5b905426c6e127f8416ec643dbe` | `71` |

## Mutation Self-Check (Rule #24)

1. `train/forge/obs/event_log.om` (`fg_ev_verify_omtr01` FNV-1a checksum mismatch returning `FG_EV_OK` instead of `FG_EV_TAMPER_RC`): caught (`rc=1`).
2. `train/forge/obs/flamegraph.om` (`fg_fg_record_span` `min_ns` threshold bypassed with `lt dur_ns 0`): caught (`rc=1`).
3. `train/forge/obs/principia_seal.om` (`fg_ps_verify` SHA-256 bundle digest mismatch returning `FG_PS_OK` instead of `FG_PS_TAMPER_RC`): caught (`rc=1`).
