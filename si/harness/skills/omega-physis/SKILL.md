---
name: omega-physis
description: "Build, verify, and apply the permanent Pure-OM-2 Omega Physis physical optimization engine (omega-mv/core/physis/) across physical graphs, dimensional units, Witness (W4_passive, W4_active), forward/inverse/counterfactual solvers, observer-directed elimination, Evidentia OMEV02 verification, and governed self-optimization (core/physis/self/)."
---

# Omega Physis Runbook (`omega-mv/core/physis/`)

Use this skill whenever designing, extending, auditing, or applying **Omega Physis** to a physical or computational optimization problem (buildings/HVAC, silicon power/thermal/memory compute dispatch, battery/thermal conserved storage, or governed solver self-optimization).

## 1. When to Use Physis vs Existing Subsystems

- **Use `omega-mv/core/physis/`** for any domain-independent physical representation, dimensional unit algebra, outward-rounded interval math, orthogonal `(W4_passive, W4_active)` Witness accounting, online RLS identification, bidirectional forward/inverse/reachability/counterfactual rollouts, observer-directed physical dead-work elimination, conserved-storage planning, bidirectional discrete CBF safety filtering, 32-byte `SEMANTIC_ID` + `OMEV02` Pareto optimization, `OMPH01` flat operator tape specialization, or governed self-optimization (`core/physis/self/`).
- **Keep domain constants strictly in domain adapters**, never inside `core/physis/*.om` or `core/physis/self/*.om`:
  - GB10 compute limits (`80,000 mW`, `140,000 mW`, `78,000 mC`, `12 pJ/B` LPDDR5X) live strictly in `apps/omega-wattd/watt_physis.om`.
  - Building/HVAC constants (`308.15 K` VAV cap, `200 Pa` static floor, regret weights) live strictly in `omega-competitions/tracks/m1_smart_buildings/physis/`.
- **Keep frozen production baselines untouched:** Never modify `apps/omega-wattd/watt_cbf.om`, `seed/ng/physics/{pareto_bank,phys_solver}.om`, or `apps/si2-live/si2_live_main.om`.

## 2. Constructing Physical Graphs, Units & Epistemic Rules

1. **Always type every quantity through `core/physis/units.om` (`PHU_`):**
   - 7 base exponents `(L, M, T, I, Theta, N_mol, Info_bits)` + `affine_kind` (`0=LINEAR`, `1=OFFSET` for `KelvinAbs`, `2=VALUATION` for `MicroUSD`/`MilliGramCO2`).
   - Invalid combinations fail closed with `PHT_ERR_DIM (71)`: `Watt + Joule`, `KelvinAbs + KelvinAbs`, `Joule + MicroUSD`, and cross-domain graph edges/actuators. Use `KelvinAbs - KelvinAbs -> KelvinDelta` and `Watt * Second -> Joule`.
2. **Enclose uncertainty with `core/physis/intervals.om` (`PHI_`):**
   - Inverted intervals `[hi, lo]` or zero-spanning divisors return `PHT_ERR_DOMAIN (72)`; disjoint intersections return `PHT_ERR_INFEAS (73)`; reassociation without associativity law returns `PHT_ERR_REASSOC (78)`.
3. **Use growable `PHG` graphs (`core/physis/graph.om`) and explicit epistemic tags (`core/physis/types.om`):**
   - Never add silent fixed array caps; `PHG` pools grow via `enlarge` with loud alarm counters (`phg_alarm_count`).
   - Tag every barrier/constraint with `PHT_EPI_PHYSICAL_LAW (1) .. PHT_EPI_HYPOTHESIS (8)`. `barrier.om` refuses any `VERIFIED_INVARIANT` lacking a verified proof (`PHT_ERR_TAMPER = 61`).

## 3. Orthogonal Witness Accounting `(W4_passive, W4_active)`

A single scalar `W4` cannot distinguish wasteful simultaneous reheat + cooling (`+5,000 W` active vs `-5,000 W` active) from necessary winter wall-loss compensation (`+5,000 W` active vs `-5,000 W` passive): both have `NET = 0` and `TENSION_total = 5,000 W`.
- Always route environmental/ambient/passive drift via `phw_node_add_passive` (`W4_passive`) and commanded mechanical/compute actuation via `phw_node_add_active` (`W4_active`), with saturation routed to `R_alg` and sensor/model uncertainty routed to `R_trunc`.
- Measure mechanical fighting strictly by **`phw_node_tension_active = min(P_active, N_active)`** and active expenditure by **`phw_node_live_active = P_active + N_active`**.

## 4. Forward, Inverse, Counterfactual & Observer-Directed Elimination

1. **Identify online with rank safety (`identification.om`, `PHID_`):** Fixed-point RLS (`d <= 8`) checks Schur-complement $LDL^T$ excitation rank before updating parameters, projects onto `[theta_min, theta_max]`, and feeds 1-step outward residual radius into `R_trunc`.
2. **Solve bidirectionally (`forward.om`, `inverse.om`, `reachability.om`, `counterfactual.om`):**
   - Use `PHINV_` to classify target reachability explicitly (`PHINV_EXACT_UNIQUE`, `PHINV_UNDERDETERMINED_FAMILY`, `PHINV_INSUFFICIENT_INFO`, or `PHT_ERR_INFEAS = 73`) and prefer `passive coast -> single active channel -> coupled bisection`.
   - Use `PHCF_` FNV-64 tamper-checked `SLAB` snapshots (`rc=61` on 1-bit flip) and `phcf_strip_unnecessary_work` to zero/scale down unnecessary actuator channels while verifying all target and CBF barrier intervals remain satisfied.
3. **Eliminate dead work only when `ObserverMask` and profitability permit (`elimination.om`, `PHE_`):**
   - Run `phe_profitability_check` before applying an elimination pass.
   - Propagate 8-bit `ObserverMask` (`NET=1, LIVE=2, TOTAL=4, TENSION=8, REJECTION=16, UNCERTAINTY=32, HISTORY=64, BOUNDS=128`) backward across the physical-causal DAG (`phg_propagate_observers`). Refuse inverse/dead-work elimination (`PHT_ERR_OBS = 76`) whenever any non-`NET` bit (`254`) or future storage/recovery dependency (`OBS_HISTORY`) is observed.
4. **Specialize safely with `OMPH01` (`specialize.om`, `PHSP_`):**
   - Compile static topology into an `OMPH01` flat operator tape, verify FNV-64 differential parity against `phsp_eval_generic`, and retain deterministic fallback to generic evaluation on OOD inputs, topology mutation, or 1-bit tape tamper.

## 5. Evidentia `OMEV02` Verification & Full 32-Byte `SEMANTIC_ID` Binding

- Never trust raw caller integer `proof_mask == 7` or 64-bit truncated/XOR-folded `SEMANTIC_ID` keys.
- Bind every realization in `pareto.om`, `specialize.om`, `verification.om`, `watt_physis.om`, and `core/physis/self/evaluate.om` to **all 32 bytes** of `SEMANTIC_ID` plus a verified 32-byte `OMEV02` `slab_merkle_root` (`magic == "OMEV02\0\0"`, `version == 2`, `profile == 1`, `axiom_optin_mask == 0`).
- Replay both Physis proof slabs with the independent kernel and confirm all broken negative controls fail (`rc=76`):
  ```sh
  EVID_KERNEL=/Users/drakestapleton/workspace/omega-evidentia/build/macos/evidentia_kernel_v2
  timeout 60 "$EVID_KERNEL" --verify-v2 core/physis/proofs/physis_foundation.omev2 --no-axioms
  timeout 60 "$EVID_KERNEL" --verify-v2 core/physis/self/proofs/physis_self_trust.omev2 --no-axioms
  ```
- Use `core/physis/lineage.om` (`OMGN01` 256-byte capsule) for capability promotions: enforce `cand_loss <= parent_loss` on every individual protected benchmark (`rc=74` on single-case regression) and preserve bit-exact rollback to the immutable parent SHA-256.

## 6. Governed Self-Optimization (`core/physis/self/`): Modes, `N_breakeven` & Trust Boundary

1. **Five Operating Modes (`observe.om`):**
   - `PHSLF_MODE_OFF (0)` (default zero-mutation pass-through) -> `OBSERVE (1)` -> `RECOMMEND (2)` -> `ADAPT_VERIFIED (3)` -> `DISCOVER_OFFLINE (4)`.
2. **Typed Cost Channels & Energy Provenance (`cost_model.om`):**
   - Keep `PHSLF_CH_NS`, `PHSLF_CH_UJ`, `PHSLF_CH_BYTES`, and `PHSLF_CH_ULP` strictly separate (`ns + uJ -> rc=71` without an explicit validated objective conversion model).
   - Tag every energy figure honestly as `PHSLF_ENERGY_MODELED (1)` or `PHSLF_ENERGY_MEASURED (2)` -- never label modeled Joules as measured.
3. **Exact `N_breakeven` & `DO_NOT_OPTIMIZE` (`profitability.om`):**
   - Charge `C_upfront = discover + compile + verify + bench + ceil(p_rb_ppm * C_rb / 10^6)` against `save_lo = (base_call - (cand_call + monitor_call)) - eps_save`.
   - If `save_lo <= 0` or `N_eff < N_breakeven`, return `PHSLF_DECIDE_DO_NOT_OPTIMIZE` and keep the baseline. Never optimize short horizons or dense topologies where search/overhead exceeds real net savings.
4. **Immutable Out-of-Process Trust Boundary (`evaluate.om`, `spawn_linux.om`, `promotion.om`, `external_breaker_main.om`):**
   - Candidate code can NEVER accept itself (`--neg-self-accept -> rc=76`).
   - Promotion requires a 96-byte `OMPS01` verdict capsule signed/hashed by `external_breaker_main` running in a distinct OS process (`breaker_pid != 0 && breaker_pid != optimizer_pid`): use `spawn_linux.om` (`fork + execprog + waitpid`) on `a64linux`/`x86linux` and two-process `--co-daemon <dir>` IPC on `a64macos` (where `omc` forbids `fork` with `error 25`).
   - Sealed Gen 0 trust anchors (`scorer_fnv64`, `prot_vectors_fnv64`, `neg_ctrls_fnv64`, `max_mem`, `max_power_mw`, 32B `trust_root`) cannot be mutated (`rc=76`).

## 7. Preserving Safety Boundaries & Measuring Real Improvements

- **Zero unauthorized hardware writes (`hw_writes == 0`):** Host gates and `watt_physis.om` must never write sysfs, fan, clock, power-cap, VFIO, or GPU registers (`WP_ERR_HW_WRITE = 19` on injected write sentinel). Report CPU host gates strictly as `CPU_ONLY` / `gpu_verdict: NOT_RUN`, never as live GB10 qualification.
- **Static hazard & receipt hygiene:** Run `omega-inspector scan <file.om> --strict --json` (`spill_regs=0, eager_bounds=0, unbounded_while=0, call_cycles=0`) on every `.om` unit and `node ~/workspace/omega-harness/cli/dist/receipt-lint-cli.js check <doc.md> --json` on all documentation/receipts (zero em/en dashes).
- **Measure end-to-end net improvements honestly:** Always report interleaved matched-budget wall/CPU time, amortized end-to-end cost including `C_upfront`, bit-exact FNV-64 parity against the frozen baseline, active Witness tension reduction, safety violation count (`0`), and every rejected or `DO_NOT_OPTIMIZE` attempt in the failure ledger. See `omega-mv/core/physis/{README,ARCHITECTURE,CONTRACTS,UNITS}.md` for exact compose commands.
