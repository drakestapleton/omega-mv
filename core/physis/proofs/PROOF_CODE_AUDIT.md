# Omega Physis (M8) Evidentia OMEV02 Proof-to-Code Correspondence & Epistemic Audit

## What This Unlocks

`core/physis/proofs/physis_foundation.omev2` provides an axiom-free (`axiom_mask=0`), empty-base native `OMEV02` deductive certificate for the mathematical laws governing Omega Physis across physical units, orthogonal Witness conservation, interval enclosure, observer-directed elimination, discrete Control Barrier Function (CBF) safety, Pareto realization selection, and `OMGN01` capability lineage promotion. Pairing this deductive certificate with `core/physis/verification.om` and `core/physis/lineage.om` prevents silent unit confusion, hidden mechanical fighting, forged 64-bit `SEMANTIC_ID` shortcuts, or regressive capability promotions while keeping deductive claims strictly separated from empirical hardware or sensor assumptions.

## 1. Verified Artifact Identity & Independent Replay

| Artifact / Field | Verified Value |
|---|---|
| Source | `core/physis/proofs/physis_foundation.evp` |
| Slab binary | `core/physis/proofs/physis_foundation.omev2` |
| Profile | `1` (`PROFILE_LEAN4_CIC_CORE`) |
| Declarations | `126` (`50` verified `goal` theorems, `21` `Physis.*` domain theorems) |
| Imports | `0` (self-contained from empty environment) |
| Axiom mask | `0` (`declared_axioms=NONE`, verified under `--no-axioms`) |
| `slab_merkle_root` | `24fa5e6d95637118f9337d8a959724832b55acc9e9ffa435986bbc185669aa2b` |
| `payload_sha256` | `38807934863a9d332b62893f10220674668ba2d1bc864ff81447b274d79890df` |

### Exact Reproduction Commands (macOS ARM64 & Linux AArch64)

```sh
STORE=/Users/drakestapleton/workspace/omega-evidentia/build/macos/evidentia_store
KERN=/Users/drakestapleton/workspace/omega-evidentia/build/macos/evidentia_kernel_v2
OUT=core/physis/proofs/physis_foundation.omev2

rm -f "$OUT"
timeout 60 "$STORE" author core/physis/proofs/physis_foundation.evp "$OUT"
timeout 60 "$KERN" --verify-v2 "$OUT" --no-axioms \
  --require-root 24fa5e6d95637118f9337d8a959724832b55acc9e9ffa435986bbc185669aa2b
```

### Mandatory Broken Negative Controls (All Deterministically Rejected)

| Broken Control Source | Falsified Physical / Safety Premise | Kernel Exit Code |
|---|---|---|
| `core/physis/proofs/physis_broken_dim.evp` | Asserts `KelvinAbs + KelvinAbs` (`AffineKind.point + AffineKind.point`) is dimensionally admissible (`Switch.on`) | `OMEV02_KERNEL_V2_REJECT rc=76` |
| `core/physis/proofs/physis_broken_elim.evp` | Asserts balanced active cancellation elimination is permitted when `OBS_SIGN_REQ = 177` (`NET\|REJECTION\|UNCERTAINTY\|BOUNDS`) is observed | `OMEV02_KERNEL_V2_REJECT rc=76` |
| `core/physis/proofs/physis_broken_cbf.evp` | Weakens discrete CBF invariance by dropping `h(x) = x_ceil - x - tau * dx >= 0` and claiming `x <= x_ceil -> x + dx <= x_ceil` | `OMEV02_KERNEL_V2_REJECT rc=76` |

---

## 2. Theorem-to-Function Correspondence Ledger (`21` Domain Theorems)

| # | Theorem Name (`Physis.*`) | Goal Type Digest (`evidentia_store goals`) | Executable `.om` Functions | Mathematical Statement & Code Role |
|---:|---|---|---|---|
| 1 | `Physis.Dim.cancelZeroRight` | `e420ff79779ec7a073dda3d395a28990b144626f647ae8e48c94679a3ab66cb4` | `phu_mul`, `phv_check_dim_mul` | Identity `cancelPos(p, 0) = p` on zero negative exponent |
| 2 | `Physis.Dim.cancelPreservesExponent` | `9381bfdbe96ef550ab72fbe77f05a3c340a7f678762d430af3032a395d04c3fd` | `phu_mul`, `phv_check_dim_mul` | Universal signed exponent conservation `cancelPos(p,n) + n = p + cancelNeg(p,n)` for all `p, n : Nat` |
| 3 | `Physis.Dim.wattTimesSecondEqJoule` | `21acea18573b7bd22445f6859465bf85744ddd98064ae93d32d983aa5ff377d9` | `phu_mul`, `phv_check_dim_mul` | Canonical 7-axis product `Watt (L^2 M^1 T^-3) * Second (T^1) = Joule (L^2 M^1 T^-2)` |
| 4 | `Physis.Dim.wattNeJoule` | `1718ac86dc9e3ad6377d7b7d0e58f2afcdde00eb81c5d32ee9c1d6546bf13fdf` | `phu_add`, `phv_check_dim_add` | Dimensional inequality `Watt != Joule` (`T^-3 != T^-2`), justifying `PHT_ERR_DIM = 71` refusal |
| 5 | `Physis.Dim.kelvinAbsAddRefused` | `02223ed3f31596c23b989c90c04eca480272a32c17470885cf35e4a1b9086e99` | `phu_add`, `phv_check_dim_add` | Affine point + point (`KelvinAbs + KelvinAbs`) and physical + valuation (`Joule + MicroUSD`) both evaluate to `Switch.off` (`PHT_ERR_DIM = 71`) |
| 6 | `Physis.Witness.orthogonalTotalDecomp` | `48070652a7121967e7a2b5759f5efa99abec1587a9da3b92be7bd5bbcc2a98a3` | `phw_add`, `phc_node_flux`, `phv_check_witness_decomp`, `wp_eval_witness` | Exact 8-channel conservation `W4.total(W4.passive + W4.active) = W4.total(W4.passive) + W4.total(W4.active)` |
| 7 | `Physis.Witness.netHomomorphism` | `25e7362da61af254a9b4301f605f047ddc8136431219fdf44a5fb65aac188fa0` | `phw_net`, `phw_add`, `phv_check_witness_decomp` | Signed net balance homomorphism across Witness addition `(p1+p2, n1+n2)` |
| 8 | `Physis.Witness.tensionDiag` | `a9d65f82c91fb6901b7d0cbcec03554e2d2d4e59accddeb45076360600ba1d6e` | `phw_tension`, `wp_eval_witness` | Exact diagonal identity `min(k, k) = k` for all `k : Nat` |
| 9 | `Physis.Witness.balancedActiveTensionPositive` | `7534c51e6419f355132b739103447d6261859682aef150e302bc843499431728` | `phw_tension`, `phv_check_witness_decomp`, `wp_eval_witness` | Balanced opposing active load `(k+1, k+1)` at `net = 0` has `tension = k+1 > 0`, distinguishing `45 W` compute + `45 W` cooling at `dT=0` from `0 W` idle |
| 10 | `Physis.Witness.envBalanceZeroActiveTension` | `a439e250dbeb83302245a4935a684768da2cf5cfdd6ffb9435aef4b38dcc8166` | `phw_tension`, `phc_node_flux`, `phv_check_witness_decomp` | Active supply `+q` balancing passive environmental loss `-q` has `total.tension = q` yet `active.tension = 0` (zero mechanical fighting) |
| 11 | `Physis.Interval.addEnclosure` | `0648650969e393650e2d0d14a9ae9dd4b3dadd81ddf82655f7aa569a56142221` | `phi_add`, `phv_check_interval_add` | `loA <= x <= hiA` and `loB <= y <= hiB` implies `loA + loB <= x + y <= hiA + hiB` |
| 12 | `Physis.Interval.intersectionSoundness` | `b22a081e09a47972d2a34d8a00adb40a83fc15e808194a16d98a3259d5068ae0` | `phi_intersect`, `phinv_solve_affine_1d`, `phv_check_interval_intersect` | Shared witness implies `loA <= hiB /\ loB <= hiA`; disjoint bounds `hiA < loB` have no common witness (`PHT_ERR_INFEAS = 73`) |
| 13 | `Physis.Obs.netElimSoundness` | `6f1b3f58f2635086f9a484a8676ff3606e86983850156c83281aa2a2564c0d7e` | `phw_signed_elim_guard`, `phe_elim_cancellation`, `phv_check_obs_elim`, `wp_try_memo_elim` | Under `ObserverMask == NET (1)`, removing balanced active cancellation `(p+k, n+k) -> (p, n)` is permitted and preserves exact signed net `(p+k) + n = p + (n+k)` |
| 14 | `Physis.Obs.signReqCode177` | `6e35c87178d794d174295491aa2a3e7217f1d0988ecf0a029ebfc527d436fa7d` | `phw_cert_positive_guarded`, `phv_check_obs_sign` | Canonical 8-bit encoding of `NET(1) \| REJECTION(16) \| UNCERTAINTY(32) \| BOUNDS(128)` equals `177` (`0xb1`) |
| 15 | `Physis.Obs.signGuardBlocksElimAllMasks` | `2074c1baf16d5724775a15766fd7755429c5d8ed88bf574de5653863c24f25d0` | `phw_cert_positive_guarded`, `phw_signed_elim_guard`, `phe_can_eliminate`, `phv_check_obs_elim` | Exhaustive 256-case proof over all 8-bit `ObserverMask` values that `signCertGuard && elimGuard == Switch.off` |
| 16 | `Physis.CBF.barrierInvariance` | `e9297d5b35d9ec37632cf1d211a4f7602229388bd9db81157ee57f154758689e` | `wc_barrier_h`, `phb_eval_upper`, `phv_check_cbf_step`, `wp_verify_cbf_agreement` | `h(x) = xCeil - x - tau * dx >= 0` with `tau >= 1` (`x + (tauPred+1)*dx <= xCeil`) guarantees `x + dx <= xCeil` |
| 17 | `Physis.CBF.rateBudgetGuaranteesSafeStep` | `17510331f457d39455384e395664ee88d040298352c75c961e6ad97b17a981aa` | `wc_raw_heat_budget`, `wc_cbf_filter`, `phb_max_rate_upper`, `wp_plan_step` | Rate bound `dx * (tau + 1) <= xCeil - x` (exact integer division `dx <= (xCeil - x)/(tau + 1)`) guarantees both `h(x) >= 0` and `x + dx <= xCeil` |
| 18 | `Physis.Pareto.irreflexive` | `c8aeb872dfff3e4fbf95789907a6a739133a101163cb1bb6cab3dfcf00415aef` | `pb_dominates`, `php_dominates`, `wp_realization_dominates` | No realization strictly Pareto-dominates itself on `(power, latency, error)` |
| 19 | `Physis.Pareto.transitive` | `1de99c1b2c66c3145b5b29cbaaa3ec712eaaa980b57fe2b6c3e2f3f60500afa6` | `pb_dominates`, `php_dominates`, `wp_realization_dominates` | Strict 3-objective Pareto dominance is transitive (`A dom B /\ B dom C -> A dom C`), preventing cyclic frontier pruning |
| 20 | `Physis.Lineage.chainedPromotionMonotone` | `b76adbe53ac1fbf0f9e681f38c6eb28da126e99aeb21820bc5b88ace44b159ad` | `phl_eval_promotion`, `phl_verify_chain` | Per-step protected benchmark floor `candLoss <= parentLoss` guarantees `genKLoss <= anchorLoss` across chained `OMGN01` promotions |
| 21 | `Physis.Lineage.strictRegressionBlocksPromotion` | `3491cb975535575dff36de73d1d45f164ead202ab41c21afc4a273eb2adc8054` | `phl_eval_promotion`, `phl_rollback_to_parent` | Strict regression `parentLoss < candLoss` falsifies `candLoss <= parentLoss`, forcing `PHT_ERR_REGRESS = 74` refusal and parent rollback |

---

## 3. Epistemic Boundary & Code-Correspondence Gap Ledger

In accordance with `PHT_EPI_*` tags (`1=PHYSICAL_LAW` through `8=HYPOTHESIS`) and `omega-evidentia/docs/NATIVE.md`, a verified deductive proof graph certifies ONLY its exact mathematical propositions. It does not and cannot prove empirical hardware behavior or unverified runtime preconditions. Every boundary between `physis_foundation.omev2` and executable `.om` code is recorded below:

| Epistemic Tag | Scope Layer | What `OMEV02` Certifies Deductively | What Executable `.om` Enforces at Runtime | Explicit Remaining Gap / Operational Boundary |
|---|---|---|---|---|
| `PHT_EPI_PHYSICAL_LAW (1)` | Dimensional & Conservation Algebra (`units.om`, `witness.om`) | Unbounded `Nat` exponent cancellation, `Watt * Second = Joule`, `Watt != Joule`, affine `KelvinAbs + KelvinAbs` invalidity, 8-channel `W4` passive/active decomposition | Fixed-width signed `i8`/`long` exponents, `ulong` Witness accumulators, explicit overflow guards (`PHT_ERR_OVF = 75`) and OM-2 `Trap 1` signed overflow checks | Fixed-width `u64`/`i64` channels wrap or trap past $2^{63}-1$; runtime bounds checks (`phv_check_witness_decomp`) reject overflowed inputs fail-closed |
| `PHT_EPI_MATH_MODEL (2)` | Discrete 2-Node Thermal ODE & CBF (`watt_cbf.om`, `barrier.om`, `watt_physis.om`) | Exact integer invariance: if `dx >= 0`, `x <= xCeil`, and `dx * (tau + 1) <= xCeil - x`, then `x + tau*dx <= xCeil` and `x + dx <= xCeil` | Outward-rounded `wc_ceil_div(heat - cool, SCALE)` ensuring discretized `dt_die` never underestimates model heat rise, plus fail-closed `t_die >= t_ceil` and `t_sink >= t_ceil` checks | Theorems 16-17 quantify over non-negative `Nat` steps (`dx >= 0`, the heating hazard direction); cooling steps (`dt < 0`) strictly decrease `t_die` below `x <= xCeil` and are checked in signed `i64` arithmetic by `gate_watt_physis` |
| `PHT_EPI_DEVICE_CHAR (3)` | Chip / Plant Constants (`WATT_K_GPU_HEAT`, `pJ/byte`, leakage) | Not proved by `OMEV02` (kept strictly outside `core/physis/`; isolated inside `watt_physis.om` device profile) | Validated against non-negativity and policy ceilings (`wc_policy_valid`, `wp_policy_valid`) | Linearized thermal capacitance and `pJ/byte` coefficients are empirical device models, not universal laws; out-of-distribution drift triggers `fail_closed` / generic fallback |
| `PHT_EPI_SENSOR_OBS (4)` | Telemetry & Replay Inputs (`watt_sense.om`, `watt_physis.om`) | Not proved by `OMEV02` | Missing critical thermal zones (`TSOC` or `TGPU`) populate `104,800 mC` fail-closed sentinel (`gt_t13`); M10 enforces `hw_writes == 0` strictly | A fixed proof slab cannot certify physical thermistor calibration or live sysfs latency |
| `PHT_EPI_CONTROL_POLICY (6)` | Realization Admission & Lineage (`verification.om`, `lineage.om`, `pareto.om`) | Pareto irreflexivity/transitivity and chained protected-floor monotonicity | Full 32-byte `SEMANTIC_ID` match (rejecting 64-bit prefix collisions), full 128-byte `OMEV02` header + SHA-256 payload + bottom-up `slab_merkle_root` verification (`axiom_mask == 0`), and 256-byte `OMGN01` parent SHA-256 chain + rollback | `verification.om` verifies `OMEV02` slab cryptographic integrity, `axiom_mask == 0`, and expected reviewed `slab_merkle_root`; full CIC typechecking remains the exclusive role of `evidentia_kernel_v2 --verify-v2 --no-axioms` |
