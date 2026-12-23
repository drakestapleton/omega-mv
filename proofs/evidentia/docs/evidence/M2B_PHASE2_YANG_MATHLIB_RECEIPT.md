# Milestone 2B (Phase 2): `yang @ c03e96c` Mathlib & `ym_core` Zero-Lean Replay Receipt

- **Repository:** `omega-evidentia` (Mac submission branch `codex/submit-m2b-p2-yang-mathlib` off `main @ 69181258a07e7c653faab8c334f6f02946bd114d`; Spark checkout `7a69d1e8a1a80deb6d86009e2df32048809ce78e`, branch `local/preserve-20261219` with pre-existing dirty files untouched)
- **Date:** 2026-12-21
- **Author:** M. Drake Stapleton (`ORCID 0009-0002-6890-7111`)
- **Execution Scope:** `CPU_ONLY` (zero GPU touch)
- **Pinned Target:** `/home/drakestapleton/workspace/yang` (strictly read-only, `git status` clean, branch `staging/yang-partition-bf09847`, commit `c03e96c498d9acd92cfc845d9adcd01ada5d8c3b`, Lean `v4.32.0`, `mathlib @ 81a5d257c8e410db227a6665ed08f64fea08e997`, `ym_core @ 3456e5e75cf8d4cd558955a5c7638fba2d68f464`)
- **Lean 4 Audit Metadata:** `sorry_count: 0`, `native_decide_count: 0`, `axioms: [propext, Classical.choice, Quot.sound]` (enforced strictly via `nanoda_bin` `unpermitted_axiom_hard_error: true` and `evidentia_l4e_ingest` `axiom_mask=0x7` across all `20/20` unique root-scoped closures), `broken-model negative controls: 61 refuted` (`36` `evidentia_kernel_v2` CLI adversarial controls + `4` regression slab tampers `rc=74` + `21` M2B Phase 2 live 1-byte slab tampers `rc=74`)

## Honest Summary and Open Gaps First

Fixing a real `proj_reduce_head` ordering bug in `dtt_step_defeq_core` closed **both** previously failing `K_ERR_DEFEQ rc=76` rejections (`SU3LargeFieldPeierls` `49,016` decls and `SU3SharpClusteringGap` `60,559` decls now pass zero-Lean `rc=0` with `0` regression failures across `49/49` kernel checks). **In the remaining corpus, `1,288 / 1,337` `yang @ c03e96c` proof files remain `NOT_RUN`** (including `SU3WidenedTemporalGap`, `SU3BlockDSW1Gap`, Balaban UV modules beyond `SU3BalabanBlockStep`, `SU3OrbitFortySix`, and `SU3ScorePhysical`, which hit `lake build` `timeout 120s`).

- **M2B Phase 2 root-scoped sample:** **`20 / 20` unique modules (`12 / 12` `MATHLIB`, `8 / 8` `YM_CORE`, `21` runs total)** passed all four stages (`lean4export-v4320` -> `nanoda_bin` -> `evidentia_l4e_ingest` -> zero-Lean `env PATH=/usr/bin:/bin evidentia_kernel_v2 --verify-v2`) plus 1-byte tamper rejection (`rc=74`). Zero kernel gaps remain in the attempted root-scoped set.
- **Full corpus numerator/denominator (`yang @ c03e96c`):** Combined with M2B Phase 1 (`29/29` pure-Lean proofs = `10 PURE_CORE` + `19 LOCAL_PURE`, `4,814` decls), **`49 / 1,337` proof files** (`29/29` pure + `12/76` `MATHLIB` + `8/1,232` `YM_CORE`) are now verified zero-Lean end-to-end, `0 / 1,337` fail `evidentia_kernel_v2`, and `1,288 / 1,337` are `NOT_RUN`.
- **Unscoped export and toolchain notes:** Unscoped full-module `SU3ShiftBudget` (`189,021` decls, `771 MB`) still fails `nanoda=101` (`Lean.reduceNat` depends on `Lean.trustCompiler`) and `kv2=76` because `Mathlib.Tactic.*` drags in metaprograms; root-scoped export cleanly isolates the theorem closures. On Spark, `TOOLCHAIN_PIN.sha256` pins Dec 12 `omc` (`6ac2b1e7...`), while installed `~/.local/bin/omc` and `~/omega-mv/seed/out/omc` are Dec 19 `7b9a7240...`; `gate_all.sh` was therefore not bypassed, and all `49` `evidentia_kernel_v2` checks were executed directly against `/tmp/yang_m2b_p2/ev_fix_bin`. On Mac, `src/evidentia_kernel_v2.om` carries the exact same fix (`omega-inspector CLEAN rc=0`), while `build/macos/evidentia_kernel_v2` (a separate `pread` variant without `LINUX_MAP_BEGIN`) was not rebuilt in this pass.
- **Spark sandbox note:** Spark `~/.elan/toolchains/`, `~/.cache/lean-ci-tools/nanoda_bin`, and `~/workspace/yang/.lake/` were empty/absent from prior disk cleanup. All Phase 2 builds ran isolated in `/tmp/yang_m2b_p2/` (`ELAN_HOME=/tmp/yang_m2b_p2/elan`, `leanprover/lean4:v4.32.0`, `nanoda_lib @ 7aa17cf6d5aca6a298db935f5a317076db2d1e25`, `cp -a` copy of `~/workspace/yang` with `8,639/8,639` Mathlib cache files restored). `~/workspace/yang` was never modified.

## What This Unlocks

Real production Mathlib-linked Yang-Mills proofs spanning `MeasureTheory`, `Haar` integration, `Matrix` algebra, `Equiv.piCongrLeft`, `Fin.snoc`, and `OpenAiYmBridge` (`1,499` to `60,559` declarations, up to `8.08M` expression nodes) now replay from scratch inside a zero-recursion Pure Seeded `OM-2` kernel binary with `env PATH=/usr/bin:/bin` and zero Lean installed, matching `nanoda_bin` on `20/20` root-scoped modules.

## 1. Root Cause and Pure-OM-2 Fix (`K_ERR_DEFEQ rc=76`)

Before the fix, `evidentia_kernel_v2` failed closed with `rc=76` (`K_ERR_DEFEQ`) on two `nanoda_bin`-accepted modules:
1. `SU3LargeFieldPeierls` (`decl_idx=48953`, `YangMills.SU3Peierls.configToSlicesEquiv_measurePreserving`, `where=1`): `Equiv.piCongrLeft` reduced LHS to `Eq.rec ... (Equiv.symm_apply_apply ...)` while RHS remained an unreduced `PROJ(Prod.0 : DFunLike.coe ... FVAR#1104 FVAR#1146)`.
2. `SU3SharpClusteringGap` (`decl_idx=52039`, `_private.SU3StrongCouplingClustering.0.YangMills.SU3Clustering.rectConfigEquiv_measurePreserving`, `where=2`): `Sum.inl (...)` vs `Nat.rec ... PROJ(Fin.0:Prod.1) PROJ(Fin.1:Prod.snd(3))`.

Disabling `defeq_cache`, `whnf_cache`, and `infer_cache` on `decl_idx=48953` produced the exact same `rc=76` (confirming caches were innocent). Ring-buffer tracing of the last 32 `dtt_step_defeq_core` pairs showed the exact ordering bug compared to `nanoda_lib/src/tc.rs:1039/1338`:
- In the symmetric non-`DECL_DEF` branch of `dtt_step_defeq_core`, `try_find_stuck_k_rec` / `try_match_k_rec` and `try_match_struct_eta` ran **before** `can_whnf1_head` / `proj_reduce_head`, returning `0` on failed K-reduction without ever reducing the projection on the opposite side.
- In both asymmetric branches (`dib == -1` and `dia == -1`), `delta_unfold_head` unfolded the `DECL_DEF` side **before** attempting `proj_reduce_head` on the projection side (unlike `nanoda`'s `try_unfold_proj_app`).

**Minimal fix (+35/-17 lines on Mac `src/evidentia_kernel_v2.om`; +35 lines on Spark `/tmp/yang_m2b_p2/ev_fix.om`):**
- Move `can_whnf1_head` / `proj_reduce_head` above `try_find_stuck_k_rec` (`try_match_k_rec` on Mac) and `try_match_struct_eta` in the symmetric non-`DECL_DEF` branch.
- Run `can_whnf1_head` / `proj_reduce_head` on the non-`DECL_DEF` side before `delta_unfold_head` in both asymmetric branches.

**Before / after (mutation check on identical `.omev2` bytes):**
- Before fix (`aab901f7...`): `SU3LargeFieldPeierls` `rc=76` (`62.96 s`), `SU3SharpClusteringGap` `rc=76` (`79.55 s`).
- After fix (`ee629abe...`): `SU3LargeFieldPeierls` `rc=0` (`60.63 s`, `695.0 MB` RSS, tamper `rc=74`), `SU3SharpClusteringGap` `rc=0` (`68.11 s`, `921.4 MB` RSS, tamper `rc=74`).
- Full regression suite on `ev_fix_bin`: **`REGRESSION_SUMMARY pass=49 fail=0`** (all `36/36` CLI adversarial controls, `3` selftests, `id_prop`, `nat_add_comm_v4331`, `quot_pilot_v4331`, `m1d_advanced_v4331`, `su3_folded_grid_v4320`, `SU3ShiftBudget_roots`, and `4/4` live 1-byte slab tampers `rc=74`).
- `omega-inspector scan --strict --json`:
  - Spark `/tmp/yang_m2b_p2/ev_fix.om`: `CLEAN`, `rc=0`, `functions=251`, `edges=767`, `max_regs=65`, `reg_over=0`, `param_over6=0`, `call_cycles=0`.
  - Mac `src/evidentia_kernel_v2.om`: `CLEAN`, `rc=0`, `functions=248`, `edges=745`, `max_regs=65`, `reg_over=0`, `param_over6=0`, `call_cycles=0`.

## 2. Tool Pins (Spark AArch64)

| Tool / Artifact | Path | Commit / Version | SHA-256 |
|---|---|---|---|
| `evidentia_kernel_v2` (pre-fix) | `~/workspace/omega-evidentia/build/evidentia_kernel_v2` | Spark `local/preserve-20261219` (Dec 13) | `aab901f7cc2ee9eff92d958ee1e890b7b468839c8ba957bc560c0ecda88fa4a4` |
| `ev_fix_bin` (post-fix) | `/tmp/yang_m2b_p2/ev_fix_bin` | Compiled from `ev_fix.om` (`014d7e38...`) with `omc` `7b9a7240...` | `ee629abecd6c607237d5cbebfef8de0a22df67fabd36abb112d4f331a9fd56d8` |
| `evidentia_l4e_ingest` | `~/workspace/omega-evidentia/build/evidentia_l4e_ingest` | Spark `local/preserve-20261219` (Dec 13) | `020237f47f3db36706bca5eb6f2c10c2067f7bc753b16cf376cc2aa2c04b76c0` |
| `lean4export-v4320` | `~/.local/bin/lean4export-v4320` | Lean `v4.32.0` (`8c9756b2...`), format `3.1.0` | `07f027214782863413437993b0d195a12ad903be104c27aac561a4bf42d2b5ed` |
| `nanoda_bin` | `/tmp/yang_m2b_p2/nanoda/target/release/nanoda_bin` | `nanoda_lib v0.4.33` @ `7aa17cf6d5aca6a298db935f5a317076db2d1e25` | `62496b42da27c19b6e107f28d078874a10cc262950d25cac1db8b231c2656f60` |
| Retained `.omev2` slabs | `/tmp/yang_m2b_p2/exports/` | `SU3ShiftBudget_roots`, `SU3LargeFieldPeierls_dbg`, `SU3SharpClusteringGap_dbg`, `SU3BlockingAndContinuumBridge` | See Merkle roots below |
| Raw results ledgers | `/tmp/yang_m2b_p2/results{,_p2}.tsv` | `20` unique modules (`21` runs) | Spark `/tmp/yang_m2b_p2/logs/*` |

## 3. Root-Scoped M2B Phase 2 Results (`20 / 20` PASS, `21` Runs)

Every row used `lean4export-v4320 <Mod> -- <Root(s)>`, `nanoda_bin` (`permitted_axioms: ["propext","Classical.choice","Quot.sound"]`, `unpermitted_axiom_hard_error: true`, `nat_extension: true`, `string_extension: true`), `evidentia_l4e_ingest --inventory`, zero-Lean `env PATH=/usr/bin:/bin evidentia_kernel_v2 --verify-v2`, and a 1-byte tamper at offset `200` (`dd ... \377`). Rows marked `*` were verified on `ev_fix_bin` (`ee629abe...`); earlier `PASS` rows ran on `aab901f7...` (`SU3ShiftBudget` also re-verified on `ev_fix_bin` inside the 49-check suite).

| Module | Tier | Roots | Decls | Exprs | `nanoda_bin` (rc / s / MB) | `ingest` (rc / s / MB) | `axiom_mask` | `kernel_v2` Zero-Lean (rc / s / MB) | Tamper rc | `slab_merkle_root` |
|---|---|---:|---:|---:|---|---|---|---|---:|---|
| `SU3ShiftBudget` `*` | `MATHLIB` | 4 | 7,005 | 468,698 | `0` / `0.44` / `46.4` | `0` / `0.97` / `43.4` | `0x7` | **`0`** / `2.77` / `86.1` | `74` | `e6bd758030d505184270d927df5b3422d2b073417593c08e3a49615f4a554e49` |
| `SU3CenteredTilt` | `MATHLIB` | 3 | 26,834 | 2,181,237 | `0` / `3.10` / `158.5` | `0` / `4.65` / `206.7` | `0x7` | **`0`** / `21.81` / `270.6` | `74` | `dfee76702a5587c3bdf078188ec67716bd2e2c60edc19b4a7c8f9cd7bfeef7d9` |
| `PlaquetteKernelCycle` | `MATHLIB` | 1 | 34,172 | 3,079,553 | `0` / `3.73` / `204.3` | `0` / `6.45` / `280.9` | `0x7` | **`0`** / `21.01` / `360.2` | `74` | `a4cc6c419cc01696796344388a041eb49bab059813432ac99d63eed12813e116` |
| `PlaquettePositiveKernel` | `MATHLIB` | 1 | 37,007 | 3,443,560 | `0` / `3.90` / `219.3` | `0` / `6.92` / `311.3` | `0x7` | **`0`** / `35.61` / `396.6` | `74` | `7a2379de4e2bb8e439dd1c569fd1f583bef57ba423a1bf16758824c6a1c3c3bb` |
| `SU3FoldedRate` `*` | `MATHLIB` | 1 | 7,349 | 485,124 | `0` / `0.57` / `47.5` | `0` / `1.02` / `45.0` | `0x7` | **`0`** / `3.20` / `87.1` | `74` | `8fe89ac1ad2033e1e42252ee93334e586a11c6b4d6c8ee40759a80290c781108` |
| `SU3DirectPoly` `*` | `MATHLIB` | 1 | 6,971 | 453,305 | `0` / `0.52` / `42.2` | `0` / `0.96` / `42.0` | `0x7` | **`0`** / `2.61` / `83.7` | `74` | `4d9a6213789bbf58dca144221f8a4e9d710d791e0b7c056c75eac07d68c015b5` |
| `SU3ShiftScalar` `*` | `MATHLIB` | 1 | 6,929 | 457,749 | `0` / `0.52` / `41.7` | `0` / `0.97` / `42.5` | `0x7` | **`0`** / `2.93` / `84.8` | `74` | `7677f3d6582c10f4e8e7f1b3e7e2a6901fc2c027cb1ebcfa3ff4ecc521704287` |
| `SU3TemporalProfile` `*` | `MATHLIB` | 1 | 7,533 | 494,231 | `0` / `0.51` / `49.0` | `0` / `1.03` / `45.6` | `0x7` | **`0`** / `2.07` / `88.4` | `74` | `d0fc7e6d4b6a6501a9cc6814e9d5d55c491f4f5193c7851a8f18eb992f98b8a9` |
| `SU3AdjacentRate` `*` | `MATHLIB` | 1 | 6,116 | 378,736 | `0` / `0.38` / `34.4` | `0` / `0.79` / `35.6` | `0x7` | **`0`** / `1.47` / `75.5` | `74` | `19ee52d8b3165a702028cdc48bebae8ed3a742a7477486a1b0b2b64af0aa5fcd` |
| `SU3WindowAmbiguity` `*` | `MATHLIB` | 1 | 7,240 | 486,838 | `0` / `0.58` / `47.3` | `0` / `1.04` / `45.2` | `0x7` | **`0`** / `3.79` / `89.2` | `74` | `bdbef8831b95b29fa82c6dadba165407a7779622725c247a33d64e2a1141eb8a` |
| `SU3PairAngle` `*` | `MATHLIB` | 1 | 14,352 | 983,604 | `0` / `1.09` / `79.3` | `0` / `2.12` / `90.6` | `0x7` | **`0`** / `7.64` / `145.5` | `74` | `2c834d93e0df086610b1d01e3f5c192222e823f07497951840cd4953223cf965` |
| `SU3MakeenkoMigdalM3Certs` `*` | `MATHLIB` | 1 | 1,499 | 69,406 | `0` / `0.91` / `540.4` | `0` / `0.16` / `7.0` | `0x7` | **`0`** / `2.70` / `107.2` | `74` | `3ffe8cbe9a6acf68d91a7cd205b8f8f0f757fc0aac80af71cecd481899db5406` |
| `OpenAiYmBridge` | `YM_CORE` | 15 | 47,561 | 5,184,365 | `0` / `10.63` / `366.7` | `0` / `~11` / `474.2` | `0x7` | **`0`** / `51.66` / `579.2` | `74` | `f70445ffdb3a922dea96a0320a04b97ecb97b76b9c37e0895b6fa6d4b1834239` |
| `SU3BalabanBlockStep` (4-root) | `YM_CORE` | 4 | 46,465 | 5,132,717 | `0` / `10.20` / `362.1` | `0` / `10.98` / `469.1` | `0x7` | **`0`** / `55.28` / `646.1` | `74` | `8a729a427617e20c4658fb04d0060504b964bfc72076559af8783589d2c2618d` |
| `SU3BalabanBlockStep` (1-root) | `YM_CORE` | 1 | 13,519 | 946,278 | `0` / `0.92` / `80.7` | `0` / `1.94` / `87.3` | `0x7` | **`0`** / `5.25` / `139.4` | `74` | `968e239a9c609741a7f791258949fd3443ccaff9d7ded1d92778b71a8b515a12` |
| `SU3HaarWeingarten` | `YM_CORE` | 1 | 39,720 | 4,344,114 | `0` / `7.87` / `313.9` | `0` / `9.42` / `402.8` | `0x7` | **`0`** / `58.72` / `568.2` | `74` | `fa0c8ab283f70ed94543d57a7d670ceb8b90b70fbef41d56dd739d04d804a9d0` |
| `SU3PlaquetteHilbert` | `YM_CORE` | 1 | 51,034 | 5,860,638 | `0` / `9.41` / `394.4` | `0` / `11.82` / `528.1` | `0x7` | **`0`** / `63.01` / `716.9` | `74` | `6b8c8491b5be9250584fc3f66be17e34e4281b866da40c3cce65ab478fcd621a` |
| `SU3TemporalGaugeGap` | `YM_CORE` | 1 | 60,166 | 8,015,977 | `0` / `14.29` / `598.6` | `0` / `16.33` / `701.6` | `0x7` | **`0`** / `70.88` / `923.7` | `74` | `71594fb2ee9a13eb5ef8fc4df6ea0d830daf5474d533dc2f3cd5254cabf279fa` |
| `SU3BlockingAndContinuumBridge` | `YM_CORE` | 1 | 53,528 | 6,501,558 | `0` / `10.86` / `417.0` | `0` / `13.18` / `580.6` | `0x7` | **`0`** / `64.95` / `799.9` | `74` | `af360a63bc30bcddc99e12626ddfbeec088985c0e0ea16f9e2012c59bf6f401a` |
| `SU3LargeFieldPeierls` `*` | `YM_CORE` | 1 | 49,016 | 5,613,212 | `0` / `8.88` / `368.3` | `0` / `11.52` / `507.7` | `0x7` | **`0`** / `60.63` / `695.0` | `74` | `6b5e23c0c1f740bfddf950bf8a125589c71b0d256ba4a301b1e2ed2c230721f8` |
| `SU3SharpClusteringGap` `*` | `YM_CORE` | 1 | 60,559 | 8,077,482 | `0` / `15.04` / `591.0` | `0` / `16.49` / `706.7` | `0x7` | **`0`** / `68.11` / `921.4` | `74` | `eda07d047d66e36b0ad16601d882b757f25ad875dd76764e6c1375a10580bf7a` |

Note on exported theorem roots for the 8 added `MATHLIB` modules:
- `SU3FoldedRate`: `YangMills.Folded.Model.propagate`
- `SU3DirectPoly`: `YangMills.Direct.band_sound`
- `SU3ShiftScalar`: `YangMills.FaceShift.right_test`
- `SU3TemporalProfile`: `YangMills.TemporalProfile.profile_super`
- `SU3AdjacentRate`: `YangMills.AdjacentRate.cancel_top`
- `SU3WindowAmbiguity`: `YangMills.WindowAmbiguity.archive_both_fit`
- `SU3PairAngle`: `YangMills.PairAngle.product`
- `SU3MakeenkoMigdalM3Certs`: `YangMills.SU3MakeenkoMigdal.M3Dual.infvol_gap_b118`

## 4. Unscoped Exports, Timeouts, and Honest `NOT_RUN` Targets

| Target | Tier | Transitive `yang` Mods | Status | Root Cause / Exact Detail |
|---|---|---:|---|---|
| `SU3ShiftBudget` (unscoped full module) | `MATHLIB` | 1 | `FAIL` (`nanoda=101`, `kv2=76`) | `771 MB` NDJSON (`189,021` decls, `axiom=7`). `nanoda_bin` rejected `Lean.reduceNat` (`Lean.trustCompiler`); root-scoped export (`4` theorems) passed cleanly. |
| `OpenAiYmBridge` (unscoped full module) | `YM_CORE` | 1 | `TIMEOUT` (`exp_rc=124`) | Exceeded `timeout 120s` without root list; root-scoped export (`15` theorems) passed cleanly. |
| `SU3WidenedTemporalGap` | `YM_CORE` | 20 | `NOT_RUN` (`build_rc=124`) | `4,295` lines; exceeded single `timeout 120s` `lake build` window. |
| `SU3BlockDSW1Gap` | `YM_CORE` | 24 | `NOT_RUN` (`build_rc=124`) | `19/24` transitive deps built; `5` unbuilt (`SU3WidenedTemporalGap`, `SU3PolymerOrW1Gap`, `SU3CasimirW1TightGap`, `SU3StapleRatio`, `SU3BlockDSW1Gap`). |
| `SU3BalabanBlockedMeasureLink` & UV chain | `YM_CORE` | 31..49 | `NOT_RUN` (`build_rc=124`) | `timeout 120s` in `lake build`. |
| `SU3OrbitFortySix` / `SU3ScorePhysical` | `YM_CORE` | 645 / 747 | `NOT_RUN` (`build_rc=124`) | Large transitive `yang` closures exceed single `timeout 120s` build window. |
| Remaining `MATHLIB` / `YM_CORE` proofs | `MATHLIB` / `YM_CORE` | 1..747+ | `NOT_RUN` | `64 / 76` `MATHLIB` and `1,224 / 1,232` `YM_CORE` remain unrun in this pass. |

## 5. Reproducible Verification Commands (Spark)

```sh
# 1. Confirm ~/workspace/yang stayed strictly read-only at pinned commit
git -C ~/workspace/yang status -sb && git -C ~/workspace/yang rev-parse HEAD

# 2. Replay fixed SU3LargeFieldPeierls (49,016 decls) & SU3SharpClusteringGap (60,559 decls) zero-Lean + tamper rc=74
env PATH=/usr/bin:/bin /tmp/yang_m2b_p2/ev_fix_bin --verify-v2 /tmp/yang_m2b_p2/exports/SU3LargeFieldPeierls_dbg.omev2
env PATH=/usr/bin:/bin /tmp/yang_m2b_p2/ev_fix_bin --verify-v2 /tmp/yang_m2b_p2/exports/SU3SharpClusteringGap_dbg.omev2
cp /tmp/yang_m2b_p2/exports/SU3LargeFieldPeierls_dbg.omev2 /tmp/yang_m2b_p2/chk_t.omev2
printf '\377' | dd of=/tmp/yang_m2b_p2/chk_t.omev2 bs=1 seek=200 count=1 conv=notrunc status=none
env PATH=/usr/bin:/bin /tmp/yang_m2b_p2/ev_fix_bin --verify-v2 /tmp/yang_m2b_p2/chk_t.omev2   # expect rc=74
rm -f /tmp/yang_m2b_p2/chk_t.omev2

# 3. Inspect raw TSVs and logs
cat /tmp/yang_m2b_p2/results.tsv
cat /tmp/yang_m2b_p2/results_p2.tsv
```
