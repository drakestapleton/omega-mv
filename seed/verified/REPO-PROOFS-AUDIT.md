<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# Repository-Wide Evidentia `OMEV02` Proof & Zero-Axiom Audit

This document records the complete, fail-closed audit of **every tracked `.evp` proof file across the entire `omega-mv` repository outside `evidence/` and `seed/verified/`** (`54 / 54` files), together with a repository-wide zero-axiom / zero-`sorry` / zero-`admit` / zero-`opaque` / zero-`quot` static audit across **all `90` `.evp` files** (`54` repo + `36` under `seed/verified/proofs/`, plus `2` pinned upstream native bases) and **all 49 tracked historical `.lean` files**.

Reproducible pure POSIX `sh` gate (standalone Pure Omega/Lean):

```sh
sh seed/verified/audit_repo_proofs.sh
```

Supports `EVIDENTIA_STORE`, `EVIDENTIA_KERNEL`, `OMEGA_EVIDENTIA_DIR`, and `AUDIT_WORK_DIR` overrides for integration into `seed/verified/verify_all.sh`.

---

## 1. Executive Summary & Verdicts

### Verified Prover Toolchain (Dual-ISA Lockstep)

Every `.evp` proof file in this audit was freshly authored into `build/verified/repo_audit/` via `evidentia_store author` and machine-checked in fail-closed dual-ISA lockstep via `evidentia_kernel_v2_dual --verify-v2 --no-axioms` (enforcing identical exit codes, stderr, `/proc/self/exe` self-hashes, and normalized stdout across both ISAs):

| Component | Path | Target | SHA-256 |
|---|---|---|---|
| **Oracle A** (TCB, unmodified upstream) | `build/verified/prover/a64/evidentia_kernel_v2` | `a64linux` (static ELF64) | `b3f973177eef93f4ae1e42455ef27bdcaa5ad34ad3e2e3a8c943be172d2c8239` |
| **Oracle B** (native zero-QEMU) | `build/verified/prover/bin/evidentia_kernel_v2_x86` | `x86linux` (static ELF64) | `c084dad813aeb2639e00baaa2b5175b0ab637561535303feef7bb7b26e6778b9` |
| **Dual-ISA Lockstep Wrapper** | `build/verified/prover/bin/evidentia_kernel_v2_dual` | POSIX `sh` | `ffa19406953212fb3244b76ce8a3bc2159072a8af0de5ca1cbc64981a059a871` *(Spark wrapper; Phase 2 x86 wrapper was `36f0aa86...`)* |
| **Authoring Store** (untrusted) | `build/verified/prover/bin/evidentia_store` | `x86linux` (static ELF64) | `4cfff47b7cfa2c6ce9cce083d7ef5309a0c5473e3ec429aca6732fb2af2a594f` |
| **Pinned Upstream Native Specs** | `build/verified/prover/omega-evidentia` (`69181258`) | `specs/native/{induction,arithmetic}.evp` | Pinned below |

### Headline Audit Verdicts

| Audit Scope | Result | Verdict |
|---|---|---|
| Tracked repo `.evp` outside `evidence/` & `seed/verified/` | **54 / 54** accounted for (`0` missing, `0` unclassified; `0` `.evp` in `evidence/`) | **PASS** |
| Positive repo `.evp` proofs (dual-ISA `--verify-v2 --no-axioms`) | **35 / 35** `OMEV02_KERNEL_V2_PASS`, `axiom_mask=0`, `declared_axioms=NONE` (**580** own theorems; **863** cumulative slab goals) | **PASS** |
| Negative control repo `.evp` files (`*-broken.evp`, `*_bad.evp`, `*_broken_*.evp`) | **19 / 19** encoded cleanly (`goals=0`), rejected semantically with **`rc=76`** (`K_ERR_DEFEQ`) on both ISAs | **PASS** |
| Committed `.omev2` binary slabs across entire repo | **27 / 27** **`EXACT_BYTES`** (`cmp -s` = 0 vs freshly authored slabs; `0` `.omev2` under `seed/verified/`) | **PASS** |
| Non-committed `.omev2` documented roots / SHA-256 pins (`router`, `gather`, `state`, `quantization`, `Margins`, `gpu/m11/serve/Admission`) | **6 / 6** exact match to documented Merkle roots & SHA-256 pins (incl. `state.omev2.sha256`) | **PASS** |
| Committed `.goals` files (`proofs/flow/*.goals` + `addresses.goals`) | **8 / 8** `proofs/flow/*.goals` `EXACT_BYTES`; `addresses.goals` **7 / 7** `Q36.*` `EXACT_BYTES` | **PASS** |
| 1-byte certificate tamper control (`chamber.omev2` copy) | **1 / 1** rejected with **`rc=74`** (`K_ERR_CORRUPT`) on both ISAs | **PASS** |
| Static zero-axiom/zero-`sorry`/zero-`admit`/zero-`opaque`/zero-`quot` scan across ALL `.evp` files (+ 2 native bases) | **0 violations** across all **90** `.evp` files (`54` repo + `36` `seed/verified/proofs/`, plus `2` native bases) | **PASS** |
| Static zero-axiom/zero-`sorry`/zero-`admit`/zero-`opaque`/zero-`quot`/zero-`native_decide` scan across ALL `.lean` files | **0 violations** across all **49** tracked `.lean` files (47 outside `evidence/`, 2 immutable inside `evidence/`; 6/6 scanner negative self-tests caught) | **PASS** (static) / **NOT_RUN** (Lean 4 kernel replay; see §4) |

---

## 2. Upstream Native Base Slabs (`omega-evidentia@69181258`)

Twelve repository `.evp` files extend the pinned upstream Evidentia native foundation (`specs/native/induction.evp` and `specs/native/arithmetic.evp` from `omega-evidentia` commit `69181258a07e7c653faab8c334f6f02946bd114d`). Both base specs were statically scanned (`0` axioms) and machine-checked in dual-ISA lockstep with `--no-axioms` before authoring any dependent repository proof:

| Base Spec | Parent | Source SHA-256 | Decls | Axiom Mask | Dual-ISA `slab_merkle_root` | Verdict |
|---|---|---|---:|---|---|---|
| `specs/native/induction.evp` | none | `ab7d685d5b12ed88f57867b5562a8da31d7a8074da117dd634a582273a5a7009` | 18 | `0` (`NONE`) | `15c62e7e9dcd0868745939fceacf03a8c500d7a08deb67a35483fd1c11f00016` | **PASS** |
| `specs/native/arithmetic.evp` | `induction.evp` | `65aef100cb242fa8ae9fec2dafc44ec418926ca8982005af8cb47aa9649aa8c3` | 38 | `0` (`NONE`) | `f9ff1ecb3b92405fda2d007c30fc7575058b252acd03589dc7110a8549db23b6` | **PASS** |

---

## 3. Complete Audit Table: All 54 Repository `.evp` Files

### 3.1 Standalone Positive Proofs (`18 / 18 PASS`, `17 / 17` Committed `.omev2` `EXACT_BYTES`)

| # | `.evp` File | Base | Verdict | Decls | Own Thms | Axiom Mask | Dual-ISA `slab_merkle_root` | Committed `.omev2` Parity |
|---:|---|---|---|---:|---:|---|---|---|
| 0 | `aienux/aienos/proofs/admission.evp` | standalone | **PASS** | 5 | 3 | `0` (`NONE`) | `586e65713510d9e5920aea7c5a08d4ae7bdf850608c7328f7075b9c8c73da02e` | none (verified live; `sha256=c5aa94e6...`) |
| 1 | `core/physis/proofs/physis_foundation.evp` | standalone | **PASS** | 126 | 50 | `0` (`NONE`) | `24fa5e6d95637118f9337d8a959724832b55acc9e9ffa435986bbc185669aa2b` | `EXACT_BYTES` (`physis_foundation.omev2`) |
| 2 | `core/physis/self/proofs/physis_self_trust.evp` | standalone | **PASS** | 80 | 22 | `0` (`NONE`) | `df87d67b0e1b350d69ffa710eccd9b546bdc840cb5dcaa108ba837ebe410d774` | `EXACT_BYTES` (`physis_self_trust.omev2`) |
| 3 | `gpu/intel/xe/proofs/xe_swsb_rules.evp` | standalone | **PASS** | 70 | 12 | `0` (`NONE`) | `64a275917f3377e8ffe226e49e1ca7ef2eae9677eddc51fa26de35ef31d282d6` | `EXACT_BYTES` (`docs/evidence/intel-xe-investigation-202612/xe_swsb_rules.omev2`) |
| 4 | `proofs/flow/capacity.evp` | standalone | **PASS** | 23 | 5 | `0` (`NONE`) | `b6ca13f41c810759e18be6c5b1617a7181e3bb6be6a8057abff35b91efd41deb` | `EXACT_BYTES` (`proofs/flow/capacity.omev2` + `.goals`) |
| 5 | `proofs/flow/conservation.evp` | standalone | **PASS** | 29 | 6 | `0` (`NONE`) | `5d801260fe0eae2045e21bf4c3e357a1d9ed4e65ecc0adddd69679e41dba3955` | `EXACT_BYTES` (`proofs/flow/conservation.omev2` + `.goals`) |
| 6 | `proofs/flow/determinism.evp` | standalone | **PASS** | 12 | 4 | `0` (`NONE`) | `8b3289a759086099922fd2936d15d72f801b9d6f84094764ab12c32b02543ffb` | `EXACT_BYTES` (`proofs/flow/determinism.omev2` + `.goals`) |
| 7 | `proofs/flow/ownership.evp` | standalone | **PASS** | 32 | 5 | `0` (`NONE`) | `1733350b92a05f6b354f470a89e9a68dab1c470406cebd3ef671cea933d822ef` | `EXACT_BYTES` (`proofs/flow/ownership.omev2` + `.goals`) |
| 8 | `proofs/word_replay/m3_word_replay.evp` | standalone | **PASS** | 41 | 23 | `0` (`NONE`) | `9bffb418a4071ef957d8ca50b72bf108bf5b67f7dcf2cf86a37ba2e972c7e2ec` | `EXACT_BYTES` (`m3_word_replay.omev2`) |
| 9 | `seed/stablehlo/proofs/shlo_rsi_gate.evp` | standalone | **PASS** | 66 | 15 | `0` (`NONE`) | `3a1d58d392fc7fe6eaf9e32662b012bc2cf31ad8f544c58deaee50258ee14635` | `EXACT_BYTES` (`shlo_rsi_gate.omev2`) |
| 10 | `seed/substrate/m1_authorship/seed0_equiv.evp` | standalone | **PASS** | 83 | 15 | `0` (`NONE`) | `5d08d81390b130d74dfc7ba8ad61a299f11d77b06a1d833cd20f15c815c46a46` | `EXACT_BYTES` (`seed0_equiv.omev2`) |
| 11 | `seed/substrate/m3_translation_val/tv_soundness.evp` | standalone | **PASS** | 20 | 5 | `0` (`NONE`) | `579a67a7fe21c7ec343bf36ff08a2c64124448cc0d382c601bf66667e48b91b9` | `EXACT_BYTES` (`tv_soundness.omev2`) |
| 12 | `train/forge/proofs/cp_ring_online_softmax.evp` | standalone | **PASS** | 44 | 21 | `0` (`NONE`) | `0fb9d2019126aa82f224122785cd84d8a04ab3f588fd562689ad0f11e6709e6f` | `EXACT_BYTES` (`cp_ring_online_softmax.omev2`) |
| 13 | `train/forge/proofs/elastic_epoch_mono.evp` | standalone | **PASS** | 71 | 23 | `0` (`NONE`) | `a6edf2b87222bfa772848a3e6dfaf795d5e9a5b905426c6e127f8416ec643dbe` | `EXACT_BYTES` (`elastic_epoch_mono.omev2`) |
| 14 | `train/forge/proofs/grad_ef_residual_bound.evp` | standalone | **PASS** | 23 | 9 | `0` (`NONE`) | `908cfc51a1123f9f3a33ab71715fd52cf0ac57400a195919aa46616df9b74351` | `EXACT_BYTES` (`grad_ef_residual_bound.omev2`) |
| 15 | `train/forge/proofs/loss_scale_progress.evp` | standalone | **PASS** | 64 | 29 | `0` (`NONE`) | `4b5798a7b9a69fdb7ff658353929195a5c3a17db4a0764282efdccef8843efa6` | `EXACT_BYTES` (`loss_scale_progress.omev2`) |
| 16 | `train/forge/proofs/mrmoe_prefix_causality.evp` | standalone | **PASS** | 50 | 25 | `0` (`NONE`) | `e9d77a099a2e9fbb8a0428a59826efe0c7b5dafa559366ca13c3c293bdf2861a` | `EXACT_BYTES` (`mrmoe_prefix_causality.omev2`) |
| 17 | `train/forge/proofs/om4_feistel_exact_inv.evp` | standalone | **PASS** | 58 | 20 | `0` (`NONE`) | `5fddd9c9b2485e5bd697ecded86d3adde4fc960362ad0a17fd44925833757ab0` | `EXACT_BYTES` (`om4_feistel_exact_inv.omev2`) |

### 3.2 Standalone Negative Controls (`15 / 15 PASS`, All Encode `goals=0` and Kernel-Reject `rc=76`)

| # | `.evp` File | Base | Verdict | Decls | Encode | Dual-ISA Kernel `rc` | Falsified Claim |
|---:|---|---|---|---:|---|---|---|
| 18 | `core/physis/proofs/physis_broken_cbf.evp` | standalone | **PASS** | 9 | `goals=0` | `rc=76` (`K_ERR_DEFEQ`) | `Physis.CBF.brokenUnboundedStep`: step bound without CBF barrier |
| 19 | `core/physis/proofs/physis_broken_dim.evp` | standalone | **PASS** | 13 | `goals=0` | `rc=76` (`K_ERR_DEFEQ`) | `Physis.Dim.brokenKelvinAbsAdd`: `KelvinAbs + KelvinAbs` admissible |
| 20 | `core/physis/proofs/physis_broken_elim.evp` | standalone | **PASS** | 11 | `goals=0` | `rc=76` (`K_ERR_DEFEQ`) | `Physis.Obs.brokenSignMaskElim`: unsafe observer cancellation |
| 21 | `core/physis/self/proofs/physis_self_broken_accept.evp` | standalone | **PASS** | 13 | `goals=0` | `rc=76` (`K_ERR_DEFEQ`) | `PhysisSelfBroken.forgedSelfAccept`: self-claim overrides failed parity |
| 22 | `core/physis/self/proofs/physis_self_broken_profit.evp` | standalone | **PASS** | 16 | `goals=0` | `rc=76` (`K_ERR_DEFEQ`) | `PhysisSelfBroken.unprofitablePromoted`: promotes below breakeven |
| 23 | `proofs/flow/capacity-broken.evp` | standalone | **PASS** | 9 | `goals=0` | `rc=76` (`K_ERR_DEFEQ`) | `Flow.F03.brokenCapacityOverflow`: reserve without decrementing free |
| 24 | `proofs/flow/conservation-broken.evp` | standalone | **PASS** | 8 | `goals=0` | `rc=76` (`K_ERR_DEFEQ`) | `Flow.F01.brokenSilentDrop`: wait belt (`allowDrop=off`) permits drop |
| 25 | `proofs/flow/determinism-broken.evp` | standalone | **PASS** | 4 | `goals=0` | `rc=76` (`K_ERR_DEFEQ`) | `Flow.F06.brokenSkipEvent`: two-step trace skips first event |
| 26 | `proofs/flow/ownership-broken.evp` | standalone | **PASS** | 16 | `goals=0` | `rc=76` (`K_ERR_DEFEQ`) | `Flow.F02.brokenInFlightFree`: frees in-flight Lift allocation on cancel |
| 27 | `train/forge/proofs/cp_ring_online_softmax_bad.evp` | standalone | **PASS** | 15 | `goals=0` | `rc=76` (`K_ERR_DEFEQ`) | `OnlineSoftmaxBad.brokenMergeAssoc`: unrescaled softmax merge assoc |
| 28 | `train/forge/proofs/elastic_epoch_mono_bad.evp` | standalone | **PASS** | 21 | `goals=0` | `rc=76` (`K_ERR_DEFEQ`) | `ElasticBad.brokenDropEpochUnchanged`: node drop without epoch bump |
| 29 | `train/forge/proofs/grad_ef_residual_bound_bad.evp` | standalone | **PASS** | 15 | `goals=0` | `rc=76` (`K_ERR_DEFEQ`) | `GradEFBad.brokenConservation`: drops residual yet claims conservation |
| 30 | `train/forge/proofs/loss_scale_progress_bad.evp` | standalone | **PASS** | 18 | `goals=0` | `rc=76` (`K_ERR_DEFEQ`) | `LossScaleBad.brokenBackoffProgress`: overflow leaves positive scale fixed |
| 31 | `train/forge/proofs/mrmoe_prefix_causality_bad.evp` | standalone | **PASS** | 17 | `goals=0` | `rc=76` (`K_ERR_DEFEQ`) | `MrMoeBad.brokenNonPeeking`: future-peeking prefix sum equals causal |
| 32 | `train/forge/proofs/om4_feistel_exact_inv_bad.evp` | standalone | **PASS** | 16 | `goals=0` | `rc=76` (`K_ERR_DEFEQ`) | `FeistelBad.brokenRoundTrip`: adds `F(u)` instead of subtracting in inverse |

### 3.3 In-Repo Chained `proofs/flow/` Chain (`8 / 8 PASS`: 4 Positives `EXACT_BYTES` + 4 Negatives `rc=76`)

Chain topology per `tests/flow/chamber/roots.tsv` and `tests/flow/chamber/Makefile`: `conservation` → `authority` → `progress` → `replication` → `chamber` (each `*-broken.evp` extends its positive sibling slab).

| # | `.evp` File | Kind | Base Slab | Verdict | Decls | Own Thms | Axiom Mask | Dual-ISA `slab_merkle_root` / Kernel `rc` | Committed `.omev2` Parity |
|---:|---|---|---|---|---:|---:|---|---|---|
| 33 | `proofs/flow/authority.evp` | POS | `proofs/flow/conservation.evp` | **PASS** | 35 | 2 | `0` (`NONE`) | `519924f8bd026865c9bae822def0f1562b98fd76f1d0de1ade0bad22ad7012c3` | `EXACT_BYTES` (`authority.omev2` + `.goals`) |
| 34 | `proofs/flow/authority-broken.evp` | NEG | `proofs/flow/authority.evp` | **PASS** | 36 | - | - | `rc=76` (`K_ERR_DEFEQ`): `TL.brokenGrant` | - |
| 35 | `proofs/flow/progress.evp` | POS | `proofs/flow/authority.evp` | **PASS** | 42 | 4 | `0` (`NONE`) | `d9ce62f8f8f91c1557e93e768e78fa9688a0a1927e874339dec0000f642e8ca8` | `EXACT_BYTES` (`progress.omev2` + `.goals`) |
| 36 | `proofs/flow/progress-broken.evp` | NEG | `proofs/flow/progress.evp` | **PASS** | 43 | - | - | `rc=76` (`K_ERR_DEFEQ`): `TL.brokenProgress` | - |
| 37 | `proofs/flow/replication.evp` | POS | `proofs/flow/progress.evp` | **PASS** | 51 | 2 | `0` (`NONE`) | `7ff0454ca5a28abeeba2555ef99447024985a45a028807f70e500c76cf06a631` | `EXACT_BYTES` (`replication.omev2` + `.goals`) |
| 38 | `proofs/flow/replication-broken.evp` | NEG | `proofs/flow/replication.evp` | **PASS** | 52 | - | - | `rc=76` (`K_ERR_DEFEQ`): `TL.brokenLineage` | - |
| 39 | `proofs/flow/chamber.evp` | POS | `proofs/flow/replication.evp` | **PASS** | 63 | 7 | `0` (`NONE`) | `0c588fbfd905f4f915ea566158eb2e755c94a006639bad1f7525cdd3ac73a9c6` | `EXACT_BYTES` (`chamber.omev2` + `.goals`) |
| 40 | `proofs/flow/chamber-broken.evp` | NEG | `proofs/flow/chamber.evp` | **PASS** | 64 | - | - | `rc=76` (`K_ERR_DEFEQ`): `TL.brokenCoverage` | - |

### 3.4 Upstream Native-Base-Dependent Positive Proofs (`12 / 12 PASS`: `6 / 6` Committed `.omev2` `EXACT_BYTES` + `6 / 6` Documented Root/SHA-256 Pins `EXACT`)

| # | `.evp` File | Base Slab | Verdict | Decls | Own Thms | Axiom Mask | Dual-ISA `slab_merkle_root` | Committed `.omev2` / Pin Parity |
|---:|---|---|---|---:|---:|---|---|---|
| 41 | `docs/evidence/q36-fp8-tile-20261217/addresses.evp` | `native/induction.evp` | **PASS** | 43 | 7 | `0` (`NONE`) | `edf49a5cf932ce94908f4ab695e498fa52d83ac1b541965825df54a07777cf45` | `EXACT_BYTES` (`addresses.omev2` + 7/7 `Q36.*` `.goals`) |
| 42 | `docs/evidence/q36-tile-t01-20261217/router.evp` | `native/induction.evp` | **PASS** | 25 | 4 | `0` (`NONE`) | `ab7cbf392b33c6c435f7cbc497e899fe2e09568078c2a946e566e22e2f7507b2` | No `.omev2`; matches `REPLAY.md` root & sha `32a8f66a...` |
| 43 | `docs/evidence/q36-tile-t2-20261217/gather.evp` | `q36-fp8-tile/addresses.evp` | **PASS** | 49 | 4 | `0` (`NONE`) | `ccf286be7f73f848b9c6584fd4f0c9914dea9fb6db7911ac7058d007d3aaa160` | No `.omev2`; matches `REPLAY.md` root & sha `0ef7caf8...` |
| 44 | `docs/evidence/q36-tile-t3-replay-20261217/state.evp` | `q36-fp8-tile/addresses.evp` | **PASS** | 59 | 8 | `0` (`NONE`) | `5f3232d18012d639473414683280d27912953bf3d4a7b973a881a6f340181b3b` | No `.omev2`; matches `state.omev2.sha256` (`5863da09...`) & `REPLAY.md` root |
| 45 | `bench/energy_h2h/quantization.evp` | `native/arithmetic.evp` | **PASS** | 40 | 2 | `0` (`NONE`) | `969119bfa672d55440aeab494cb6ad84c61c6cf589da0f6642639655584c57f8` | No `.omev2`; matches `bench/energy_h2h/README.md` root |
| 46 | `bench/q36_conformance/specs/Margins.evp` | `native/arithmetic.evp` | **PASS** | 43 | 4 | `0` (`NONE`) | `9308cc69c57db41112f906485e5a078ac263b6681e77fe626438478f0c2a2734` | No `.omev2`; matches `bench/q36_conformance/README.md` root |
| 47 | `gpu/m11/serve/Admission.evp` | `native/arithmetic.evp` | **PASS** | 52 | 13 | `0` (`NONE`) | `6441b39faebf04e20d7ec36caa489621aa2566a4b9724d48041cb7a76363794f` | No `.omev2`; matches `gpu/m11/serve/Makefile` `R` pin |
| 48 | `proofs/g9/residual.evp` | `native/arithmetic.evp` | **PASS** | 45 | 5 | `0` (`NONE`) | `53913cb241ad81f68bc54194eaf0a523a7da037ab4b5364f851375ef4e97a2af` | `EXACT_BYTES` (`proofs/g9/residual.omev2`) |
| 49 | `proofs/l554/channel.evp` | `native/arithmetic.evp` | **PASS** | 45 | 4 | `0` (`NONE`) | `925ac17624fc0b9f7b60df3de16af55baccc90dc3d2112ec17ee2752d89cd92d` | `EXACT_BYTES` (`proofs/l554/channel.omev2`) |
| 50 | `tools/do-gpu/Budget.evp` | `native/arithmetic.evp` | **PASS** | 54 | 14 | `0` (`NONE`) | `7b31e62dfa34eadd79db4769632613f3113ea16bc36684706c2723b1a736c163` | `EXACT_BYTES` (`tools/do-gpu/tests/budget.omev2`) |
| 51 | `tools/do-gpu/certified/observed/Admission.evp` | `tools/do-gpu/Budget.evp` | **PASS** | 138 | 84 | `0` (`NONE`) | `675e5232e49a4eff2d118c77a619abfdd4d14c0dbe91a40f168c467b64113fd3` | `EXACT_BYTES` (`tools/do-gpu/certified/observed/Admission.omev2`) |
| 52 | `tools/do-gpu/certified/omzg/observed/Packet.evp` | `native/arithmetic.evp` | **PASS** | 157 | 119 | `0` (`NONE`) | `44c8da89bcee4cf300331165dd2cfb88e9e121cbcd98b40585f4f2566cbf5e0f` | `EXACT_BYTES` (`tools/do-gpu/certified/omzg/observed/Packet.omev2`) |

> Note on `addresses.goals`: `docs/evidence/q36-fp8-tile-20261217/addresses.goals` records the 7 `Q36.*` theorem goal hashes from `addresses.omev2` (filtering out the 5 inherited `Count.*`/`Switch.*` goals from `induction.evp`). Both the full `addresses.omev2` binary slab (`43` decls) and the filtered 7-line `Q36.*` goals list match `EXACT_BYTES`.

### 3.5 Chained `aienux/aienos/proofs/` Proof (`1 / 1 PASS`)

| # | `.evp` File | Base Slab | Verdict | Decls | Own Thms | Axiom Mask | Dual-ISA `slab_merkle_root` | Committed `.omev2` Parity |
|---:|---|---|---|---:|---:|---|---|---|
| 53 | `aienux/aienos/proofs/voice.evp` | `aienux/aienos/proofs/admission.evp` | **PASS** | 11 | 5 | `0` (`NONE`) | `f67d9924ffb782c82fd0c4499d2a1537333b83f9975a942d19ee08ffe82bd380` | none (verified live; `sha256=c7ded6da...`) |

---

## 4. Repository-Wide Zero-Axiom / Zero-`sorry` / Zero-`admit` / Zero-`opaque` / Zero-`quot` Scan

### 4.1 All `.evp` Files (Including `seed/verified/proofs/` `01..18` and Upstream Native Bases)

Across all **90** `.evp` files (`54` tracked repo + `36` under `seed/verified/proofs/`, `76` tracked + `14` Phase 3 `12..18{,-broken}.evp`, plus the 2 upstream native specs `induction.evp` and `arithmetic.evp`):

- **Top-level declaration keywords observed across all 90 `.evp` files:**
  `theorem` (1,846), `def` (1,408), `ctor` (723), `rec` (232), `inductive` (229), `recursive` (38), `recK` (26).
- **Forbidden declarations (`axiom`, `opaque`, `quot`, `sorry`, `admit`, `postulate`, `unsafe`):** **0** (`PASS`).
- **Complete disclosure of non-comment identifier substrings matching `admit` in `.evp`:**
  1. `seed/stablehlo/proofs/shlo_rsi_gate.evp:35,39,45,106`: inductive constructor `GateVerdict.admit` (ordinary data constructor, not a proof tactic or axiom).
  2. `seed/substrate/m3_translation_val/tv_soundness.evp:46,57`: pure boolean function `def TV.admit` (ordinary definition, not a proof tactic or axiom).
- Every positive `.evp` slab is additionally verified cryptographically by `evidentia_kernel_v2_dual --verify-v2 --no-axioms` with **`axiom_mask=0 declared_axioms=NONE`**.

### 4.2 All 49 Tracked Historical `.lean` Files (47 Outside `evidence/` + 2 Immutable Under `evidence/`)

A pure POSIX `awk` scanner stripping `--` line comments, nested `/- ... -/` block comments, and `"..."` string literals was run across all **49** tracked `.lean` files (`bridge/`, `docs/`, `evidence/`, `gpu/`, `proofs/om3_om4/`, `protocol/`, `seed/`, `tools/`, `train/`):

- **`axiom` declarations:** **0**
- **`sorry` / `sorryAx` proof terms:** **0**
- **`admit` tactics:** **0**
- **`opaque` declarations:** **0**
- **`Quot` / `Quotient` / `Quot.sound` uses in code:** **0**
- **`native_decide` / `unsafe` / `implemented_by` / `extern` / `postulate`:** **0**
- **Complete disclosure of every benign non-comment occurrence matching scanned keywords in `.lean`:**
  1. `protocol/uor-gpu/proofs/UorGpuWorld.lean:1119,1139,1141,1159,1161`: string literals `"propext"`, `"Classical.choice"`, `"Quot.sound"`, `"sorryAx"` inside `standardLeanAxioms` and `withinAxiomPolicy_standard_rejects_sorry` (which formally proves that any proof listing `"sorryAx"` is refused).
  2. `seed/helix/proofs/HiveShield.lean:147,158,169,181`: inductive constructor `| admit` / `.admit` on `inductive HiveConsensus`.
  3. `tools/do-gpu/certified/peer/Peer.lean:83`: hypothesis binder parameter name `(admit : valid (reserved paid hold) cap)` in `theorem cannotOverbook`.
  4. `tools/trit/proof/TritSignal.lean:551,572`: pure function `def admit` and `match admit allow acc v l with`.
  5. **Extra transparency note (`partial def`):** `tools/codebook/proof/CodebookProof.lean:303,312` defines two executable CLI test-vector helpers (`partial def loopGen`, `partial def loopDec`) invoked solely by `def main : IO Unit` (lines 321-334) and never referenced by any theorem.

### 4.3 Honest Mathematical Scope Boundary (Lean vs. Evidentia)

- **Evidentia `OMEV02` proofs (`54 / 54` repo `.evp` + `18/18` `seed/verified/proofs/` slabs):** Machine-checked **live** on this host in dual-ISA lockstep with `--no-axioms` (Oracle A native `a64linux`; Oracle B `x86linux` runs under `QEMU_USER_EMULATION` on Spark `aarch64` and natively on x86-64 hosts), enforcing **`axiom_mask=0 declared_axioms=NONE`** (zero axioms of any kind: not even `propext`, `Classical.choice`, or `Quot.sound`).
- **Historical Lean 4 files (`49 / 49` tracked `.lean`):** Audited **statically** for zero `axiom`/`sorry`/`admit`/`opaque`/`Quot`/`native_decide`/`unsafe`/`implemented_by`/`extern` (`PASS` on static audit). Per `AGENTS.md` (pure-Omega / zero-Lean host policy; Lean preserved strictly for historical replay on the Spark), Lean 4 compiler replay is **`NOT_RUN`** on this host; when replayed under Lean 4, standard Lean tactics (`omega`, `simp`, `decide`) may implicitly depend on Lean's built-in core axioms (`propext`, `Classical.choice`, `Quot.sound`).

---

## 5. Non-Vacuity & Tamper Controls Verified by `audit_repo_proofs.sh`

1. **19 / 19 Repository Negative Controls (`rc=76`):** Every tracked `*-broken.evp`, `*_bad.evp`, and `*_broken_*.evp` encodes cleanly (`goals=0`) via `evidentia_store author` and is rejected mathematically by `evidentia_kernel_v2_dual --verify-v2 --no-axioms` with exit code `76` (`K_ERR_DEFEQ`).
2. **1 / 1 Byte-Tamper Control (`rc=74`):** Flipping 1 byte at offset 16 of a scratch copy of `chamber.omev2` is rejected by `evidentia_kernel_v2_dual --verify-v2 --no-axioms` with exit code `74` (`K_ERR_CORRUPT`).
3. **6 / 6 Static Scanner Self-Tests:** On every run, `audit_repo_proofs.sh` generates synthetic scratch files containing `axiom` in `.evp`, `opaque` in `.evp`, `by admit` in `.lean`, `by sorry` in `.lean`, `axiom` in `.lean`, and `def admit : False := by admit` scoped as `TritSignal.lean`, and fails closed if the static scanner fails to reject any of the six.
4. **Inventory Drift Protection:** `audit_repo_proofs.sh` dynamically compares `git ls-files -- '*.evp' ':!evidence' ':!seed/verified'` and `git ls-files -- '*.omev2'` against the audited sets and fails closed if any `.evp` or `.omev2` is added, removed, or omitted without updating the audit.
