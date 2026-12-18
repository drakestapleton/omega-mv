# Evidence Receipt: Milestone F3 (`omc` Loop-Invariant `global *` Pool Hoisting, `enlarge` Length Postcondition & Variable-Step Bound BCE)

- **Date:** 2026-12-18
- **Repository:** `omega-mv`
- **Scope:**
  - `host_cpu_spark_a64`: `HOST_VERIFIED` (cold bootstrap from 408-byte `seed/rung0/seed0.hex` -> `seed/out/omc`, 3x3 cross-host bit-exact fixpoint, `gate-simd.sh`, `gate-range.sh` 48/48, `gate-regalloc.sh`, `gate-recursion.sh`, `gate-contracts-v2.sh`)
  - `host_cpu_macos_a64`: `HOST_VERIFIED` (Apple M2 native `seed/out/omc-macos` self-compile fixpoint, `gate-simd.sh a64macos`, `gate-macos-lib.sh`, `gate-contracts-v2.sh a64macos`, 22/22 `bench/omc_perf/run.sh --record F3 --baseline F2`)
  - `qemu_x86_64`: `EXERCISED_EMULATED` (`seed/out/omc-x86_64` self-compile + cross-compile fixpoint, `gate-simd.sh x86linux`, `gate-range.sh`, `gate-regalloc.sh`, `gate-contracts-v2.sh x86linux`)
  - `physical_gb10_gpu`: `NOT_RUN` (host CPU compiler milestone only)

## Changes Implemented in `seed/omc/omc.om`
1. **Loop-invariant `global *` pool `(base, len)` hoisting (`pl_hoist`):** Extended `rg_wscan` with `rg_wtok`/`rg_wrest` to scan loop headers and bodies for `enlarge`, function calls, `libcall`, and pool references; when a loop is call-free and `enlarge`-free, `pl_hoist` hoists the pool `(base, len)` pair via a single `LDP` before the loop header and releases it on loop exit.
2. **Checked `enlarge` length postcondition (`en_rec`/`en_chk`/`en_prov`) & latent `s_end` / `matconst` range fixes:** Recorded constant `enlarge` length requests and promoted `en_ok` only when `if ne er 0 { ret/exit/trap }` proves `er == 0` at function top level (invalidated on any overwrite of `er`). Fixed two pre-existing range bugs uncovered during F3 forensics: (a) `s_end` cleared `dead` before checking `if ne dead 0` for `rg_nrrwn`, and (b) `matconst` inside `save..restore` called `rg_kill` on caller's live `X0..X5` ranges (`rg_insv` guard).
3. **Variable-step monotone `while` bound erasure & `while`-bound induction narrowing:** Added `rg_wmon == 4` for loop-invariant positive register steps (`j = add j step_reg` with proven `step_reg >= 1` and `< 2^63 - 1`), `rg_forb` induction narrowing after `lpcnt`, and unsigned `rg_wul` zero lower bound, collapsing `sieve`'s inner marking loop to 5 instructions with zero `trap3`/`trap4` checks inside both hot loops.

## Cold-Bootstrapped Compiler SHA-256s (3x3 Cross-Host Bit-Exact Fixpoint)
| Artifact | Target | SHA-256 |
| --- | --- | --- |
| `seed/out/omc` | `a64linux` | `1ba8213d993a6630d09efef862bbed5d56fac813788c8c9655f9193314725521` |
| `seed/out/omc-x86_64` | `x86linux` | `fd3850900102fea9852365589ba7f2725a5d33419c7dcb2d20fbd96f7998e48e` |
| `seed/out/omc-macos` | `a64macos` | `9480b6737f0c6fd9c772b464891188ed3e085718cb5c2a36383a5020b626c86f` |

## Apple M2 Benchmark Impact (`bench/omc_perf/run.sh --record F3 --baseline F2`)
| Workload | F2 CPU ms | F3 CPU ms | Speedup | Parity |
| --- | ---: | ---: | ---: | --- |
| `forge:sieve` | 220.00 | 200.00 (180.00 idle) | 1.10x (1.22x idle) | EXACT |
| `forge:strings` | 30.00 | 20.00 | 1.50x | EXACT |
| All 22 workloads (7 Fire + 15 Forge) | - | - | 22/22 PASS | EXACT |

## Positive & Negative Controls Verified
- `pos_f3_pool_hoist_bce` (`rc=0`): verifies hoisted pool `(base, len)`, checked `enlarge` BCE, and variable-step `while` bound erasure.
- `neg_f3_enlarge_in_loop` (`rc=0`): negative control verifying a loop containing `enlarge` does NOT hoist stale `(base, len)`.
- `neg_f3_enlarge_oob_103` (`rc=103`): negative control verifying 1-off OOB after checked `enlarge` still traps `103`.
- `neg_f3_er_overwrite_103` (`rc=103`): negative control verifying overwriting `er = 0` without checking does NOT promote `en_ok` and still traps `103`.
- `neg_f3_varstep_zero_104` (`rc=104`): negative control verifying `step == 0` does NOT erase `bound` and still traps `104`.
