# Omega Physis Pure-OM-2 Unit Catalog

Defaults: `scope: CPU_ONLY`, `gpu_verdict: NOT_RUN`, `xid_delta: N/A`

All Physis library units are **headerless Pure Seeded OM-2** (`no om2` header, `no fn main`, standalone Pure Omega/Lean, zero HVAC/Kaggle/GB10 constants inside `core/physis/`) compiled cleanly by `seed/out/omc` (`a64linux`), `~/.local/bin/omc` (`target a64macos`), and `target x86linux`, and verified `CLEAN` under `omega-inspector scan --strict --json` (`spill_regs=0`, `eager_bounds=0`, `unbounded_while=0`, `call_cycles=0`).

---

## 1. Core Foundation Units (`core/physis/`, M1--M3)

| Concat Order | File | Prefix | Lines | Role & Key Exports |
|---:|---|---|---:|---|
| 1 | `core/physis/types.om` | `PHT_` / `pht_` | 445 | Canonical error codes (`61, 71..76, 78`), 8 epistemic tags (`PHT_EPI_PHYSICAL_LAW..HYPOTHESIS`), 128-bit checked arithmetic (`pht_u128_mul`, `pht_u128_div`, `pht_mul_div_outward`), `Q32.32`, FNV-64. |
| 2 | `core/physis/units.om` | `PHU_` / `phu_` | 731 | Dynamic `enlarge`-backed 7-base `(L,M,T,I,Theta,N_mol,Info_bits)` + `affine_kind` (`0=LINEAR`, `1=OFFSET` `KelvinAbs`, `2=VALUATION` `MicroUSD`/`MilliGramCO2`) unit algebra (`rc=71` on mismatch). |
| 3 | `core/physis/intervals.om` | `PHI_` / `phi_` | 315 | Outward-rounded `[lo, hi]` interval arithmetic (`phi_add/sub/mul_scaled/div_scaled/intersect/hull/widen`), `rc=72` domain/zero-div, `rc=73` disjoint, `rc=78` reassociation guard. |
| 4 | `core/physis/witness.om` | `PHW_` / `phw_` | 456 | Orthogonal `(W4_passive, W4_active)` physical node accumulators (`PHW_NODE_WORDS=16`), 8-bit `ObserverMask` (`NET=1..BOUNDS=128`, `SIGN_REQ=177`, `NON_NET=254`), `phw_cert_positive_guarded`, `phw_signed_elim_guard`. |
| 5 | `core/physis/graph.om` | `PHG_` / `phg_` | 974 | Dynamic `enlarge`-backed executable physical graph (`nodes`, `edges`, `boundaries`, `sensors`, `actuators`, `constraints`, `objectives`, `delay_pool`) with loud growth alarms and `phg_propagate_observers`. |
| 6 | `core/physis/conservation.om` | `PHC_` / `phc_` | 667 | Multi-domain (`THERMAL`, `ENERGY`, `MASS`, `COMPUTE_WORK`) unit validation, flux evaluation, explicit/implicit-diagonal stepping, Second-Law dissipation, and conservation residual verification. |

---

## 2. Bidirectional Physics, Elimination, Optimization & Specialization (`core/physis/`, M4--M7)

| Concat Order | File | Prefix | Lines | Role & Key Exports |
|---:|---|---|---:|---|
| 7 | `core/physis/identification.om` | `PHID_` / `phid_` | 723 | Overflow-checked fixed-point RLS (`d <= 8`), `enlarge` observation & Huber disturbance pools, Schur-complement $LDL^T$ excitation rank guard, box projection, outward residual radius. |
| 8 | `core/physis/forward.om` | `PHF_` / `phf_` | 350 | Outward-rounded backward-Euler interval step, `(W4_passive, W4_active)` accounting (`saturation -> R_alg`, `uncertainty -> R_trunc`), caller-parameterized resource expenditure. |
| 9 | `core/physis/inverse.om` | `PHINV_` / `phinv_` | 353 | Exact 1D affine inversion (`phinv_solve_affine_1d`), 2-actuator minimum-work split (`passive coast -> single active -> coupled bisection`), explicit exact/family/insufficient/infeasible classification. |
| 10 | `core/physis/reachability.om` | `PHR_` / `phr_` | 333 | Dynamic `enlarge`-backed forward reachable tubes, backward viability pre-images, and corridor/action-interval intersection. |
| 11 | `core/physis/counterfactual.om` | `PHCF_` / `phcf_` | 546 | FNV-64 tamper-checked `SLAB` snapshots (`rc=61` on 1-bit flip), `M`-branch counterfactual fork with exact first divergence step, and `phcf_strip_unnecessary_work`. |
| 12 | `core/physis/elimination.om` | `PHE_` / `phe_` | 715 | `phe_profitability_check` + 5 sound physical elimination rules (dead-action, constant folding/CSE, backward `ObserverMask` propagation, active Witness cancellation, dominated trajectory pruning). |
| 13 | `core/physis/storage.om` | `PHS_` / `phs_` | 203 | Generalized conserved-storage headroom, passive drift time-to-boundary, deficit recovery steps, pre-arrival ramp start, pre-departure free-coast start, and stranded energy. |
| 14 | `core/physis/barrier.om` | `PHB_` / `phb_` | 252 | Bidirectional upper/lower discrete CBF safety filter, epistemic rule validation (`VERIFIED_INVARIANT` without proof refused `rc=61`), and outside-safe-set minimum-violation recovery fallback. |
| 15 | `core/physis/pareto.om` | `PHP_` / `php_` | 404 | $K$-objective `enlarge`-backed Pareto bank enforcing full 32-byte `SEMANTIC_ID` equality + 32-byte `OMEV02` proof-root binding (rejects 64-bit prefix collisions and raw `proof_mask == 7`). |
| 16 | `core/physis/optimization.om` | `PHO_` / `pho_` | 420 | Adaptive horizon selector and strict-priority multi-objective optimizer (`hard_ok -> barrier_ok -> budgets -> caller weights + terminal recoverability -> Witness active-tension tie-breaker`). |
| 17 | `core/physis/specialize.om` | `PHSP_` / `phsp_` | 1053 | Level A 28B `omega.ng.ir.v2` + 32B `SEMANTIC_ID` + optional 32B `OMPH03` budget parser; Level B `OMPH01` unrolled flat operator tape compiler with FNV-64 differential parity and generic fallback. |

---

## 3. Verification & Capability Lineage (`core/physis/`, M8)

Compose after `seed/ng/sha256.om`:

| Concat Order | File | Prefix | Lines | Role & Key Exports |
|---:|---|---|---:|---|
| 18 | `core/physis/verification.om` | `PHV_` / `phv_` | 668 | Pure-OM-2 128-byte `OMEV02` slab header, payload SHA-256, and `OMEV02:SLAB\0` Merkle-root verifier (`axiom_optin_mask == 0`), plus full 32-byte `SEMANTIC_ID` binding (`phv_verify_sem_id_32`). |
| 19 | `core/physis/lineage.om` | `PHL_` / `phl_` | 705 | 256-byte `OMGN01` monotonic capability promotion capsule with `enlarge`-backed $K$-case protected benchmark floors (`rc=74` on single-case regression) and bit-exact immutable parent rollback. |
| 20 | `core/physis/exogenous.om` | `PHX_` / `phx_` | 703 | Immutable `topo_hash`-sealed one-way exogenous descriptors (`rc=76` active-write refusal, pure `W4_active` tension), amortized `OMPH01`-compatible static cache with wire/memory 1-bit tamper fallback (`rc=61`), hard `PHB_` zero-flux mask projection charging leakage to `R_trunc` and open clamps to `R_alg`, and exact 128-bit `2x2` Gram/QGT rank-1 collinearity diagnostic (`rc=73` collapsed/zero-axis, `rc=72` non-PSD). |

---

## 4. Governed Recursive Self-Optimization Units (`core/physis/self/`, M13--M16)

All 11 library units (10 portable across all targets plus Linux-only `spawn_linux.om`) compose cleanly after `si/directives/om2.om` (and link with zero symbol collisions alongside the 19 `core/physis/*.om` library units above; `core/physis/` also contains `units-gate.om`, and `core/physis/self/` also contains standalone `external_breaker_main.om`):

| Concat Order | File | Prefix | Lines | Role & Key Exports |
|---:|---|---|---:|---|
| S1 | `core/physis/self/observe.om` | `PHSLF_` / `phslf_` | 559 | 5 operating modes (`PHSLF_MODE_OFF..DISCOVER_OFFLINE`), 3 timescales, `MODELED` vs `MEASURED` energy provenance tags, `W4` compute Witness, and `enlarge`-backed per-32B-`SEMANTIC_ID` telemetry. |
| S2 | `core/physis/self/execution_graph.om` | `PHSLF_` / `phslf_` | 540 | Typed physical execution graph of Physis's own solver/counterfactual stages, dependencies, and observer masks. |
| S3 | `core/physis/self/cost_model.om` | `PHSLF_` / `phslf_` | 240 | Separate typed cost channels (`NS`, `UJ`, `BYTES`, `ULP`); refuses silent unit addition (`rc=71`) without a validated objective conversion model. |
| S4 | `core/physis/self/profitability.om` | `PHSLF_` / `phslf_` | 168 | Full upfront discovery/compile/verify/bench + OOD monitor + rollback-risk amortization, exact ceiling `N_breakeven`, and `PHSLF_DECIDE_DO_NOT_OPTIMIZE`. |
| S5 | `core/physis/self/specialize.om` | `PHSLF_` / `phslf_` | 545 | Level 1 sparse CSR layout and step-boundary hoisting specialization with FNV-64 differential parity and OOD fallback. |
| S6 | `core/physis/self/counterfactual.om` | `PHSLF_` / `phslf_` | 646 | Level 2 affine/observer/dominance counterfactual pruning and Level 3 incumbent-ordered dominance self-optimization. |
| S7 | `core/physis/self/discover.om` | `PHSLF_` / `phslf_` | 280 | Bounded 4-level discovery and iterative explicit-stack recursive meta-search (`PHSLF_MAX_REC_DEPTH = 4`, `call_cycles == 0`, budget-halving descent). |
| S8 | `core/physis/self/rollback.om` | `PHSLF_` / `phslf_` | 258 | Frozen Gen 0 state snapshot, OOD trigger detection, and bit-exact rollback verification. |
| S9 | `core/physis/self/evaluate.om` | `PHSLF_` / `phslf_` | 309 | Portable (`a64macos`/`a64linux`/`x86linux`) `OMPS01` 160B request emitter and 96B external-breaker verdict verifier (`breaker_pid != optimizer_pid`, `rc=61`/`76`). |
| S10 | `core/physis/self/promotion.om` | `PHSLF_` / `phslf_` | 329 | Section 27 immutable trust-anchor verification (`phslf_pr_anchor`), non-self-acceptance gate, and growable hash-chained audit ledger of all attempts. |
| S11 | `core/physis/self/spawn_linux.om` | `PHSLF_` / `phslf_spawn_` | 183 | Linux-only (`a64linux`/`x86linux`) native `fork + execprog + waitpid` out-of-process breaker spawner (omitted on `target a64macos` where `omc` forbids `fork`). |

---

## 5. Standalone Executables, Domain Adapters, Proofs & Gates

| File | Prefix / Entry | Lines | Purpose |
|---|---|---:|---|
| `apps/omega-wattd/watt_physis.om` | `WP_` / `wp_` (library) | 972 | **M10 `Omega Physis Compute`:** Links frozen `watt_cbf.om` + `core/physis/{verification,lineage}.om` (`hw_writes == 0`, GB10 device policy local to this file). |
| `apps/omega-wattd/gate_watt_physis.om` | `fn main` | 1023 | **M10 Gate:** `8/8` checks, `21` negative controls, 240-tick H2H vs frozen `phys_solver.om`, `hw_writes == 0`. |
| `core/physis/examples/conserved_storage.om` | `fn main` | 545 | **M11 Third-Domain Storage:** 48-step time-varying tariff battery/thermal storage dispatch (`46%` cost savings, `100%` tension elimination, `48/48` `OMPH01` parity). |
| `core/physis/self/external_breaker_main.om` | `om2` + `fn main` | 607 | **M16 Out-of-Process Breaker:** `--selftest`, `--neg-self-accept` (`rc=76`), `--eval-capsule <req> <vrd>`, `--co-daemon <dir> <n>`. |
| `core/physis/tests/gate_m1_m3.om` | `fn main` | 1180 | **M1--M3 Gate:** `12/12` positive checks, `9/9` negative controls, `enlarge` stress test. |
| `core/physis/tests/gate_m4_m7.om` | `fn main` | 961 | **M4--M7 Gate:** `6/6` checks, `28` negative controls (links with either `stub_m1_m3.om` or full `M1--M3` + `M8`). |
| `core/physis/tests/gate_m8_verify.om` | `fn main` | 635 | **M8 Gate:** `6/6` checks, `22` negative controls, live `physis_foundation.omev2` replay and 20-case `OMGN01` Gen `1->2->3` chain. |
| `core/physis/self/tests/gate_m14_self_opt.om` | `fn main` | 1002 | **M14 Gate (M17 mandatory `--ipc-dir` external breaker):** Two-process `OMPS01` first self-optimization (`2.06x` Mac / `N_breakeven=215`, `2.28x` Spark / `N_breakeven=384`, short-horizon `DO_NOT_OPTIMIZE`, OOD Gen 0 rollback; per `core/physis/docs/EVIDENCE_RECEIPT.md`). |
| `core/physis/self/tests/gate_m15_compounding.om` | `fn main` | 897 | **M15 Gate (M17 mandatory `--ipc-dir` external breaker):** Two-process Gen 0..3 compounding (`4.30x` Mac / `5.51x` Spark HVAC) + HVAC-to-Watt cross-domain transfer (`1.36x` Mac / `1.90x` Spark; per `core/physis/docs/EVIDENCE_RECEIPT.md`). |
| `core/physis/proofs/physis_foundation.{evp,omev2}` | `Physis.*` | 1133 | `126` decls, `21` theorems, `axiom_mask == 0`, `3/3` broken controls (`physis_broken_{dim,elim,cbf}.evp`) rejected `rc=76`. |
| `core/physis/tests/test_exogenous.om` | `fn main` | 413 | Exogenous one-way channel gate: `5/5` positive checks, `10/10` negative controls (`rc=61/72/73/76`), `hw_writes=0`. |
| `core/physis/proofs/physis_exogenous.{evp,omev2}` | `PhysisExo.*` | 211 | `41` decls, `13` goal theorems (`12` `PhysisExo.*`), `axiom_mask == 0`, `2/2` broken controls (`physis_broken_exogenous_{leak,mut}.evp`) rejected `rc=76`. |
| `core/physis/self/proofs/physis_self_trust.{evp,omev2}` | `PhysisSelf.*` | 410 | `80` decls, `16` theorems, `axiom_mask == 0`, `2/2` broken controls (`physis_self_broken_{accept,profit}.evp`) rejected `rc=76`. |
