# Omega Physis Architecture

Defaults: `scope: CPU_ONLY`, `gpu_verdict: NOT_RUN`, `xid_delta: N/A`

## 1. Architectural Purpose and Placement in `omega-mv`

Omega Physis (`omega-mv/core/physis/`) is the permanent, domain-independent physical reasoning, conservation, dead-work elimination, and governed self-optimization layer of Sovereign Intelligence. It sits inside `core/` alongside `core/rsi/` and `core/sovereign-core/` as Pure Seeded OM-2 headerless library units compiled by `seed/out/omc`, keeping compiler IR tools (`seed/ng/`) and host hardware daemons (`apps/`) cleanly separated from physical laws.

```mermaid
flowchart TD
  subgraph Core["omega-mv/core/physis/ (Domain-Independent Pure Seeded OM-2)"]
    M13["M1-M3 Foundation: types, units, intervals, witness, graph, conservation"]
    M47["M4-M7 Engine: identification, forward, inverse, reachability, counterfactual, elimination, storage, barrier, pareto, optimization, specialize"]
    M8["M8 Verification & Lineage: verification (OMEV02), lineage (OMGN01), physis_foundation.omev2"]
    M1316["M13-M16 Self-Optimization: core/physis/self/* + external_breaker_main + physis_self_trust.omev2"]
    M13 --> M47
    M13 --> M8
    M47 --> M8
    M47 --> M1316
    M8 --> M1316
  end

  subgraph Frozen["Frozen SI-2 & Hardware Guardrails (Untouched)"]
    IR16["seed/ng/IR.md s16 (28B omega.ng.ir.v2 + 32B SEMANTIC_ID)"]
    WCBF["apps/omega-wattd/watt_cbf.om (Authoritative GB10 Safety Shield)"]
    SI2["seed/ng/physics/phys_solver.om & apps/si2-live/si2_live_main.om"]
  end

  subgraph Apps["Domain Applications (Device & Plant Policy Lives Here Only)"]
    M9["M9 Buildings V4 (omega-competitions/tracks/m1_smart_buildings/physis/*)"]
    M10["M10 Compute Energy & Thermal (apps/omega-wattd/watt_physis.om)"]
    M11["M11 Conserved Energy Storage (core/physis/examples/conserved_storage.om)"]
  end

  IR16 --> M47
  WCBF --> M10
  Core --> M9
  Core --> M10
  Core --> M11
```

---

## 2. Internal Four-Layer Design of `core/physis/`

### Layer 1: Mathematical & Physical Primitives (`M1--M3`)
- **Checked arithmetic & epistemic taxonomy (`types.om`, `PHT_`):** 128-bit half-limb checked `i64`/`u64`/`Q32.32` primitives (`pht_u128_mul`, `pht_u128_div`, `pht_mul_div_outward`), canonical refusal codes (`61, 71, 72, 73, 74, 75, 76, 78`), and 8 epistemic tiers (`PHT_EPI_PHYSICAL_LAW = 1` down to `PHT_EPI_HYPOTHESIS = 8`) so empirical heuristics or unverified invariants can never masquerade as proved conservation laws.
- **7-base + affine dimensional algebra (`units.om`, `PHU_`):** Dynamic `enlarge`-backed unit registry encoding `(L, M, T, I, Theta, N_mol, Info_bits)` plus `affine_kind`:
  - `PHU_AFFINE_LINEAR (0)`: `Watt`, `MilliWatt`, `Joule`, `MicroJoule`, `KelvinDelta`, `Pascal`, `CubicMeterPerSec`, `Bit`, `Byte`.
  - `PHU_AFFINE_OFFSET (1)`: `KelvinAbs` (`KelvinAbs + KelvinAbs -> PHT_ERR_DIM 71`; `KelvinAbs - KelvinAbs -> KelvinDelta`; `KelvinAbs + KelvinDelta -> KelvinAbs`).
  - `PHU_AFFINE_VALUATION (2)`: `MicroUSD`, `MilliGramCO2` (`Joule + MicroUSD` or `Joule + MilliGramCO2` without an explicit typed conversion rate -> `PHT_ERR_DIM 71`).
- **Outward-rounded intervals (`intervals.om`, `PHI_`):** Exact `[lo, hi]` enclosure (`PHT_ERR_DOMAIN = 72` on `lo > hi` or zero-spanning divisor, `PHT_ERR_INFEAS = 73` on empty `phi_intersect`, `PHT_ERR_REASSOC = 78` when reassociation is attempted on non-associative interval arithmetic).
- **Orthogonal 2-channel Witness physics (`witness.om`, `PHW_`):** Extends OM-3 `W4 = (P, N, R_alg, R_trunc)` (`seed/ng/om3/witness.om`) to an orthogonal pair `(W4_passive, W4_active)` per physical node (`W4_total = phw_add(W4_passive, W4_active)`). Passive environmental drift (`W4_passive`) is kept disjoint from active mechanical/compute actuation (`W4_active`), with actuator saturation routed to `R_alg` and sensor/model uncertainty routed to `R_trunc`.
- **Growable physical graph & balance checks (`graph.om`, `conservation.om`, `PHG_`/`PHC_`):** Dynamic `enlarge`-backed pools (`phg_nodes`, `phg_edges`, `phg_boundaries`, `phg_sensors`, `phg_actuators`, `phg_constraints`, `phg_objectives`, `phg_delay_pool`) with loud growth-alarm telemetry and domain-level conservation residual checks across thermal, energy, mass, and compute-work domains.

### Layer 2: Bidirectional Dynamics, Elimination & Horizon Optimization (`M4--M7`)
- **Online regularized system identification (`identification.om`, `PHID_`):** Overflow-checked fixed-point Recursive Least Squares (`d <= 8`) with `enlarge` observation/disturbance pools, Schur-complement $LDL^T$ excitation rank guard (refusing singular collinear inputs rather than exploding weights), box interval projection `theta in [theta_min, theta_max]`, and outward residual radius feeding `R_trunc`.
- **Forward, inverse, reachability & counterfactual engines (`forward.om`, `inverse.om`, `reachability.om`, `counterfactual.om`):**
  - `PHF_`: Outward-rounded backward-Euler interval step updating `(W4_passive, W4_active)`.
  - `PHINV_`: Exact 1D affine inversion (`PHINV_EXACT_UNIQUE`), 2-actuator minimum-work split (`passive coast -> single active channel -> coupled bisection`, `PHINV_UNDERDETERMINED_FAMILY`), or `PHT_ERR_INFEAS (73)` / `PHINV_INSUFFICIENT_INFO`.
  - `PHR_`: Forward reachable tubes and backward viability pre-image corridors.
  - `PHCF_`: FNV-64 tamper-checked `SLAB` snapshots (`rc=61` on 1-bit mutation), `M`-branch counterfactual rollouts tracking exact first causal divergence step, and `phcf_strip_unnecessary_work`.
- **Observer-directed physical elimination (`elimination.om`, `PHE_`):** Guards every physical elimination pass with `phe_profitability_check` plus 5 sound elimination rules: (1) dead-action pruning, (2) static constant folding + common-subexpression sharing, (3) backward physical-causal DAG `ObserverMask` propagation (`PHT_ERR_OBS = 76` whenever `OBS_LIVE`, `OBS_TENSION`, `OBS_HISTORY`, `OBS_UNCERTAINTY`, or `OBS_BOUNDS` would be violated), (4) simultaneous active Witness `min(P_active, N_active)` cancellation, and (5) dominated trajectory pruning.
- **Storage, barriers, 32B Pareto bank & specialization (`storage.om`, `barrier.om`, `pareto.om`, `optimization.om`, `specialize.om`):**
  - `PHS_`: Conserved-storage headroom, drift time-to-boundary, deficit recovery horizon, pre-arrival ramp start, pre-departure free-coast start, and stranded stored energy.
  - `PHB_`: Bidirectional upper (`h_hi = x_ceil - x - tau * dx >= 0`) and lower (`h_lo = x - x_floor + tau * dx >= 0`) discrete Control Barrier Functions with epistemic validation (`VERIFIED_INVARIANT` without proof refused `rc=61`) and outside-safe-set minimum-violation recovery fallback.
  - `PHP_` & `PHO_`: $K$-objective `enlarge`-backed Pareto bank keyed on **full 32-byte `SEMANTIC_ID` + 32-byte `OMEV02` `slab_merkle_root`**, driving adaptive-horizon strict-priority optimization (`hard_ok -> barrier_ok -> budgets -> objective + terminal recoverability -> active Witness tension tie-breaker`).
  - `PHSP_`: Level A 28-byte `omega.ng.ir.v2` + 32-byte `OMPH03` extended budget parser (zero-overhead v1 fast path); Level B `OMPH01` flat conservation operator tape compiler with 128-probe FNV-64 differential parity and automatic fallback to generic evaluation on OOD, topology mutation, or 1-bit tape tamper.

### Layer 3: Deductive Verification & Capability Lineage (`M8`)
- **`verification.om` (`PHV_`):** Verifies 128-byte `OMEV02` Merkle-DAG proof slabs (`"OMEV02\0\0"`, `version == 2`, `profile == 1`, `axiom_optin_mask == 0`, payload SHA-256, and recomputed `OMEV02:SLAB\0` Merkle root) and binds them to full 32-byte `SEMANTIC_ID` realizations. Backed by `core/physis/proofs/physis_foundation.omev2` (`126` declarations, `21` `Physis.*` domain theorems, `slab_merkle_root = 24fa5e6d95637118f9337d8a959724832b55acc9e9ffa435986bbc185669aa2b`, `3/3` broken `.evp` controls rejected `rc=76`).
- **`lineage.om` (`PHL_`):** Implements the 256-byte `OMGN01` capability promotion capsule (`omega-immortal/spec/OMGN01.md`) with dynamic `enlarge`-backed $K$-case protected benchmark floors (`cand_loss <= parent_loss` on every case; single-case regression refused with `PHT_ERR_REGRESS = 74` and rolled back bit-exactly to the immutable parent).

### Layer 4: Governed Recursive Self-Optimization (`core/physis/self/`, `M13--M16`)
- **Self-representation & typed cost model (`observe.om`, `execution_graph.om`, `cost_model.om`):** Tracks Physis's own per-32B-`SEMANTIC_ID` execution telemetry in separate typed channels (`PHSLF_CH_NS`, `PHSLF_CH_UJ` with `MODELED` vs `MEASURED` provenance tags, `PHSLF_CH_BYTES`, `PHSLF_CH_ULP`) plus `W4` compute Witness channels (`P` productive, `N` recomputed/cancelled, `R_alg` pruned, `R_trunc` approximation error). Silent cross-channel addition (`ns + uJ`) fails closed with `PHSLF_ERR_DIM (71)`.
- **Exact `N_breakeven` profitability (`profitability.om`):** Charges discovery, compilation, verification, benchmarking, per-call OOD monitoring, and expected rollback penalty `ceil(p_rb_ppm * C_rb / 10^6)` against the lower-confidence per-call saving `save_lo = (base - cand_eff) - eps_save`. Returns `PHSLF_DECIDE_DO_NOT_OPTIMIZE` whenever `save_lo <= 0` or `N_eff < N_breakeven`.
- **4-level + iterative recursive self-discovery (`specialize.om`, `counterfactual.om`, `discover.om`, `rollback.om`):** Explores Level 0 (`PARAM_TUNING`), Level 1 (`IMPL_SELECTION` + `COMPILER_SPEC`), Level 2 (`ALGORITHMIC_OPT`), and Level 3 (`OPTIMIZER_SELF_OPT` reordering Physis's own counterfactual dominance checks using an explicit iterative depth stack `PHSLF_MAX_REC_DEPTH = 4`, `call_cycles == 0`, halved budget descent, and fixed-point termination).
- **Out-of-process trust boundary (`evaluate.om`, `spawn_linux.om`, `promotion.om`, `external_breaker_main.om`):** Candidate mechanisms cannot accept themselves (`--neg-self-accept -> rc=76`). Promotion requires a 96-byte `OMPS01` verdict capsule emitted by a separate OS process (`breaker_pid != 0 && breaker_pid != optimizer_pid`, verified via `fork + execprog + waitpid` in `spawn_linux.om` on Linux AArch64 and via two-process `--co-daemon` IPC on `a64macos`), backed by `core/physis/self/proofs/physis_self_trust.omev2` (`80` declarations, `16` theorems, `slab_merkle_root = df87d67b0e1b350d69ffa710eccd9b546bdc840cb5dcaa108ba837ebe410d774`, `2/2` broken controls rejected `rc=76`).

---

## 3. Composition with Existing Omega Subsystems

| Omega Subsystem | Existing Path | Exact Integration Boundary with Physis |
|---|---|---|
| **OM-3 Witness & `ObserverMask`** | `seed/ng/om3/{witness,obs_mask,om3c}.om` | Shares identical 8-bit `ObserverMask` constants (`NET=1 .. BOUNDS=128`, `SIGN_REQ=177`, `NON_NET=254`) and error codes (`61, 75, 76, 78`). `core/physis/witness.om` lifts scalar `W4` to orthogonal `(W4_passive, W4_active)` physical node accumulators; `core/physis/self/observe.om` applies `W4` to Physis's own solver work. |
| **`omega.ng.ir.v2` Contracts** | `seed/ng/IR.md` s16, `seed/ng/ngcheck.om`, `seed/ng/pack/sem_pack.om` | Keeps the 28-byte `omega.ng.ir.v2` wire contract 100% unchanged (`v1` functions incur 0 bytes and 0 checks). `core/physis/specialize.om` Level A parses the 28B v2 contract + optional 32B `OMPH03` extended physical budget and closes the Stage-3 64-bit truncation / `proof_mask == 7` gap by requiring byte-exact 32B `SEMANTIC_ID` + 32B `OMEV02` proof-root binding. |
| **`WattCBF` & `omega-wattd`** | `apps/omega-wattd/{watt_cbf,watt_sense,wattd_main}.om` | `watt_cbf.om` remains 100% unmodified as the authoritative fail-closed safety filter. `apps/omega-wattd/watt_physis.om` (`M10`) links `core/physis/{verification,lineage}.om` alongside `watt_cbf.om` (`hw_writes == 0`), holding GB10-specific constants (`80,000 mW`, `140,000 mW`, `78,000 mC`, `12 pJ/B` LPDDR5X) strictly inside `watt_physis.om`. |
| **SI-2 Stage 3 & `si2-live`** | `seed/ng/physics/{pareto_bank,phys_solver}.om`, `apps/si2-live/si2_live_main.om` | Frozen so `gate_physics` (`10/10`) and `gate_si2_live` remain bit-exact. `gate_watt_physis.om` benchmarks `watt_physis.om` directly head-to-head against frozen `phys_solver.om` over 240 ticks (`-8.75%` Joules, `-67.65%` DRAM MiB, `-42.33%` active thermal tension). |
| **Evidentia `OMEV02`** | `omega-evidentia/build/macos/{evidentia_store,evidentia_kernel_v2}` | Authoritative deductive TCB (`--verify-v2 --no-axioms`). Both `physis_foundation.omev2` and `physis_self_trust.omev2` replay with `axiom_mask == 0`, and `core/physis/verification.om` verifies `OMEV02` headers, payload SHA-256, and `OMEV02:SLAB\0` Merkle roots directly in Pure-OM-2. |
| **Omega Immortal `OMGN01`** | `omega-immortal/spec/OMGN01.md`, `om/{p4_lineage,necessity}.om` | `core/physis/lineage.om` implements the exact 256-byte `OMGN01` binary promotion capsule with dynamic `enlarge` protected benchmark floors and immutable parent SHA-256 rollback; `core/physis/self/tests/gate_m15_compounding.om` applies Immortal necessity/interaction accounting across Gen 0..3 and cross-domain transfer. |
| **Reversible `SLAB` & `OMEGA-MEMO`** | `seed/ng/replay/{slab_ckpt,cf_fork}.om`, `seed/ng/memo/{memo_policy,memo_store}.om` | `core/physis/counterfactual.om` generalizes `SLAB` checkpointing + multi-branch fork to arbitrary `PHG` physical graphs with work-stripping; `watt_physis.om` and `elimination.om` enforce one-way `@exact -> @tol` precision dominance and profitability gating. |
