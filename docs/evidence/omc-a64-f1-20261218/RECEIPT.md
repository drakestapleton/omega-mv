# Evidence Receipt: Milestone F1 (`omc` Float/Vector Callee-Saved Regalloc, `sp_tlhs`/`pinset` Cleanup & `for`-Step Vector BCE)

- **Date:** 2026-12-18
- **Repository:** `omega-mv`
- **Scope:**
  - `host_cpu_spark_a64`: `HOST_VERIFIED` (cold bootstrap from 408-byte `seed/rung0/seed0.hex` -> `seed/out/omc`, 3x3 cross-host bit-exact fixpoint, `gate-simd.sh`, `gate-range.sh`, `gate-regalloc.sh`, `gate-recursion.sh`, `gate-contracts-v2.sh`, `omegese.om` + `omega_emit.om` + `checker2` rebuild)
  - `host_cpu_macos_a64`: `HOST_VERIFIED` (Apple M2 native `seed/out/omc-macos` self-compile fixpoint, `gate-simd.sh a64macos`, `gate-macos-lib.sh`, `gate-contracts-v2.sh a64macos`, 22/22 `bench/omc_perf/run.sh --record F1 --baseline A9`)
  - `qemu_x86_64`: `EXERCISED_EMULATED` (`seed/out/omc-x86_64` self-compile + cross-compile fixpoint, `gate-simd.sh x86linux`, `gate-regalloc.sh`, `gate-contracts-v2.sh x86linux`)
  - `physical_gb10_gpu`: `NOT_RUN` (host CPU compiler milestone only)

## Changes Implemented in `seed/omc/omc.om`
1. **Callee-saved float/vector twin registers (`V8..V15`):** Extended `vtw` to map pool slots `16..23` to `V8..V15`, unlocked `a_csmax` for float/vector functions (keeping conservative `cs_n = 0` only when a function mixes 128-bit vectors with external C `libcall`), saved/restored full 128-bit `Q8..Q(7+cs_n)` in `sp_pro`/`epi`, handled high-slot float arguments in `loadarg`, and preserved live `V8..V15` in `scrub`.
2. **Spill threshold & global pinning tuning:** Replaced hardcoded AArch64 `sp_tlhs` spill ceiling `12` with `a_rmax - 3` (or `a_rmax - 4` for `sp_mop > 10`), tightened `sp_need` to `a_rmax - 3` (`sp_mop <= 10`) / `a_rmax - 5` (`sp_mop > 10`), switched OM-2 `pinset` to base-only pinning so `ma`/`mb`/`mc` all pin cleanly without wasting registers on proven lengths, added 1-instruction `ADD Xr, X28/X27, #off` in `mataddr` for offsets `<= 4095`, and fixed `canail` auto-inline register headroom to account for callee parameter count (`np`).
3. **Affine-step `for`-loop vector BCE:** Added `rg_wcnt` single-step tracking in `rg_wmln` and exact `[init, init + (k - 1) * step]` induction bounds in `rg_forn`, erasing inner `vload`/`vstore` bounds checks in `matmul_neon` while trapping `103` on 1-off OOB and multi-increment negative controls.

## Cold-Bootstrapped Compiler SHA-256s (3x3 Cross-Host Bit-Exact Fixpoint)
| Artifact | Target | SHA-256 |
| --- | --- | --- |
| `seed/out/omc` | `a64linux` | `71df4d310a7cd57b4f203d6f060892ba8eda0ecbd614e2a03dba8fbfcd15f35f` |
| `seed/out/omc-x86_64` | `x86linux` | `8fb2b4e8be9f781b0abfb41898a0a6274df02b80a778d123a0bfdc601505af80` |
| `seed/out/omc-macos` | `a64macos` | `a6524f8d7789a3fada8a09f3bd3238b2bb0fe4da1c66e7707a1ceae4cc8d3ab9` |

## Apple M2 Benchmark Impact (`bench/omc_perf/run.sh --record F1 --baseline A9`)
| Workload | A9 CPU ms | F1 CPU ms | Speedup | Parity |
| --- | ---: | ---: | ---: | --- |
| `forge:mandelbrot` | 2350.00 | 920.00 | 2.55x | EXACT |
| `forge:matmul_neon` | 320.00 | 150.00 | 2.13x | EXACT |
| `forge:nbody` | 650.00 | 310.00 | 2.10x | EXACT |
| `forge:matmul` | 460.00 | 340.00 | 1.35x | EXACT |
| All 22 workloads (7 Fire + 15 Forge) | - | - | 22/22 PASS | EXACT |

## Positive & Negative Controls Verified
- `f1_callee_saved_fp_vec_call` (`rc=0`): verifies `Q8..Q15` 128-bit preservation across float-clobbering calls and high-slot float argument passing.
- `f1_for_step_vec_bce` (`rc=0`): verifies `for` affine-step `vload`/`vstore` BCE.
- `neg_f1_for_step_oob_1` (`rc=103`): negative control verifying 1-off vector OOB still traps `103`.
- `neg_f1_for_double_step_oob` (`rc=103`): negative control verifying double-step loop body does not erase bounds check and traps `103`.
- All existing compiler gates: `gate-simd.sh` (a64linux, a64macos, x86linux), `gate-range.sh`, `gate-regalloc.sh`, `gate-recursion.sh`, `gate-macos-lib.sh`, `gate-contracts-v2.sh` (a64linux, a64macos, x86linux).
