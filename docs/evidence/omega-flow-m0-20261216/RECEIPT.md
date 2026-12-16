# Omega Flow Milestone 0 (M0) Verification Receipt

- **Date:** 2026-12-16
- **Repository:** `omega-mv` (https://interplane.io/drakestapleton/omega-mv)
- **Base Commit:** `d6c6e23767dd45f51cb9e231a5b7b992f235c8ff` (rebased onto `spark/main` `9883af43a196fa3110c3fe6016d8dfc38292e7c7` before landing)
- **Magic Registry Commit:** `aien-architecture-mv@c93df4ce2cfc6e5fcc6156a374cf88ff9d318d0e` (https://interplane.io/drakestapleton/aien-architecture-mv; reserved `OMFL01` ACTIVE, `OMFJ01`/`OMFE01`/`OMBP01`/`OMFP01` RESERVED; `magic_registry_check rows=79 OK`, duplicate control `rc=68`)
- **Language & Toolchain:** 100% pure seeded OM-2 (`.om`, zero C/Python/Rust; native Evidentia `OMEV02` proofs only); `seed/out/omc` pinned by `seed/out/omc.sha256` on DGX Spark `a64linux` and `~/.local/bin/omc` (`target a64macos`) on Apple Silicon
- **Hardware Scope (`workload_scope: HOST_CPU_ONLY_NO_GPU`):**
  - `host_cpu_macos_a64`: `HOST_VERIFIED`
  - `host_cpu_spark_a64`: `HOST_VERIFIED` (CPU-only static ELF, `ldd: not a dynamic executable`)
  - `qemu_x86_64`: `EXERCISED_EMULATED` (`target x86linux` under `qemu-x86_64`)
  - `physical_gb10_gpu`: `BLOCKED_HARDWARE` (`XID_DELTA=0`, zero GPU opens)
  - `physical_intel_gpu`: `NOT_RUN`
  - `physical_amd_gpu`: `NOT_RUN`
  - `m1_to_m7_production_scheduler_distributed_live_replacement`: `NOT_RUN`

## 1. Pinned Cross-Repo Dependencies (`spec/flow/DEPENDENCIES.tsv`)

| Repository | Canonical Commit | Role in Omega Flow |
|---|---|---|
| `omega-mv` | `d6c6e23767dd45f51cb9e231a5b7b992f235c8ff` | Base host repo (`seed/out/omc`, `gpu/tile/`, `gpu/tsnc/`) |
| `aien-architecture-mv` | `c93df4ce2cfc6e5fcc6156a374cf88ff9d318d0e` | Global `MAGIC_REGISTRY.tsv` (79 rows, 5 Flow magics) |
| `open-intelligence` | `de1db19f31088a57f2a6890adf1e7429ce5c0a86` | `OI-tiny-1` 0-ULP anchor (`bfd961a2ebd96b7f8a1a73336b1fadd50886ed08d08b0d63eb73ee89f2a6a631`) |
| `omega-commons` | `27dad765db099b1abc3b1955fe16505c3a6f7f69` | Pinned `OCOI01` governance contract (M4/M7 integration) |
| `omega-evidentia` | `61ed15d6327b2b7d549f6ea6c8b55175175ea467` | Native `OMEV02` zero-axiom proof verifier (`kernel_sha256=a660e71cdff2f96a90afdcac826ab643e9eb45d270e970b9facb5808020f60dc`) |
| `omega-x` | `6bca0463b0fd1397272b66ac3586cd5ab6ce2347` | `LOCAL_REFERENCE_ONLY` (`SPEC.md` sha256 `5f220d12b3a7cd7cb92f6a0fc1ee1c0558d6768c22fd2b2dbb873502b506243b`, not a required build dependency) |

## 2. Independent Evidentia `OMEV02` Proof Verification (F01..F06, F08)

All 4 proofs were authored from `.evp` source and independently replayed with `evidentia_store author` + `evidentia_kernel_v2 --verify-v2 <file> --require-root <root> --no-axioms` on both Apple Silicon (`a64macos`) and DGX Spark (`a64linux`). All 4 `.omev2` binaries matched byte-for-byte (`cmp=IDENTICAL`) across both hosts with `axiom_mask=0` (`declared_axioms=NONE`).

| Proof File | Laws | Decls | `slab_merkle_root` | Broken Control (`rc`) | 1-Byte Corrupt (`rc`) | Mac vs Spark `cmp` |
|---|---|---:|---|---:|---:|---|
| `proofs/flow/conservation.evp` | F01, F04 | 29 | `5d801260fe0eae2045e21bf4c3e357a1d9ed4e65ecc0adddd69679e41dba3955` | `76` | `74` | `IDENTICAL` |
| `proofs/flow/ownership.evp` | F02, F08 | 32 | `1733350b92a05f6b354f470a89e9a68dab1c470406cebd3ef671cea933d822ef` | `76` | `74` | `IDENTICAL` |
| `proofs/flow/capacity.evp` | F03 | 23 | `b6ca13f41c810759e18be6c5b1617a7181e3bb6be6a8057abff35b91efd41deb` | `76` | `74` | `IDENTICAL` |
| `proofs/flow/determinism.evp` | F05, F06 | 12 | `8b3289a759086099922fd2936d15d72f801b9d6f84094764ab12c32b02543ffb` | `76` | `74` | `IDENTICAL` |

Future milestone proofs (`authority.evp` M1, `progress.evp` M1, `recovery.evp` M4, `replacement.evp` M5, `promotion.evp` M7, `human_priority.evp` M4) are explicitly tracked as `NOT_RUN` in `spec/flow/REQUIREMENTS.tsv`.

## 3. Deterministic Builds, Static Inspection, and Gate Results

| Check | Host / Target | Result | Evidence |
|---|---|---|---|
| Strict `omega-inspector` | MacBook (`a64macos`) | `HOST_VERIFIED` | `scanned=56 clean=56 advisory=0 blocked=0` across all 56 new `.om` files |
| 2x deterministic build (`omega_flow_main`, `omega_flow_gate`) | MacBook (`a64macos`) | `HOST_VERIFIED` | `MAC_OMC_CLI_DETERMINISTIC=OK`, `MAC_OMC_GATE_DETERMINISTIC=OK` |
| 2x deterministic build (`omega_flow_main`, `omega_flow_gate`) | DGX Spark (`a64linux`) | `HOST_VERIFIED` | `seed/out/omc: OK`, static ELF (`not a dynamic executable`), `omega_flow_main` `138888 B` (`6166f267...`), `omega_flow_gate` `143628 B` (`58e0589d...`) |
| `OMEGA-APPS-UNITS` (`apps/units-gate.om`) | DGX Spark (`a64linux`) | `HOST_VERIFIED` | `units=138 controls=1 caught=1 hardware=NOT_RUN` |
| `OMEGA_FLOW_M0_GATE` (`tests/flow/gate_flow.om`) | MacBook `a64macos` | `HOST_VERIFIED` | `factories=13 tracks=3 id_laws=8 lifecycle=OK equiv=6/6 boundary=OK mutants=23/23` |
| `OMEGA_FLOW_M0_GATE` (`tests/flow/gate_flow.om`) | DGX Spark `a64linux` | `HOST_VERIFIED` | `factories=13 tracks=3 id_laws=8 lifecycle=OK equiv=6/6 boundary=OK mutants=23/23` |
| `OMEGA_FLOW_M0_GATE` (`target x86linux`) | DGX Spark (`qemu-x86_64`) | `EXERCISED_EMULATED` | `factories=13 tracks=3 id_laws=8 lifecycle=OK equiv=6/6 boundary=OK mutants=23/23` |
| Cross-host 7-digest canonical identity parity (Factory 08) | MacBook vs Spark | `HOST_VERIFIED` | Identical `SEMANTIC_ID=0fe71340f13144b2b5ce3e974e4fbd54e1deceb739f822b4cd60d37f46a7f7b7` and all 6 companion digests |
| `zero-disk-secrets` | MacBook worktree | `HOST_VERIFIED` | `windows-paths: 0 findings (34338 paths)`, `AIEN-OBS env_files_found false` |

## 4. Reference Factories, Permanent Tracks A/B/C, and Negative Controls

- **13 Frozen Reference Factories (`tests/flow/factories/01..13`):** `13/13` validated and simulated bit-for-bit against frozen `expected.sha256` on `a64macos`, `a64linux`, and `qemu-x86_64`.
- **3 Permanent Cross-Cutting Qualification Tracks (`tests/flow/tracks/`):**
  - **Track A (Intelligence):** Bit-exact 0-ULP `OI-tiny-1` 4-layer MXFP4 execution matching Open Intelligence `de1db19` (`bfd961a2ebd96b7f8a1a73336b1fadd50886ed08d08b0d63eb73ee89f2a6a631`), also anchored in Factory 08 and Factory 13.
  - **Track B (Non-AI TSNC Media):** Real `gpu/tsnc/tsnc_codec.om` `tsnc_f32_to_f16` / `tsnc_f16_to_f32` round-trip, 3-worker parallel block decode, and bounded feedback MSE refinement (`HOST_VERIFIED`; physical GPU `NOT_RUN`).
  - **Track C (Independent Verification):** 3-way immutable-share Replicator fan-out, quorum commit, rogue-output quarantine, and terminal conservation accounting.
- **23 Adversarial Negative Controls (`23/23` caught, 0 escapes):**
  - `m01_dup_comp` (66), `m02_bad_port` (68), `m03_type_mismatch` (69), `m04_double_consumer` (70), `m05_use_after_move` (72), `m06_cap_overflow` (85), `m07_unauth_replicate` (73), `m08_unseeded_cycle` (80), `m09_full_circular_wait` (81), `m10_unreachable_sink` (82), `m11_bad_feedback` (83), `m12_unguarded_cycle` (84), `m13_forged_proof` (86), `m14_privacy_escalation` (76), `m15_unsupported_op` (77), `m16_lossy_unauth` (78), `m17_mutate_shared` (71), `m18_unlifted_domain` (74), `M19_OMFL01_TAMPER` (61 + truncation 60), `M20_TRUSTED_BOUNDARY_TAMPER` (25-file SHA-256 boundary check), `M21_SILENT_DROP_WAIT` (95), `M22_STALE_GEN_PUBLISH` (93 + duplicate commit 94), `M23_REORDERED_DETERMINISTIC` (semantic pass + deterministic reject).
- **Unoptimized CPU Baselines:** Preserved raw in `tests/flow/baselines/m0_unoptimized_macos_a64.tsv`, `tests/flow/baselines/m0_unoptimized_spark_a64.tsv`, and combined in `docs/evidence/omega-flow-m0-20261216/BASELINES.tsv` (`energy_uj=NOT_RUN` on CPU host runs).

## 5. Explicit Scope Boundaries

- Milestone 0 delivers the executable specification, canonical IR, wire format, static validators, isolated reference simulator, zero-axiom Evidentia proofs for F01..F06 and F08, CLI, 13 frozen factories, 3 permanent tracks, and unoptimized baselines.
- Production runtime scheduling (M1/M2), Tile graph lowering (M3), Open Intelligence distributed transport and physical human-first sensors (M4), live component replacement (M5), Flow Studio visual editor (M6), and bounded self-improvement (M7) are explicitly `NOT_RUN` in M0.
- Zero physical GPUs were opened (`XID_DELTA=0`; `physical_gb10_gpu=BLOCKED_HARDWARE`, `physical_intel_gpu=NOT_RUN`, `physical_amd_gpu=NOT_RUN`).
