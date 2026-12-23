# Omega Evidentia

**Pure Seeded Omega (`OM-2`) deductive proof kernel, 3-axis empirical certificate engine, append-only self-correcting ledger, and proof-to-silicon Blackwell GB10 verification stack.**

## Write and check a proof

Use `make prove SOURCE=specs/native/core.evp` on Linux AArch64 or
`make prove-macos SOURCE=specs/native/core.evp` on Apple Silicon. Evidentia
constructs proof terms and checks every declaration locally. No external
prover, network, GPU or imported library is needed for this example.

The [native proof guide](docs/NATIVE.md) covers induction, finite cases,
algebra, proof replacement and axiom policy. The store is an untrusted
encoder. Only a successful kernel check admits a proof.

## What This Unlocks

Most scientific and formal-verification systems fail along three fault lines: mathematical deductions get mixed with mutable real-world data, formal arithmetic models quietly diverge from GPU silicon execution, and bug fixes rewrite history instead of tracking which downstream claims broke. **Omega Evidentia** solves all three inside one compact, zero-C, zero-Python Pure Seeded Omega (`OM-2`) engine: a tiny deductive kernel verifies binary `OMEV01` proofs with zero dataset or network access, a separate empirical layer binds live SHA-256 dataset fingerprints onto a 5-grade diamond evidence lattice with first-class negative findings, an append-only ledger quarantines and re-checks affected claims on patched kernels automatically, and identical outward-rounded Q28 interval arithmetic executes bit-for-bit across 48 SM121 Blackwell GB10 SMs alongside an untrusted 48-SM parallel proof-search engine checked strictly from scratch by the trusted kernel.

## Honest Scope and Two-Layer Isolation

- **Layer 1 (Deductive Kernel, `build/evidentia_kernel`):** Strictly verifies binary `OMEV01` proof terms with default-zero axioms (explicit audited opt-ins only for `propext`, `Classical.choice`, and `Quot.sound`), strict positivity checks (`rc=78`), large-elimination guards (`rc=79`), and exact `/proc/self/exe` self-hashing. Zero dataset I/O and zero network I/O.
- **Layer 2 (Empirical Certificates, `build/evidentia_cert`):** Tracks three orthogonal axes: **Evidence Quality** (5-grade diamond lattice with Greatest Lower Bound propagation, `meet(2,3)=1`), **Mathematical Proof Status** (`UNCHECKED`, `EVIDENTIA_VERIFIED`, `LEAN_VERIFIED`, `DUAL_VERIFIED`), and **Scientific Outcome** (`SUPPORTED`, `CONTRADICTED`, `INCONCLUSIVE`). Swapping a bound dataset breaks empirical certificate verification (`rc=74`) while mathematical proof verification remains unaffected (`rc=0`). Empirical replication never upgrades an empirical claim into a mathematical theorem (`rc=73`).
- **Proof dependencies.** Both proof formats now run through native kernels. The frontend rejects external prover options. An offline reader preserves access to historical text. The [original migration audit](docs/evidence/LEAN_SEVERANCE_AUDIT.md) describes earlier releases and the separate corpora in other repositories.

## Historical milestone results

The following hashes, dual checks and hardware measurements belong to the
original releases. For the current toolchain and verification commands, see
[Reproducible verification](#reproducible-verification).

Defaults: `MICROKERNEL_SASS_PASS`, `workload_kind=sm121_q28_interval_and_48sm_proof_search`, `payload_bytes=4194304`, `NVIDIA_MODS=0`, `XID_DELTA=0`.
Lean 4 Audit Metadata: `sorry_count: 0`, `native_decide_count: 0`, `axioms: [propext, Classical.choice, Quot.sound]`, `broken-model negative controls: 78 refuted` (`neg_ctrl_inverted_interval`, `--neg-flip-ge-gt` `rc=81`, M0/M1 kernel rejections `rc=71..80, 83`, 3 archived binary exploit fixtures, 11 M1A `OMEV02` storage controls `rc=74, 85`, 12 M1B `evidentia_kernel_v2` DTT controls `rc=71..85`, 3 M2A `evidentia_l4e_ingest` controls `rc=74, 85`, 8 M1C inductive/recursor/Quot/Proj controls `rc=75..79`, 1 planted 1-byte M1C pilot slab mutation `rc=74`, 16 M1D advanced inductive/metadata/20-family controls `rc=71..85`, 1 planted 1-byte M1D pilot slab mutation `rc=74`, 1 planted 1-byte `yang` `SU3FoldedGrid` slab mutation `rc=74`, and 3 Bazinga `OMZA01` bridge controls `rc=74, 41, 32`).

> [!IMPORTANT]
> **v1.0.0 Soundness Quarantine (`EVID-SOUNDNESS-002`):** An adversarial audit of v1.0.0 (`f85e148`, `kernel_sha256=1d9c0f07...`) reproduced three false acceptances (ill-typed `DECL_DEF` bypass, `propext` axiom name spoofing, and wrapping `Nat` `u64` arithmetic). All v1.0.0 verification receipts are quarantined as `LEGACY_UNTRUSTED` in `data/evidentia_ledger.tsv`. **M0** patched all three defects (`kernel_sha256=0e664d3d...`), archived the three exploits as permanent regression tests, revoked all three exploits, and live re-validated all 17 core theorems, 48 GB10 theorems, and 15 `accelerated-cure` v2 theorems ([M0 Soundness Quarantine Receipt](docs/evidence/M0_SOUNDNESS_QUARANTINE_RECEIPT.md)).

| Milestone | Scope | Status |
|---|---|---|
| **M0** | v1.0.0 Soundness Quarantine (`EVID-SOUNDNESS-002`, `LEGACY_UNTRUSTED`), Patched Pure-OM-2 Kernel (`0e664d3d...`: full `DECL_DEF` + `tyE : Sort _` checking, canonical `propext` schema enforcement, checked non-wrapping `Nat`/`Int`/Farkas arithmetic `rc=83`), 3 Archived Binary Exploit Regressions + 5 New CLI Controls, and Live Re-Validation (`75` hash-chained ledger rows, `18/18` valid claims `REVALIDATED_PASS`, `3/3` exploits `REVOKED_INVALID`) | `PASS` ([M0 Soundness Receipt](docs/evidence/M0_SOUNDNESS_QUARANTINE_RECEIPT.md)) |
| **M1A** | Frozen `OMEV02` Merkle-DAG Specification (`specs/OMEV02_MERKLE_DAG_SPEC.md`) & Pure-OM-2 Storage Engine (`src/evidentia_store.om` -> `build/evidentia_store`, `omega-inspector CLEAN`, `call_cycles=0`): dynamic `global T *`/`enlarge` arenas (`100,000`-expr scaling test `2.40 MB` PASS), `200`-cycle `mapnew`/`mapdrop` slot reuse + `pread` fallback, `4/4` golden byte-exact fixtures, `11/11` adversarial controls (`rc=74, 85`), and M0 kernel fail-closed isolation (`rc=74`) | `PASS` ([M1A Storage Receipt](docs/evidence/M1A_OMEV02_STORAGE_RECEIPT.md)) |
| **M1B + M2A** | Standalone `OMEV02` Dependent Type Theory Core (`src/evidentia_kernel_v2.om` -> `build/evidentia_kernel_v2`, `05cb298f...`, `CLEAN`, `call_cycles=0`: algebraic universe decision procedure differentially checked vs Lean `4.33.1`, `> 2^128` multi-limb `Nat`, beta/zeta/delta/eta, `Prop` proof irrelevance, strict `opaque`/`propext` admission, `12/12` adversarial controls) + Streaming `lean4export` v3.1.0 -> `OMEV02` Ingestor (`src/evidentia_l4e_ingest.om`, `759b4b79...`, `CLEAN`, `call_cycles=0`: deterministic 52-decl `Init / Nat.add_comm` pilot `60,699 B -> 32,768 B`, `nanoda 52/52`, `evidentia_store` valid, `kernel_v2` honestly fails closed `rc=85` until M1C adds inductives) | `PASS` ([M1B+M2A DTT & Pilot Receipt](docs/evidence/M1B_M2A_DTT_PILOT_RECEIPT.md)) |
| **M1C** | Zero-Lean `OMEV02` Replay of Inductives, Derived Recursors, `Proj`/Structure `Eta`, `Quot`, and `Nat`/`String` Literals (`src/evidentia_kernel_v2.om` -> `build/evidentia_kernel_v2`, `8b6dd782...`, `omega-inspector CLEAN`, `functions=193`, `edges=527`, `call_cycles=0`, `reg_over=0`, `param_over6=0`): strict positivity (`rc=78`), large-elim (`rc=79`), independently derived recursors + iota/K-like reduction (`flags & 2`), zero-Lean (`env PATH=/usr/bin:/bin`) replay of `52/52` `Init / Nat.add_comm` (`ef783067...`, `0` axioms, matching `nanoda 52/52`) and `8/8` `Quot` pilot (`44eb77c5...`, `Quot.sound` only, matching `nanoda 8/8`), `20/20` CLI adversarial controls + `1` planted 1-byte slab tamper (`rc=74`), honest fail-closed `rc=85` on mutual/nested inductives (`numNested > 0`) until M1D | `PASS` ([M1C Inductives & Replay Receipt](docs/evidence/M1C_INDUCTIVES_REPLAY_RECEIPT.md)) |
| **M1D** | Advanced Lean 4 Compatibility & Full 20-Family Adversarial Suite (`src/evidentia_kernel_v2.om` -> `build/evidentia_kernel_v2`, `d5211fa1...`, `CLEAN`, `functions=216`, `edges=652`, `call_cycles=0`; `src/evidentia_l4e_ingest.om` -> `build/evidentia_l4e_ingest`, `9e58ad6a...`, `CLEAN`, bit-exact backward compatibility): reflexive (`RTree`), mutual (`MEven`/`MOdd`), and nested (`NRose` over `MList`, Lean 4 nested-to-mutual reduction) inductives with independently derived primary + auxiliary recursors and iota reduction, declaration safety (`unsafe`/`partial` `rc=85`), reducibility hints priority, `EX2_MDATA` transparency + strict typing, zero-Lean (`env PATH=/usr/bin:/bin`) replay of `53/53` `m1d_advanced_v4331.omev2` (`bede5065...`, `0` axioms, matching `nanoda 53/53`), and all `20/20` rule-oriented adversarial families (`36/36` kernel v2 CLI controls + `2` live slab tampers `rc=74`) | `PASS` ([M1D Advanced Inductives Receipt](docs/evidence/M1D_ADVANCED_INDUCTIVES_RECEIPT.md)) |
| **M2B (Phase 1) + Bazinga Bridge** | Full `yang @ c03e96c` (`v4.32.0`) Reconciliation (`1,347/1,347` rows = `1,337` proofs + `7` replay scripts + `3` orphan libs, `0` code-level `sorry`/`native_decide`/`axiom`, [YANG_M2B_RECONCILIATION.md](specs/YANG_M2B_RECONCILIATION.md)) + O(1) Hash-Indexed Kernel v2 (`2a196347...`, `CLEAN`, `functions=232`, `edges=701`, `call_cycles=0`, `Nat.gcd`, DAG dedup/memo) verifying `29/29` (`100%`) pure-Lean `yang` modules zero-Lean (`Stage 1 SU3FoldedGrid`: `1,615/1,615` decls in `0.72 s` committed in `gate_all.sh`; `Stage 2 YangPure10` all `29/29` deduplicated: `4,814/4,814` decls in `174.24 s`, matching `nanoda_bin`; `1,308` Mathlib/`ym_core` proofs staged for M2B Phase 2 with `OpenAiYmBridge` export proven) + Live Non-TCB Bazinga `OMZA01` Bridge (`src/evidentia_bazinga_sync.om`, `1a4e17cd...`, `CLEAN`, `call_cycles=0`, 2-node confluent sync + zero-Lean replay of `113` decls + `OMQT01` quarantine `rc=74/41/32`, [BAZINGA_OMZA01_BRIDGE_SPEC.md](specs/BAZINGA_OMZA01_BRIDGE_SPEC.md)) | `PASS` ([M2B-P1 & Bazinga Receipt](docs/evidence/M2B_YANG_PURE29_BAZINGA_RECEIPT.md)) |
| **M1** | Pure-OM-2 `OMEV01` Deductive Kernel (`evidentia_kernel`, `11/11` neg controls `rc=71..80`), Shared `.espec` Dual-Emitter & 3-Way Semantic AST Verifier (`evidentia_frontend`, `17/17` `DUAL_VERIFIED`, `--neg-flip-ge-gt` `rc=81`), 3-Axis Epistemic Diamond Lattice Certificates (`evidentia_cert`, `6/6` adversarial controls), and Append-Only Soundness Re-Validation Ledger (`evidentia_reval`, `13` hash-chained rows, `--neg-history-tamper` `rc=76`) | `PASS` ([Kernel Receipt](docs/evidence/M1_KERNEL_DUALCHECK_RECEIPT.md), [Cert & Reval Receipt](docs/evidence/M1_CERT_REVAL_RECEIPT.md)) |
| **M2** | Executable Proof-to-Silicon Unity: Outward-Rounded Q28 Interval Core (`evidentia_interval_core`), `OSC1IR` Binary IR Mutant Collider (`150/173` AArch64 mutants killed; `81/81` on mul/div/gate), and Live 48-SM Blackwell GB10 `393,216/393,216` 0-Diff Parity (`--neg-bitflip` `rc=72`, `NVIDIA_MODS=0`, `XID_DELTA=0`) | `MICROKERNEL_SASS_PASS` ([Silicon Unity Receipt](docs/evidence/M2_SILICON_UNITY_RECEIPT.md)) |
| **M3** | Untrusted 48-SM GB10 Parallel Proof Search (`1,048,576` candidates at `3.07B` to `3.65B` cands/sec, `16/16` materialized `OMEV01` proofs = `48` zero-axiom theorems checked by `evidentia_kernel`, `--neg-poison-gpu` `rc=82`, `NVIDIA_MODS=0`, `XID_DELTA=0`), No-Lean Release Reproduction (`PATH=/usr/bin:/bin` PASS), `LEAN_SEVERANCE` Audit, Master Gate & Public Release (`v1.0.0`) | `MICROKERNEL_SASS_PASS` ([M3 Search Receipt](docs/evidence/M3_GB10_SEARCH_RECEIPT.md), [Lean Severance Audit](docs/evidence/LEAN_SEVERANCE_AUDIT.md), [Master Receipt](docs/evidence/EVIDENTIA_MASTER_RECEIPT.md)) |

## Reproducible Verification

```sh
# Build from source and test native authoring, rejection and round trips
make check-native                         # Linux AArch64
make check-native-macos                   # Apple Silicon

# Run all CPU gates on the Linux AArch64 harness host
OMC_BIN=../omega-mv/seed/out/omc bash scripts/gate_all.sh --skip-gpu

# Verify both tracked file manifests on Linux
sha256sum -c SHA256SUMS.txt
sha256sum -c docs/evidence/SHA256SUMS.txt
```

Omit `--skip-gpu` only in a reserved GB10 window. The old `--no-lean`
flag is accepted for compatibility. Native verification is the default.

## Public Repositories

- [Canonical Interplane repository](https://interplane.io/drakestapleton/omega-evidentia)
- **GitHub Mirror:** https://github.com/drakestapleton/omega-evidentia
- **Flagship Scientific Consumer (`accelerated-cure` v2):** https://github.com/drakestapleton/accelerated-cure

## License

Licensed under `Apache-2.0 WITH LLVM-exception` (see [LICENSE](LICENSE) and [NOTICE](NOTICE)).
