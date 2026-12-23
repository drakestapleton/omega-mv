# Yang M2B Full Corpus Reconciliation

## What This Unlocks

This reconciliation gives Wave 2 Milestone M2B a complete, zero-ambiguity inventory of every Lean 4 file and Lake target in `/home/drakestapleton/workspace/yang` at pinned commit `c03e96c498d9acd92cfc845d9adcd01ada5d8c3b`. Every discrepancy between disk (`1,337` proof files plus `7` replay scripts) and `lakefile.toml` (`1,288` `[[lean_lib]]` entries) is accounted for to the exact integer (`1,347` total manifest rows), every transitive import tier is partitioned cleanly (`10` `PURE_CORE`, `22` `LOCAL_PURE`, `78` `MATHLIB`, `1,234` `YM_CORE`, `3` `ORPHAN_NO_FILE`), and comment-aware static auditing confirms `0` code-level `sorry`, `admit`, `native_decide`, or `axiom` declarations across all `1,344` `.lean` files.

## Pinned Target Snapshot

| Field | Pinned Value |
|---|---|
| Repository | `/home/drakestapleton/workspace/yang` (read-only audit) |
| Branch | `staging/yang-partition-bf09847` |
| Commit SHA | `c03e96c498d9acd92cfc845d9adcd01ada5d8c3b` |
| Lean Toolchain | `leanprover/lean4:v4.32.0` |
| `mathlib` Revision | `81a5d257c8e410db227a6665ed08f64fea08e997` |
| `ym_core` Revision | `3456e5e75cf8d4cd558955a5c7638fba2d68f464` |
| Manifest Path | `data/yang/yang_c03e96c_manifest.tsv` |
| Manifest SHA-256 | `a3edb5581c3254e91fef6d00b68e910e7e5e8e6cc3076ce0f9654a096ff1a836` |

## Exact Numerator / Denominator Reconciliation

| Category | Count | Denominator / Basis | Notes |
|---|---:|---|---|
| Total manifest rows | `1,347` | `1,347 / 1,347` | `1,337` `proofs/*.lean` + `7` `scripts/Replay*.lean` + `3` orphan `lakefile.toml` libs |
| On-disk `.lean` files (excluding `.lake/`) | `1,344` | `1,344 / 1,344` | `1,337` in `proofs/` + `7` in `scripts/`; `0` elsewhere |
| `proofs/*.lean` files | `1,337` | `1,337 / 1,337` | `1,285` matched in `lakefile.toml` + `52` absent from `lakefile.toml` |
| `scripts/Replay*.lean` files | `7` | `7 / 7` | `3` executed by `verify.sh` + `4` unwired replay scripts |
| `lakefile.toml` `[[lean_lib]]` entries | `1,288` | `1,288 / 1,288` | All `1,288` declare `srcDir = "proofs"`; `1,285` file-backed + `3` orphan entries |
| `lakefile.toml` `[[lean_exe]]` entries | `0` | `0 / 0` | No executable targets in `lakefile.toml` |
| `lakefile.toml` `defaultTargets` | `95` | `95 / 1,288` | All `95` are file-backed `[[lean_lib]]` entries (`0` orphan, `0` missing) |
| Matched `proofs/*.lean` in `lakefile.toml` | `1,285` | `1,285 / 1,337` proofs (`1,285 / 1,288` libs) | `95` `LAKE_DEFAULT_TARGET` + `1,190` `LAKE_LIB` |
| Unmatched `proofs/*.lean` absent from `lakefile.toml` | `52` | `52 / 1,337` proofs | `0` of the `1,285` Lake libs import any of these `52` files (`cross_count = 0`) |
| Orphan `lakefile.toml` libs without `proofs/<Name>.lean` | `3` | `3 / 1,288` libs | `SU3JointWitness`, `SU3PencilBound`, `SU3ProjectionControls` |
| `PURE_CORE` tier (zero imports) | `10` | `10 / 1,344` `.lean` files | `10` proofs, `0` scripts |
| `LOCAL_PURE` tier (transitively Mathlib/ym_core-free) | `22` | `22 / 1,344` `.lean` files | `19` proofs + `3` scripts; Lean 4 core/`Std` + local pure imports only |
| `MATHLIB` tier (transitively imports `Mathlib`, no `ym_core`) | `78` | `78 / 1,344` `.lean` files | `76` proofs + `2` scripts |
| `YM_CORE` tier (transitively imports `ym_core` / `OpenAiYmBridge`) | `1,234` | `1,234 / 1,344` `.lean` files | `1,232` proofs + `2` scripts |
| `ORPHAN_NO_FILE` tier | `3` | `3 / 1,347` manifest rows | Missing `.lean` files for the `3` stale `lakefile.toml` stanzas |
| Code-level `sorry` / `admit` hits | `0` | `0 / 1,344` `.lean` files | Comment/string-aware scan (`54` raw text hits are strictly in comments/docstrings) |
| Code-level `native_decide` hits | `0` | `0 / 1,344` `.lean` files | Comment/string-aware scan (`0` code hits) |
| Code-level `axiom` declarations | `0` | `0 / 1,344` `.lean` files | Comment/string-aware scan (`2` raw grep hits: `1` Lean comment + `1` shell script) |

## Transitive Import Tier Definitions

External import roots observed across all `1,344` `.lean` files are strictly:
- `Std` (`3` direct imports: `SU3ChannelGrid`, `SU3ScoreSearch`, `SU3VolumeInteger`) -> Lean 4 standard library bundled with `leanprover/lean4:v4.32.0`, zero Mathlib, zero `ym_core`.
- `Mathlib` (`139` direct imports) -> pinned Mathlib `81a5d257c8e410db227a6665ed08f64fea08e997`.
- `ChallengeSpec` (`1` direct import: `OpenAiYmBridge`) and `PublicWilson` (`2` direct imports: `FundamentalSU2`, `FundamentalSU3`) -> supplied by `ym_core` @ `3456e5e75cf8d4cd558955a5c7638fba2d68f464`.

Tier classification over the transitive closure of local imports:
1. `PURE_CORE` (`10` modules): zero `import` statements.
2. `LOCAL_PURE` (`22` modules = `19` proofs + `3` scripts): at least one `import`, transitively depends only on Lean 4 core / `Std` and local `PURE_CORE` / `LOCAL_PURE` modules (zero `Mathlib`, zero `ym_core`).
3. `MATHLIB` (`78` modules = `76` proofs + `2` scripts): transitively imports `Mathlib` and does not transitively import `ym_core` / `OpenAiYmBridge`.
4. `YM_CORE` (`1,234` modules = `1,232` proofs + `2` scripts): transitively imports `ChallengeSpec`, `PublicWilson`, `PublicTheory`, or `OpenAiYmBridge`.
5. `ORPHAN_NO_FILE` (`3` manifest rows): `lakefile.toml` `[[lean_lib]]` entries with no `.lean` file on disk.

## Comment-Aware Proof Hygiene Audit (`sorry`, `admit`, `native_decide`, `axiom`)

A comment-aware and string-literal-aware POSIX `awk` parser (tracking line comments `--`, arbitrarily nested block comments and docstrings `/- ... -/`, and double-quoted string literals with `\"` escapes) scanned all `1,337` `proofs/*.lean` and `7` `scripts/Replay*.lean` files:
- `sorry` / `admit` in code: `0 / 1,344`
- `native_decide` in code: `0 / 1,344`
- `axiom` declarations in code: `0 / 1,344`
- Raw unparsed grep comparison: `54` raw occurrences of `sorry`/`admit`/`native_decide` across `proofs/` and `scripts/` are all inside `--` comments or `/- ... -/` docstrings (such as axiom-hygiene headers stating `0 sorry`, `0 native_decide`, and English prose using the verb `admit`). The `2` raw occurrences of `axiom ` are `1` comment in `proofs/SU3OperatorGapBridge.lean:4380` and `1` shell echo string in `scripts/refinery_24x7.sh:57`.

## Complete List of `PURE_CORE` Modules (`10` Proofs)

All `10` `PURE_CORE` modules have zero imports (`direct_imports = NONE`) and are kernel-verified with `-DwarningAsError=true` in `verify.sh` lines 71-81:

| # | Module | File Path | `in_lakefile` | `in_default_targets` | `verify.sh` |
|---:|---|---|---:|---:|---|
| 1 | `RefinerySeal` | `proofs/RefinerySeal.lean` | `1` | `0` | yes |
| 2 | `SU3FoldedGrid` | `proofs/SU3FoldedGrid.lean` | `1` | `1` | yes |
| 3 | `SU3IRGapPlaq4V4Law` | `proofs/SU3IRGapPlaq4V4Law.lean` | `1` | `1` | yes |
| 4 | `SU3PairGrid` | `proofs/SU3PairGrid.lean` | `1` | `0` | yes |
| 5 | `SU3PartitionGrid` | `proofs/SU3PartitionGrid.lean` | `1` | `1` | yes |
| 6 | `SU3SlabGrid` | `proofs/SU3SlabGrid.lean` | `1` | `0` | yes |
| 7 | `SU3UVFloorWave4Law` | `proofs/SU3UVFloorWave4Law.lean` | `1` | `1` | yes |
| 8 | `SU3Wave10CanyonCompanion` | `proofs/SU3Wave10CanyonCompanion.lean` | `0` | `0` | yes |
| 9 | `SU3WindowGrid` | `proofs/SU3WindowGrid.lean` | `1` | `1` | yes |
| 10 | `UfbiMassGap` | `proofs/UfbiMassGap.lean` | `1` | `0` | yes |

## Complete List of `LOCAL_PURE` Modules (`22` Total: `19` Proofs + `3` Replay Scripts)

The `19` `LOCAL_PURE` proof modules plus the `10` `PURE_CORE` proof modules form the exact `29`-module standalone zero-Mathlib proof set verified in `verify.sh` lines 71-81. The `3` `LOCAL_PURE` replay scripts form the exact `3`-script replay suite executed in `verify.sh` lines 97-101.

### `LOCAL_PURE` Proofs (`19`)

| # | Module | File Path | `in_lakefile` | `in_default_targets` | Direct Imports |
|---:|---|---|---:|---:|---|
| 1 | `SU3ChannelCheck` | `proofs/SU3ChannelCheck.lean` | `1` | `0` | `SU3ChannelMatched,SU3ChannelPath,SU3ChannelTest` |
| 2 | `SU3ChannelDataMatched` | `proofs/SU3ChannelDataMatched.lean` | `1` | `0` | `SU3ChannelGrid` |
| 3 | `SU3ChannelDataPath` | `proofs/SU3ChannelDataPath.lean` | `1` | `0` | `SU3ChannelGrid` |
| 4 | `SU3ChannelDataTest` | `proofs/SU3ChannelDataTest.lean` | `1` | `0` | `SU3ChannelGrid` |
| 5 | `SU3ChannelGrid` | `proofs/SU3ChannelGrid.lean` | `1` | `0` | `Std` |
| 6 | `SU3ChannelMatched` | `proofs/SU3ChannelMatched.lean` | `1` | `0` | `SU3ChannelDataMatched` |
| 7 | `SU3ChannelPath` | `proofs/SU3ChannelPath.lean` | `1` | `0` | `SU3ChannelDataPath` |
| 8 | `SU3ChannelTest` | `proofs/SU3ChannelTest.lean` | `1` | `0` | `SU3ChannelDataTest` |
| 9 | `SU3CoupledArithmetic` | `proofs/SU3CoupledArithmetic.lean` | `1` | `0` | `SU3SlabGrid` |
| 10 | `SU3JointMatched` | `proofs/SU3JointMatched.lean` | `1` | `0` | `SU3ChannelDataMatched,SU3JointTable` |
| 11 | `SU3JointPath` | `proofs/SU3JointPath.lean` | `1` | `0` | `SU3ChannelDataPath,SU3JointTable` |
| 12 | `SU3JointSwap` | `proofs/SU3JointSwap.lean` | `1` | `0` | `SU3JointTable` |
| 13 | `SU3JointTable` | `proofs/SU3JointTable.lean` | `1` | `0` | `SU3JointTest` |
| 14 | `SU3JointTest` | `proofs/SU3JointTest.lean` | `1` | `0` | `SU3ChannelGrid` |
| 15 | `SU3JointTest2` | `proofs/SU3JointTest2.lean` | `1` | `0` | `SU3ChannelDataTest,SU3JointTable` |
| 16 | `SU3ScoreSearch` | `proofs/SU3ScoreSearch.lean` | `1` | `0` | `Std` |
| 17 | `SU3ThermalGrid` | `proofs/SU3ThermalGrid.lean` | `1` | `0` | `SU3ChannelDataMatched,SU3ChannelDataPath,SU3ChannelDataTest` |
| 18 | `SU3VolumeInteger` | `proofs/SU3VolumeInteger.lean` | `1` | `0` | `Std` |
| 19 | `SU3VolumeRows` | `proofs/SU3VolumeRows.lean` | `1` | `0` | `SU3VolumeInteger` |

### `LOCAL_PURE` Replay Scripts (`3`)

| # | Module | File Path | Direct Imports | Disposition |
|---:|---|---|---|---|
| 20 | `ReplayChannels` | `scripts/ReplayChannels.lean` | `SU3ChannelCheck,SU3ThermalGrid` | `REPLAY_SCRIPT_VERIFY_SH` |
| 21 | `ReplayScore` | `scripts/ReplayScore.lean` | `SU3ScoreSearch` | `REPLAY_SCRIPT_VERIFY_SH` |
| 22 | `ReplayVolume` | `scripts/ReplayVolume.lean` | `SU3VolumeRows` | `REPLAY_SCRIPT_VERIFY_SH` |

## Complete List of All `7` `scripts/Replay*.lean` Files

| Module | File Path | Import Tier | Disposition | Direct Imports |
|---|---|---|---|---|
| `ReplayChannels` | `scripts/ReplayChannels.lean` | `LOCAL_PURE` | `REPLAY_SCRIPT_VERIFY_SH` | `SU3ChannelCheck,SU3ThermalGrid` |
| `ReplayDyadicTrig` | `scripts/ReplayDyadicTrig.lean` | `MATHLIB` | `REPLAY_SCRIPT_UNWIRED` | `DyadicTrig` |
| `ReplayDyadicW2` | `scripts/ReplayDyadicW2.lean` | `YM_CORE` | `REPLAY_SCRIPT_UNWIRED` | `DyadicEnergyReplay` |
| `ReplayScore` | `scripts/ReplayScore.lean` | `LOCAL_PURE` | `REPLAY_SCRIPT_VERIFY_SH` | `SU3ScoreSearch` |
| `ReplayShift` | `scripts/ReplayShift.lean` | `MATHLIB` | `REPLAY_SCRIPT_UNWIRED` | `SU3ShiftSearch` |
| `ReplaySupport` | `scripts/ReplaySupport.lean` | `YM_CORE` | `REPLAY_SCRIPT_UNWIRED` | `SU3SupportFamily,SU3SupportProbes,SU3SupportWilson` |
| `ReplayVolume` | `scripts/ReplayVolume.lean` | `LOCAL_PURE` | `REPLAY_SCRIPT_VERIFY_SH` | `SU3VolumeRows` |

## Complete Audit of the `3` Orphan `lakefile.toml` Targets

All `3` entries appear strictly as `[[lean_lib]]` stanzas in `lakefile.toml` with `srcDir = "proofs"`, have no matching `proofs/<Name>.lean` file on disk (nor in `git log`), are not listed in `defaultTargets`, and have `0` references anywhere else in the repository (`proofs/`, `scripts/`, `verify.sh`, `README.md`, `src/`, `evidence/`).

| Module | `lakefile.toml` Line | Introducing Commit | `in_default_targets` | External Refs | Disposition |
|---|---:|---|---:|---:|---|
| `SU3JointWitness` | `3296` | `1d922e8` | `0` | `0` | `ORPHAN_LAKEFILE_STALE_ENTRY` |
| `SU3PencilBound` | `1744` | `bf09847` | `0` | `0` | `ORPHAN_LAKEFILE_STALE_ENTRY` |
| `SU3ProjectionControls` | `2640` | `49baeba` | `0` | `0` | `ORPHAN_LAKEFILE_STALE_ENTRY` |

## Complete List of All `52` Unmatched `proofs/*.lean` Files

Zero of the `1,285` file-backed `lakefile.toml` targets import any of these `52` files (`cross_count = 0`). Evidence-based partition:
- `UNLISTED_VERIFY_SH_PURE` (`1`): `SU3Wave10CanyonCompanion` (`PURE_CORE`, actively compiled and checked by `verify.sh:72`, documented in `README.md`).
- `UNLISTED_MATHLIB_LEAF_IN_README` (`1`): `SU3Wave10CanyonClosure` (`MATHLIB`, standalone leaf documented in `README.md`).
- `UNLISTED_REPLAY_SCRIPT_DEP` (`5`): `DyadicEnergyReplay`, `DyadicExp`, `DyadicPartition`, `DyadicPolarFlux`, `DyadicTrig` (`3` `MATHLIB`, `2` `YM_CORE`, imported by `scripts/ReplayDyadicTrig.lean` and `scripts/ReplayDyadicW2.lean`).
- `UNLISTED_SU2_WILSON_FAMILY` (`45`): `FundamentalSU2`, `OneLinkTransport` (also imported by `DyadicPolarFlux`), `PeriodicWilson`, `PeriodicWilsonDS`, `StarMayer`, and `40` `Wilson*` modules (all `YM_CORE`, forming a self-contained earlier SU(2) / Wilson transport and replica-cluster proof family disjoint from the `1,285` Lake libs).

| Module | Import Tier | Disposition | Direct Imports |
|---|---|---|---|
| `DyadicEnergyReplay` | `YM_CORE` | `UNLISTED_REPLAY_SCRIPT_DEP` | `DyadicPolarFlux,Mathlib.Algebra.BigOperators.Intervals` |
| `DyadicExp` | `MATHLIB` | `UNLISTED_REPLAY_SCRIPT_DEP` | `Mathlib.Analysis.SpecialFunctions.Exp,Mathlib.Tactic` |
| `DyadicPartition` | `MATHLIB` | `UNLISTED_REPLAY_SCRIPT_DEP` | `DyadicExp,DyadicTrig,Mathlib.MeasureTheory.Integral.IntervalIntegral.Basic,Mathlib.Tactic` |
| `DyadicPolarFlux` | `YM_CORE` | `UNLISTED_REPLAY_SCRIPT_DEP` | `DyadicPartition,Mathlib.Analysis.SpecialFunctions.Trigonometric.Bounds,OneLinkTransport` |
| `DyadicTrig` | `MATHLIB` | `UNLISTED_REPLAY_SCRIPT_DEP` | `Mathlib.Analysis.Real.Pi.Bounds,Mathlib.Analysis.SpecialFunctions.Trigonometric.Basic,Mathlib.Data.Nat.Sqrt` |
| `FundamentalSU2` | `YM_CORE` | `UNLISTED_SU2_WILSON_FAMILY` | `Mathlib.Analysis.Calculus.Deriv.Star,Mathlib.Analysis.SpecialFunctions.Exponential,PublicWilson` |
| `OneLinkTransport` | `YM_CORE` | `UNLISTED_SU2_WILSON_FAMILY` | `Mathlib.Analysis.Calculus.LHopital,Mathlib.Analysis.Complex.ExponentialBounds,Mathlib.Analysis.SpecialFunctions.Integrals.Basic,Mathlib.Analysis.SpecialFunctions.Trigonometric.Deriv,Mathlib.Analysis.SpecialFunctions.Trigonometric.DerivHyp,Mathlib.MeasureTheory.Integral.IntervalIntegral.FundThmCalculus,PhaseFourBridge` |
| `PeriodicWilson` | `YM_CORE` | `UNLISTED_SU2_WILSON_FAMILY` | `FundamentalSU2,OneLinkTransport` |
| `PeriodicWilsonDS` | `YM_CORE` | `UNLISTED_SU2_WILSON_FAMILY` | `WilsonCartesianTransport` |
| `SU3Wave10CanyonClosure` | `MATHLIB` | `UNLISTED_MATHLIB_LEAF_IN_README` | `Mathlib.Algebra.BigOperators.Group.Finset.Basic,Mathlib.Analysis.Real.Sqrt,Mathlib.Basic.Complex.Basic,Mathlib.Data.Finset.Basic,Mathlib.Data.Finset.Powerset,Mathlib.Tactic` |
| `SU3Wave10CanyonCompanion` | `PURE_CORE` | `UNLISTED_VERIFY_SH_PURE` | `NONE` |
| `StarMayer` | `YM_CORE` | `UNLISTED_SU2_WILSON_FAMILY` | `Mathlib.Analysis.SpecialFunctions.Exp,Mathlib.MeasureTheory.Integral.Prod,Mathlib.Tactic,WilsonPolymerBridge` |
| `WilsonAngle` | `YM_CORE` | `UNLISTED_SU2_WILSON_FAMILY` | `Mathlib.Analysis.Calculus.ParametricIntegral,Mathlib.Topology.ContinuousMap.Weierstrass,WilsonConditional` |
| `WilsonBlockedShells` | `YM_CORE` | `UNLISTED_SU2_WILSON_FAMILY` | `WilsonBlocking` |
| `WilsonBlocking` | `YM_CORE` | `UNLISTED_SU2_WILSON_FAMILY` | `WilsonPlaquetteClustering` |
| `WilsonCartesianTransport` | `YM_CORE` | `UNLISTED_SU2_WILSON_FAMILY` | `Mathlib.Analysis.SpecialFunctions.Trigonometric.Sinc,WilsonCouplingTriangle,WilsonFieldResponse` |
| `WilsonConditional` | `YM_CORE` | `UNLISTED_SU2_WILSON_FAMILY` | `Mathlib.Probability.Kernel.CompProdEqIff,Mathlib.Probability.Kernel.Disintegration.Unique,PeriodicWilson` |
| `WilsonCouplingTriangle` | `YM_CORE` | `UNLISTED_SU2_WILSON_FAMILY` | `WilsonPoleTransport` |
| `WilsonCyclicGap` | `YM_CORE` | `UNLISTED_SU2_WILSON_FAMILY` | `WilsonWordClustering` |
| `WilsonFieldResponse` | `YM_CORE` | `UNLISTED_SU2_WILSON_FAMILY` | `Mathlib.Analysis.Real.Pi.Bounds,Mathlib.Analysis.SpecialFunctions.Trigonometric.Bounds,WilsonPoleTransport` |
| `WilsonFiniteMinorization` | `YM_CORE` | `UNLISTED_SU2_WILSON_FAMILY` | `WilsonLoopDensity` |
| `WilsonHeatBathDynamics` | `YM_CORE` | `UNLISTED_SU2_WILSON_FAMILY` | `PeriodicWilsonDS` |
| `WilsonLinkTransport` | `YM_CORE` | `UNLISTED_SU2_WILSON_FAMILY` | `Mathlib.Geometry.Euclidean.Angle.Unoriented.TriangleInequality,Mathlib.Probability.Moments.Variance,WilsonRadialTransport` |
| `WilsonLocatedClustering` | `YM_CORE` | `UNLISTED_SU2_WILSON_FAMILY` | `WilsonBlocking,WilsonLoopDensity` |
| `WilsonLocatedLoops` | `YM_CORE` | `UNLISTED_SU2_WILSON_FAMILY` | `WilsonLoopConjugacy,WilsonPlaquetteVacuum` |
| `WilsonLoopConjugacy` | `YM_CORE` | `UNLISTED_SU2_WILSON_FAMILY` | `Mathlib.Analysis.Quaternion,WilsonPlaquetteTransfer` |
| `WilsonLoopDensity` | `YM_CORE` | `UNLISTED_SU2_WILSON_FAMILY` | `WilsonLocatedLoops` |
| `WilsonLoopRate` | `YM_CORE` | `UNLISTED_SU2_WILSON_FAMILY` | `WilsonLoopDensity` |
| `WilsonPlaquetteClustering` | `YM_CORE` | `UNLISTED_SU2_WILSON_FAMILY` | `WilsonSpatialClustering` |
| `WilsonPlaquetteHilbert` | `YM_CORE` | `UNLISTED_SU2_WILSON_FAMILY` | `WilsonPlaquettePositivity` |
| `WilsonPlaquetteHilbertTrace` | `YM_CORE` | `UNLISTED_SU2_WILSON_FAMILY` | `WilsonPlaquetteHilbert` |
| `WilsonPlaquettePositivity` | `YM_CORE` | `UNLISTED_SU2_WILSON_FAMILY` | `PlaquettePositiveKernel,WilsonPlaquetteTransfer` |
| `WilsonPlaquetteTransfer` | `YM_CORE` | `UNLISTED_SU2_WILSON_FAMILY` | `Mathlib.MeasureTheory.Integral.Pi,PeriodicWilson,PlaquetteKernelCycle,PlaquetteKernelTrace` |
| `WilsonPlaquetteVacuum` | `YM_CORE` | `UNLISTED_SU2_WILSON_FAMILY` | `WilsonPlaquetteHilbert` |
| `WilsonPoleTransport` | `YM_CORE` | `UNLISTED_SU2_WILSON_FAMILY` | `Mathlib.Analysis.Calculus.Deriv.Inverse,Mathlib.MeasureTheory.Integral.IntervalIntegral.Periodic,WilsonLinkTransport` |
| `WilsonRadialTransport` | `YM_CORE` | `UNLISTED_SU2_WILSON_FAMILY` | `Mathlib.Analysis.Calculus.ImplicitFunction.Bivariate,Mathlib.Analysis.Calculus.ParametricIntervalIntegral,Mathlib.MeasureTheory.Constructions.UnitInterval,WilsonAngle` |
| `WilsonReplicaColor` | `YM_CORE` | `UNLISTED_SU2_WILSON_FAMILY` | `WilsonReplicaEndpoint` |
| `WilsonReplicaEndpoint` | `YM_CORE` | `UNLISTED_SU2_WILSON_FAMILY` | `WilsonReplicaFrame,WilsonReplicaSlabs` |
| `WilsonReplicaExchange` | `YM_CORE` | `UNLISTED_SU2_WILSON_FAMILY` | `WilsonWordClustering` |
| `WilsonReplicaFrame` | `YM_CORE` | `UNLISTED_SU2_WILSON_FAMILY` | `WilsonReplicaShells` |
| `WilsonReplicaFreeShell` | `YM_CORE` | `UNLISTED_SU2_WILSON_FAMILY` | `WilsonReplicaFrame` |
| `WilsonReplicaHaar` | `YM_CORE` | `UNLISTED_SU2_WILSON_FAMILY` | `Mathlib.MeasureTheory.Integral.Prod,WilsonReplicaVertex` |
| `WilsonReplicaLoss` | `YM_CORE` | `UNLISTED_SU2_WILSON_FAMILY` | `WilsonReplicaSlabs` |
| `WilsonReplicaPathPacking` | `YM_CORE` | `UNLISTED_SU2_WILSON_FAMILY` | `WilsonReplicaFreeShell` |
| `WilsonReplicaShells` | `YM_CORE` | `UNLISTED_SU2_WILSON_FAMILY` | `WilsonReplicaExchange` |
| `WilsonReplicaSlabs` | `YM_CORE` | `UNLISTED_SU2_WILSON_FAMILY` | `WilsonReplicaFrame` |
| `WilsonReplicaUncross` | `YM_CORE` | `UNLISTED_SU2_WILSON_FAMILY` | `WilsonReplicaFreeShell` |
| `WilsonReplicaVertex` | `YM_CORE` | `UNLISTED_SU2_WILSON_FAMILY` | `WilsonReplicaSlabs` |
| `WilsonSpatialClustering` | `YM_CORE` | `UNLISTED_SU2_WILSON_FAMILY` | `WilsonHeatBathDynamics` |
| `WilsonWinding` | `YM_CORE` | `UNLISTED_SU2_WILSON_FAMILY` | `Mathlib.Analysis.Fourier.AddCircle,WilsonPlaquetteClustering` |
| `WilsonWordClustering` | `YM_CORE` | `UNLISTED_SU2_WILSON_FAMILY` | `WilsonBlocking` |
| `WilsonWordSpectrum` | `YM_CORE` | `UNLISTED_SU2_WILSON_FAMILY` | `Mathlib.MeasureTheory.Measure.LevyConvergence,WilsonCyclicGap` |

## Reproducible Verification Commands

```sh
# 1. Verify pinned commit and file counts in /home/drakestapleton/workspace/yang
git -C /home/drakestapleton/workspace/yang rev-parse HEAD
find /home/drakestapleton/workspace/yang/proofs -maxdepth 1 -name '*.lean' | wc -l
find /home/drakestapleton/workspace/yang/scripts -maxdepth 1 -name 'Replay*.lean' | wc -l
grep -c '^\[\[lean_lib\]\]' /home/drakestapleton/workspace/yang/lakefile.toml

# 2. Verify manifest row count, SHA-256, and zero code-level sorry/native_decide hits
wc -l /home/drakestapleton/workspace/omega-evidentia/data/yang/yang_c03e96c_manifest.tsv
sha256sum /home/drakestapleton/workspace/omega-evidentia/data/yang/yang_c03e96c_manifest.tsv
awk -F'\t' 'NR>1{t[$6]++;s+=$7;n+=$8} END{for(k in t) print k,t[k]; print "sorry",s,"natdec",n}' \
  /home/drakestapleton/workspace/omega-evidentia/data/yang/yang_c03e96c_manifest.tsv | sort
```
