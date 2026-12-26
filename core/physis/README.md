# Omega Physis: Domain-Independent Physical Optimization Engine

Defaults: `scope: CPU_ONLY`, `gpu_verdict: NOT_RUN`, `xid_delta: N/A`

## What This Unlocks

Think of a modern building, a battery microgrid, and a high-density processor on a summer afternoon. On the surface they look unrelated, yet all three fail for the exact same physical reasons: two actuators fight head-to-head while net drift reads zero (a VAV box reheating chilled air, or a compute rail burning full wattage against emergency fan ramp), stored capacity is wasted instead of pre-charged or coasted ahead of a burst, and short-horizon controllers make myopic choices that force an expensive cliff two steps later. Before Physis, Omega had separate domain islands -- a 2-node thermal shield in `apps/omega-wattd/watt_cbf.om`, a 1-step kernel dispatcher in `seed/ng/physics/phys_solver.om`, an algebraic cancellation ledger in `seed/ng/om3/witness.om`, and an isolated HVAC controller in `omega-competitions`.

**Omega Physis** (`omega-mv/core/physis/`) unifies those physical laws into one permanent, domain-independent Pure Seeded OM-2 engine inside `omega-mv`:

1. **Zero silent unit or cancellation bugs:** Enforces a 7-base dimensional algebra (`L, M, T, I, Theta, N_mol, Info_bits`) with affine temperature (`KelvinAbs + KelvinAbs -> rc=71`) and external valuation barriers (`Joule + MicroUSD -> rc=71` without an explicit conversion edge), paired with orthogonal `(W4_passive, W4_active)` Witness accumulators that separate necessary environmental compensation (`TENSION_active = 0`) from wasteful opposing mechanical work (`TENSION_active > 0`).
2. **Bidirectional physics and dead-work elimination:** Combines outward-rounded forward intervals, exact/family inverse reachability, counterfactual `SLAB` work-stripping, and backward `ObserverMask` physical dead-work elimination across buildings, silicon compute dispatch, and conserved energy storage.
3. **Governed recursive self-optimization (`core/physis/self/`):** Models Physis's own solver and counterfactual loops as a typed physical execution graph (`ns`, `uJ`, `bytes`, `ulp`), computes exact `N_breakeven` amortization so unprofitable specialization returns `DO_NOT_OPTIMIZE`, and enforces an out-of-process `OMPS01` external-breaker trust boundary backed by native Evidentia `OMEV02` proofs (`axiom_mask = 0`).

---

## Verified Milestone Outcomes (M0--M16)

| Milestone / Track | Location | Verified Result (`CPU_ONLY`, `hw_writes = 0`) |
|---|---|---|
| **M0 + Sec 20** Ecosystem & Self-Improve Discovery | `core/physis/docs/{M0_ECOSYSTEM_DISCOVERY.md,M0_CAPABILITY_MAP.tsv,M0_SELF_IMPROVE_AUDIT.md,M0_SELF_IMPROVE_MAP.tsv}` | `42` ecosystem rows + `22` self-improvement rows audited across `10` repos; `0` collisions on `OMPH01..OMPH04` and `OMPS01`. |
| **M1--M3** Foundation, Units, Intervals, Witness, Graph, Conservation | `core/physis/{types,units,intervals,witness,graph,conservation}.om`, `tests/gate_m1_m3.om` | `GATE_PHYSIS_M1_M3 PASS pos_checks=12/12 neg_controls=9/9 enlarge_ops=26` (`rc=0`, `7/7` `omega-inspector --strict` `CLEAN`). |
| **M4--M7** Bidirectional Physics, Elimination, Optimizer, `OMPH01` Tape | `core/physis/{identification,forward,inverse,reachability,counterfactual,elimination,storage,barrier,pareto,optimization,specialize}.om`, `tests/gate_m4_m7.om` | `GATE PASS physis-m4-m7 checks=6/6 neg_controls=28` (`rc=0`, `14/14` `omega-inspector --strict` `CLEAN`, full 32B `SEMANTIC_ID` + 32B `OMEV02` root binding). |
| **M8** Native Evidentia `OMEV02` Proofs & `OMGN01` Lineage | `core/physis/{verification,lineage}.om`, `proofs/{physis_foundation.evp,physis_foundation.omev2,PROOF_CODE_AUDIT.md}`, `tests/gate_m8_verify.om` | `OMEV02_KERNEL_V2_PASS profile=1 decls=126 slab_merkle_root=24fa5e6d... axiom_mask=0` (`21` theorems, `3/3` broken `.evp` rejected `rc=76`); `GATE_M8_VERIFY PASS checks=6/6 neg_controls=22`. |
| **M9** Application 1: `Omega Physis Buildings V4` | `omega-competitions/tracks/m1_smart_buildings/physis/*` (separate private competition repo) | Pure-OM-2 multi-building thermodynamics + `OMPH01` turn-0 operator tape + `OMPH04` zero-math doorway (`V2.1`/`V3` preserved untouched). |
| **M10** Application 2: `Omega Physis Compute` | `apps/omega-wattd/{watt_physis,gate_watt_physis}.om` (frozen `watt_cbf.om` untouched) | `GATE_WATT_PHYSIS PASS checks=8/8 neg_controls=21 hw_writes=0`: `-8.75%` Joules (`5,198,347` vs `5,697,128 mJ`), `-67.65%` DRAM traffic (`4,224` vs `13,056 MiB`), `-42.33%` active thermal tension, `-5.64 C` peak die vs myopic `phys_solver.om`. |
| **M11** Application 3: Conserved Energy Storage | `core/physis/examples/conserved_storage.om` | `46%` grid tariff cost savings (`421,800` vs `786,345`), `28.8%` peak grid import shaved (`20,500` vs `28,790`), `100%` active charge/discharge fighting eliminated (`47,950 -> 0`), `0` SOC CBF violations, `48/48` `OMPH01` bit-exact parity. |
| **M13--M17** Governed Self-Optimization, Compounding & Mandatory External Breaker | `core/physis/self/*.om`, `self/proofs/physis_self_trust.{evp,omev2}`, `self/tests/{gate_m14_self_opt,gate_m15_compounding}.om` | `OMEV02_KERNEL_V2_PASS decls=80 slab_merkle_root=df87d67b... axiom_mask=0` (`2/2` broken controls rejected `rc=76`); mandatory `--ipc-dir` external breaker (fails closed `rc=76` when omitted); M14 genuine two-process **`2.06x`** Mac (`N_breakeven=215`) / **`2.28x`** Spark (`N_breakeven=384`, `breaker_pid_sep=1`, short-horizon `DO_NOT_OPTIMIZE`); M15 Gen 0..3 compounding **`4.30x`** Mac / **`5.51x`** Spark HVAC (`9.47x` dominance-check reduction) + **`1.36x`** Mac / **`1.90x`** Spark HVAC-to-Watt transfer. |

---

## Directory Layout

| Path | Purpose |
|---|---|
| [ARCHITECTURE.md](ARCHITECTURE.md) | Layering across `core/physis/`, `core/physis/self/`, OM-3 Witness, `seed/ng/IR.md` s16, `WattCBF`, `Evidentia OMEV02`, `Omega Immortal`, and `apps/si2-live` |
| [CONTRACTS.md](CONTRACTS.md) | Byte-exact `OMPH01`, `OMPH02`, `OMPH03`, `OMPH04`, `OMPS01` wire schemas, 32B `SEMANTIC_ID` + 32B `OMEV02` binding, 5 operating modes, and Section 27 trust boundary |
| [UNITS.md](UNITS.md) | Complete Pure Seeded OM-2 unit catalog, prefixes, concatenation order, and standalone/full-link commands |
| [docs/M0_ECOSYSTEM_DISCOVERY.md](docs/M0_ECOSYSTEM_DISCOVERY.md) | Ecosystem consolidation map (`M0_CAPABILITY_MAP.tsv`) and `omega.ng.ir.v2` Section 16 security gap analysis |
| `core/physis/*.om` | 19 headerless domain-independent Pure-OM-2 core library units (`types` through `lineage`) |
| `core/physis/proofs/` | Native Evidentia `.evp` source, verified `.omev2` Merkle-DAG slab (`physis_foundation.omev2`), 3 broken negative controls, and `PROOF_CODE_AUDIT.md` |
| `core/physis/self/` | 11 headerless self-optimization library units (`observe` through `promotion` + `spawn_linux`), standalone `external_breaker_main.om`, `physis_self_trust.{evp,omev2}`, and M14/M15 gates |
| `core/physis/examples/conserved_storage.om` | Third-domain battery/thermal conserved-storage dispatch benchmark (M11) |
| `core/physis/tests/` | Deterministic verification gates (`gate_m1_m3.om`, `gate_m4_m7.om`, `gate_m8_verify.om`) |

---

## Quick Build and Verification Commands

All Physis units compile exclusively with the seeded Omega compiler (`~/.local/bin/omc` with `target a64macos` on Apple Silicon macOS, or `seed/out/omc` on Linux AArch64 / `target x86linux`). Standalone Pure Omega, Python, Rust, or external solver toolchains are used.

### 1. Replay Native Evidentia `OMEV02` Proof Slabs (`axiom_mask == 0`)

```sh
EVID_KERNEL=/Users/drakestapleton/workspace/omega-evidentia/build/macos/evidentia_kernel_v2
timeout 60 "$EVID_KERNEL" --verify-v2 core/physis/proofs/physis_foundation.omev2 --no-axioms
timeout 60 "$EVID_KERNEL" --verify-v2 core/physis/self/proofs/physis_self_trust.omev2 --no-axioms
```

### 2. Build and Run Core Physis Gates (Full Linked Stack on `a64macos`)

```sh
PHYSIS_CORE="core/physis/types.om core/physis/units.om core/physis/intervals.om core/physis/witness.om core/physis/graph.om core/physis/conservation.om"
PHYSIS_OPT="core/physis/identification.om core/physis/forward.om core/physis/inverse.om core/physis/reachability.om core/physis/counterfactual.om core/physis/elimination.om core/physis/storage.om core/physis/barrier.om core/physis/pareto.om core/physis/optimization.om core/physis/specialize.om"
PHYSIS_PROOFS="core/physis/verification.om core/physis/lineage.om"

# M1-M3 Foundation Gate
{ printf 'target a64macos\n'; cat si/directives/om2.om $PHYSIS_CORE core/physis/tests/gate_m1_m3.om; } | ~/.local/bin/omc > /tmp/gate_m1_m3
chmod +x /tmp/gate_m1_m3 && codesign -s - -f /tmp/gate_m1_m3 && /tmp/gate_m1_m3

# M4-M7 Bidirectional + Elimination + Optimizer + OMPH01 Specialization Gate
{ printf 'target a64macos\n'; cat si/directives/om2.om seed/ng/sha256.om $PHYSIS_CORE $PHYSIS_OPT $PHYSIS_PROOFS core/physis/tests/gate_m4_m7.om; } | ~/.local/bin/omc > /tmp/gate_m4_m7
chmod +x /tmp/gate_m4_m7 && codesign -s - -f /tmp/gate_m4_m7 && /tmp/gate_m4_m7

# M8 OMEV02 + OMGN01 Verification Gate
{ printf 'target a64macos\n'; cat si/directives/om2.om seed/ng/sha256.om $PHYSIS_CORE $PHYSIS_PROOFS core/physis/tests/gate_m8_verify.om; } | ~/.local/bin/omc > /tmp/gate_m8_verify
chmod +x /tmp/gate_m8_verify && codesign -s - -f /tmp/gate_m8_verify && /tmp/gate_m8_verify

# M11 Third-Domain Conserved Storage Benchmark
{ printf 'target a64macos\n'; cat si/directives/om2.om seed/ng/sha256.om $PHYSIS_CORE $PHYSIS_OPT $PHYSIS_PROOFS core/physis/examples/conserved_storage.om; } | ~/.local/bin/omc > /tmp/conserved_storage
chmod +x /tmp/conserved_storage && codesign -s - -f /tmp/conserved_storage && /tmp/conserved_storage
```

### 3. Build and Run `Omega Physis Compute` (`hw_writes == 0`, Frozen `WattCBF` Untouched)

```sh
{ printf 'target a64macos\n'; cat si/directives/om2.om apps/omega-wattd/watt_sense.om apps/omega-wattd/watt_cbf.om seed/ng/sha256.om core/physis/verification.om core/physis/lineage.om seed/ng/target/target_desc.om seed/ng/target/isel.om seed/ng/target/sm121_pe.om seed/ng/target/fabric.om seed/ng/physics/pareto_bank.om seed/ng/physics/phys_solver.om apps/omega-wattd/watt_physis.om apps/omega-wattd/gate_watt_physis.om; } | ~/.local/bin/omc > /tmp/gate_watt_physis
chmod +x /tmp/gate_watt_physis && codesign -s - -f /tmp/gate_watt_physis && /tmp/gate_watt_physis
```

### 4. Build and Run M13--M16 Out-of-Process Self-Optimization & Gen 0..3 Compounding Gates

```sh
PHYSIS_SELF="core/physis/self/observe.om core/physis/self/execution_graph.om core/physis/self/cost_model.om core/physis/self/profitability.om core/physis/self/specialize.om core/physis/self/counterfactual.om core/physis/self/discover.om core/physis/self/rollback.om core/physis/self/evaluate.om core/physis/self/promotion.om"

{ printf 'target a64macos\n'; cat core/physis/self/external_breaker_main.om; } | ~/.local/bin/omc > /tmp/phslf_brk
chmod +x /tmp/phslf_brk && codesign -s - -f /tmp/phslf_brk
/tmp/phslf_brk --selftest

{ printf 'target a64macos\n'; cat si/directives/om2.om $PHYSIS_SELF core/physis/self/tests/gate_m14_self_opt.om; } | ~/.local/bin/omc > /tmp/gate_m14
chmod +x /tmp/gate_m14 && codesign -s - -f /tmp/gate_m14
rm -rf /tmp/phslf_ipc && mkdir -p /tmp/phslf_ipc
/tmp/phslf_brk --co-daemon /tmp/phslf_ipc 5 &
/tmp/gate_m14 --ipc-dir /tmp/phslf_ipc

{ printf 'target a64macos\n'; cat si/directives/om2.om $PHYSIS_SELF core/physis/self/tests/gate_m15_compounding.om; } | ~/.local/bin/omc > /tmp/gate_m15
chmod +x /tmp/gate_m15 && codesign -s - -f /tmp/gate_m15
rm -rf /tmp/phslf_ipc15 && mkdir -p /tmp/phslf_ipc15
/tmp/phslf_brk --co-daemon /tmp/phslf_ipc15 4 &
/tmp/gate_m15 --ipc-dir /tmp/phslf_ipc15
```

---

## Honest Scope and Non-Claims

- **Host-verified CPU execution (`hw_writes == 0`):** All M1--M16 gates run deterministically on host CPU (`a64macos`, `a64linux`, `x86linux` cross-compile) with zero sysfs, fan, clock, power-cap, VFIO, or GPU register writes. Host passes are never reported as live GB10 silicon hardware qualification (`gpu_verdict: NOT_RUN`).
- **Domain constants stay in domain adapters:** `core/physis/*.om` and `core/physis/self/*.om` contain zero building-specific temperatures/pressures/regret weights and zero GB10 power/thermal constants (`80,000 mW`, `140,000 mW`, `78,000 mC` live strictly inside `apps/omega-wattd/watt_physis.om`).
- **Frozen production baselines remain unmodified:** `apps/omega-wattd/watt_cbf.om`, `seed/ng/physics/{pareto_bank,phys_solver}.om`, and `apps/si2-live/si2_live_main.om` remain 100% untouched.
- **No unbounded self-modification:** Self-optimization defaults to `PHSLF_MODE_OFF` (`0`), refuses self-acceptance (`rc=76`) when the out-of-process `external_breaker_main` rejects or shares the optimizer PID, refuses optimization below `N_breakeven` (`PHSLF_DECIDE_DO_NOT_OPTIMIZE`), and bounds recursive meta-search to explicit iterative depth stacks (`PHSLF_MAX_REC_DEPTH = 4`, `call_cycles == 0`).

## License

`Apache-2.0 WITH LLVM-exception` (see [license and exception](../../docs/licenses/Apache-2.0-WITH-LLVM-exception.txt) and [notices](../../NOTICE)).
