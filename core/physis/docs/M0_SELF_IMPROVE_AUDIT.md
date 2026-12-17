# Section 20 Audit: RSI, OM-3/OM-4, MetaBD, and Immortal Self-Improvement Discovery

Defaults: `scope: CPU_ONLY`, `gpu_verdict: NOT_RUN`, `xid_delta: N/A`

## What This Unlocks

Before building recursive self-optimization inside `omega-mv/core/physis/self/`, this audit maps every existing self-improvement, partial-evaluation, governance, and capability-lineage component across `omega-mv`, `omega-immortal`, and `omega-evidentia`. That prevents duplicate formats or weakened trust gates and draws a hard mechanical line between replaying pre-authored kernels and bounded autonomous optimization with honest `DO_NOT_OPTIMIZE` refusal.

 Companion machine-readable inventory: `core/physis/docs/M0_SELF_IMPROVE_MAP.tsv`.

## 1. Pre-Authored Candidate Evaluation vs Bounded Autonomous Discovery

A central finding of the source audit is that existing "self-improvement" modules in `omega-mv` fall into three distinct epistemic classes that must never be conflated:

| Class | Existing Implementations | What Actually Happens in Code | What Is Missing for Physis M13-M16 |
|---|---|---|---|
| Pre-authored candidate replay | `seed/ng/om4/self_improve_loop.om`, `seed/ng/om4/external_breaker.om` | `self_improve_loop.om` benchmarks three handwritten functions (`stage1_unopt`/`stage2_unopt`, `stage1_cycle1_opt`, `stage2_cycle2_composed`) over `N = 20,000` `monons` runs after spawning `external_breaker` via `fork` + `execprog` + `waitpid`. | No self-representation graph; no candidate generation or search; no `C_upfront` vs `N_exp` break-even calculation; no `DO_NOT_OPTIMIZE` decision. |
| Governance and post-hoc refereeing | `core/rsi/om/governance/{promotion_gate,ledger}.om`, `core/rsi/om/eval/{evaluator,canary,rollback}.om`, `core/rsi/om/reuse-eval/{judge,stats,turing,receipt}.om` | Evaluates candidate structs or external arm binaries against safety envelopes (`L0..L3` with `2x` stricter `L3_META` gain floor, zero synthetic trust, sealed holdout `payback(a)` queries, MDL `P1`/`P2` description-length charges, SHA-256 root-of-trust rollback). | Does not introspect or transform Physis physical graphs or counterfactual rollouts online; `evaluator.om` uses untyped basis-point deltas rather than separate physical channels (`ns`, `uJ`, `bytes`, `ulp`). |
| Bounded symbolic synthesis and runtime partial evaluation | `seed/ng/om4/artisan_discover.om`, `apps/omega-metabd/{profile_ring,general_pe}.om` | `artisan_discover.om` enumerates a 15-AST depth `1..3` grammar on 12 public training samples, synthesizes `.om` + `OMEV01` `.espec` + `OM4C01`, and submits blind to `artisan_breaker`. `general_pe.om` specializes hot multi-block Omega IR (`affine`, `branch`, `sparse`) into `RW -> SHA-256 -> RX` W^X slots with OOD Trap-14 rollback. | `artisan_discover.om` searches a flat 2-input ReLU grammar without physical cost amortization or recursive L3 meta-search. `general_pe.om` is Linux-AArch64-specific and does not optimize physical conservation/counterfactual solvers or compute `N_breakeven`. |

Physis `core/physis/self/` bridges all three classes: it represents Physis's own computation as a typed physical execution graph (`M13`), performs bounded autonomous candidate discovery across Levels `0..3` including bounded recursive self-application on its own counterfactual/dominance loop (`Section 26`), refuses unprofitable optimizations via exact `N_breakeven` accounting (`M14`), enforces an out-of-process immutable trust boundary proved in native `OMEV02` (`M16`), and measures multi-generation compounding and cross-domain transfer (`M15`).

## 2. Detailed Component Audit

### 2.1 OM-4 Closed-Loop Harness and Capability Verifiers (`seed/ng/om4/`)

- `self_improve_loop.om` (`IMPLEMENTED_AND_VERIFIED`): Spawns `external_breaker` out of process (`pack_breaker_pkt` u16-framed argv + `fork` + `execprog` + `waitpid`), verifies 6 exit-code contracts (`fail_0` `rc=73`, `cycle_1` `rc=0`, `fail_1` `rc=76`, `cycle_2` `rc=0`, `cycle_2_nodep` `rc=76`, `--neg-self-accept` `rc=76`), runs `N = 20,000` iterations timed with `monons`, checks FNV-1a 64-bit bit-exact parity across all 20,000 inputs, and preserves rejected attempts in `M9_FAILURE_LEDGER.tsv`.
- `external_breaker.om` (`REUSABLE_WITH_ADAPTATION`): `external_accept(breaker_ok, proof_ok, indiv_ok, deps_ok, self_claim)` ignores candidate `self_claim` (`rc=76` when `breaker_ok == 0` regardless of `self_claim == 1`) and enforces 6-case individual retention (`baseline_pass[i] == 1 -> cand_pass[i] == 1`, `rc=73` on `(1,0) -> (0,1)` case swaps). Adaptation needed: bind full 32-byte `SEMANTIC_ID` and 32-byte `OMEV02` Merkle proof roots rather than fixed M9 64-bit capability constants.
- `cap_check.om` and `cap_exec.om` (`IMPLEMENTED_AND_VERIFIED`): Enforce epistemic non-promotion (`claim_tier <= evidence_tier`, `rc=73`), domain non-extension (`claimed_domain_hi <= tested_domain_hi`, `rc=74`), 4-axis individual retention (`rc=73`), non-self-certification (`self_cert == 0`, `rc=76`), and 128-byte `OM4C01` tamper rejection (`rc=61`).
- `artisan_discover.om` (`REUSABLE_WITH_ADAPTATION`): Demonstrates genuine unscripted candidate enumeration over a bounded grammar (`NCANDS = 15`, depth `1..3`), public-only training filter (`8` of 12 public cases) with zero access to sealed holdout vectors, and blind external breaker admission.

### 2.2 OM-3 Witness, ObserverMask, and Cost Selection (`seed/ng/om3/`)

- `witness.om` (`IMPLEMENTED_AND_VERIFIED`): Provides `W4 = (P, N, R_alg, R_trunc)`, `LIVE = P + N`, `EXACT = P + N + R_alg`, `TOTAL = P + N + R_alg + R_trunc`, `NET = P - N`, `TENSION = min(P, N)`, 8-bit `ObserverMask` (`OBS_NET=1`, `OBS_LIVE=2`, `OBS_TOTAL=4`, `OBS_TENSION=8`, `OBS_REJECTION=16`, `OBS_UNCERTAINTY=32`, `OBS_HISTORY=64`, `OBS_BOUNDS=128`, `OBS_SIGN_REQ=177`), and interval reassociation guard (`rc=78`). Physis `observe.om` reuses `W4` directly to classify Physis's own compute work into productive operations (`P`), cancelled or recomputed work (`N`), algebraically pruned or dead branches (`R_alg`), and numerical truncation/approximation uncertainty (`R_trunc`).
- `obs_mask.om` (`IMPLEMENTED_AND_VERIFIED`): Fixed-point backward DAG propagation (`propagate_backward`) pulling `OBS_SIGN_CERT = 177` across sign barriers and refusing signed-only inverse elimination whenever any non-`NET` bit is observed (`rc=76`). Directly reused for Level 2 backward observer-mask dead-work pruning in `core/physis/self/discover.om`.
- `cost_select.om` (`REUSABLE_WITH_ADAPTATION`): Admissibility-gated minimum-cost target selector (`rc=61` wire mismatch, `rc=76` unsafe/empty). Must be extended in `cost_model.om` so `nanoseconds`, `microjoules`, `memory_bytes`, and `error_ulp` stay in separate typed channels and refuse silent unit addition with `rc=71` unless an explicit objective conversion model is supplied.

### 2.3 SI-2 Physics Dispatch, Memo Policy, Replay, and MetaBD (`seed/ng/` and `apps/omega-metabd/`)

- `seed/ng/IR.md` Section 16, `phys_solver.om`, and `pareto_bank.om` (`REUSABLE_WITH_ADAPTATION`): Define the canonical 28-byte `omega.ng.ir.v2` per-function contract (`purity_flag`, `precision_tier`, `hard_deadline`, `reserved == 0`, `err_bound`, `deadline_us`, `power_mw`) and 32-byte SHA-256 `SEMANTIC_ID` (`omega.ng.sem.fn.v2\0`). Security gap recorded for Physis: `pareto_bank.om` truncates the 32-byte `SEMANTIC_ID` to 8 bytes (`pb_sem_key_from_sha256`) and checks a 3-bit integer `proof_mask == 7` without verifying a 32-byte `OMEV02` proof root, while `phys_solver.om` links GB10-specific `watt_cbf.om` limits (`80,000 mW` / `140,000 mW`). Physis `core/physis/self/` compares full 32-byte `SEMANTIC_ID`s and 32-byte `OMEV02` roots byte-for-byte with zero hardcoded device constants.
- `seed/ng/memo/memo_policy.om` (`REUSABLE_WITH_ADAPTATION`): Per-32-byte-`SEMANTIC_ID` profitability tracker (`mp_is_profitable`) and loud alarm discipline. Informs Level 0 memo-threshold tuning, extended in `profitability.om` with full upfront discovery/compile/verify/benchmark amortization and outward uncertainty intervals.
- `seed/ng/replay/{cf_fork,slab_ckpt}.om` (`IMPLEMENTED_AND_VERIFIED` / `REUSABLE_WITH_ADAPTATION`): Dynamic `enlarge`-backed SLAB snapshots with `OSCK1` SHA-256 integrity checks and deterministic multi-branch counterfactual rollout. Informs `self/counterfactual.om` and frozen Gen 0 state restoration in `self/rollback.om`.
- `apps/omega-metabd/{profile_ring,general_pe}.om` (`REUSABLE_WITH_ADAPTATION`): Demonstrates low-overhead hot-path observation (`branch_bias_bp`, `sparsity_pct`, `call_count`), strict `W^X` (`WX_PROT_RWX` forbidden), and OOD-triggered rollback to baseline (`MB_DISP_ROLLBACK`).

### 2.4 RSI Governance, Sealed REUSE-1 Evaluation, Immortal Lineage, and Evidentia v2

- `core/rsi/om/governance/{promotion_gate,ledger}.om` and `core/rsi/om/eval/{evaluator,canary,rollback}.om` (`REUSABLE_WITH_ADAPTATION`): Provide the 4-level tier taxonomy (`L0_PARAM`, `L1_KERNEL`, `L2_ALGO`, `L3_META` with `2x` meta-gain multiplier), unconditional refusal of synthetic trust inputs, protected-path refusal, SHA-256 hash-chained audit ledgers, identity-bound canary observation windows, and root-of-trust checkpoint rollback.
- `core/rsi/om/reuse-eval/{stats,turing,judge,receipt}.om` (`IMPLEMENTED_AND_VERIFIED`): `stats.om` defines exact integer `payback(a)` (number of queries until cumulative per-query savings exceed library acquisition time `acq(a)`, or `none` if never reached), while `turing.om` charges model description bits (`P1`/`P2`) against held-out coded bytes. `profitability.om` generalizes `payback(a)` to online/session physical break-even `N_breakeven = ceil(C_upfront / max(1, net_per_call_saving_lower_bound))`.
- `omega-immortal/om/{p4_lineage,necessity}.om` (`REUSABLE_WITH_ADAPTATION`): Immutable-parent multi-mechanism lineage (`base_sha256` never overwritten) and 9-role mechanism necessity/interference classification (`essential`, `redundant`, `conditional`, `cooperative`, `interfering`), directly informing M15 Gen 0..3 interaction accounting and cross-domain HVAC-to-Watt transfer analysis.
- `omega-evidentia` (`IMPLEMENTED_AND_VERIFIED`): `evidentia_store` and `evidentia_kernel_v2 --verify-v2 --no-axioms` verify dependent-type-theory `OMEV02` proof slabs natively in Pure Seeded OM-2 (`axiom_mask=0`, `declared_axioms=NONE`).

## 3. Target Portability & Out-of-Process Breaker Note (`a64linux`, `x86linux`, `a64macos`)

Direct inspection of `seed/omc/omc.om` (`d2site 629|hostval`, pinned by `seed/omc/sites/sites.cases:339`) confirms that `fork`, `execprog`, and `waitpid` compile natively on Linux AArch64 (`seed/out/omc`) and `target x86linux`, while `target a64macos` restricts process-spawn syscalls at compile time (`error 25`) and supports file/clock/id/env/arg/random syscalls (`fopen`, `read`, `write`, `fsync`, `fclose`, `unlink`, `monons`, `realns`, `sleepns`, `getpid`, `argcnt`, `argread`, `envcnt`, `envread`, `random`).

Accordingly:
1. `core/physis/self/external_breaker_main.om` is a standalone Pure-OM-2 executable (`fn main`) that compiles cleanly on `a64macos`, `a64linux`, and `x86linux` and verifies `OMPS01` candidate capsules, protected 6-case individual retention, observer/precision/budget invariants, and `--neg-self-accept` (`rc=76`).
2. `core/physis/self/evaluate.om` stays 100% target-portable across `a64macos`, `a64linux`, and `x86linux` via hashed `OMPS01` request-verdict capsules where `breaker_pid != optimizer_pid` is enforced, while `core/physis/self/spawn_linux.om` (`phslf_spawn_*`) provides native Linux `fork` + `execprog` + `waitpid` out-of-process breaker invocation (identical to `seed/ng/om4/self_improve_loop.om`). On `a64macos`, `external_breaker_main` also supports two-process co-daemon IPC (`--co-daemon <dir>`) so both `gate_m14_self_opt.om` and `gate_m15_compounding.om` execute out-of-process verification natively on Apple Silicon as well as Linux.

## 4. Free Magic Verification Against `MAGIC_REGISTRY_SNAPSHOT.tsv`

Checked against `omega-commons/specs/MAGIC_REGISTRY_SNAPSHOT.tsv` (75 registered magic codes) and sibling Physis lanes (`OMPH01` operator tape, `OMPH04` Buildings V4 doorway, `OMGN01` Immortal lineage):
- `OMPS01` (`OMPS01-PHYSIS-SELF-V1`, 160-byte Physis Self-Optimization Candidate & Breaker Verdict Capsule) has zero collisions across all active and private-pilot entries.
