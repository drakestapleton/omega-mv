# Evidence Receipt: Milestone F2 (`omc` Paired `STP`/`LDP` Call Frames, Direct Self-TCO & Associative-Accumulator Recursion)

- **Date:** 2026-12-18
- **Repository:** `omega-mv`
- **Scope:**
  - `host_cpu_spark_a64`: `HOST_VERIFIED` (cold bootstrap from 408-byte `seed/rung0/seed0.hex` -> `seed/out/omc`, 3x3 cross-host bit-exact fixpoint, `gate-simd.sh`, `gate-range.sh` 43/43, `gate-regalloc.sh`, `gate-recursion.sh`, `gate-contracts-v2.sh`)
  - `host_cpu_macos_a64`: `HOST_VERIFIED` (Apple M2 native `seed/out/omc-macos` self-compile fixpoint, `gate-simd.sh a64macos`, `gate-macos-lib.sh`, `gate-contracts-v2.sh a64macos`, 22/22 `bench/omc_perf/run.sh --record F2 --baseline F1`)
  - `qemu_x86_64`: `EXERCISED_EMULATED` (`seed/out/omc-x86_64` self-compile + cross-compile fixpoint, `gate-simd.sh x86linux`, `gate-range.sh`, `gate-regalloc.sh`, `gate-contracts-v2.sh x86linux`)
  - `physical_gb10_gpu`: `NOT_RUN` (host CPU compiler milestone only)

## Changes Implemented in `seed/omc/omc.om`
1. **Paired `STP`/`LDP` call-frame save/restore (OM-2 AArch64):** Added `stpldp` and `rest_lo` so OM-2 `save`/`restore` emit paired 64-bit `STP`/`LDP` instructions for consecutive GPR slots and `X30`/`X29` while preserving OM-1 bit-exact `om4` fixpoint parity.
2. **Direct self-tail-call elimination (`s_tco`):** Lowered `ret self(args...)` in frameless OM-2 AArch64 scalar functions directly into parallel argument reload + `B fstart` (O(1) stack depth, verified at 2,000,000 recursive depth).
3. **Associative-accumulator binary self-recursion (`f2_scan`/`f2_emit`):** Lowered single-argument additive binary recurrences (`if lt/le n K { ret n|C }; ret add f(sub n A) f(sub n B)`) into a fast-path zero-frame base check, single-prologue `X25`/`X26`/`X30` frame with stack-floor trap `106`, 1-level leaf-call shortcut, and accumulator loop (wrapping `ADD` for `ulong`, trapping `ADDS` + `B.VS` `101` for signed `long`).

## Cold-Bootstrapped Compiler SHA-256s (3x3 Cross-Host Bit-Exact Fixpoint)
| Artifact | Target | SHA-256 |
| --- | --- | --- |
| `seed/out/omc` | `a64linux` | `a80754069145bc9b34bfaabf1b8afaa6b06c5585baeb6ac7fa7b392e241c0dac` |
| `seed/out/omc-x86_64` | `x86linux` | `f76f064309bb095c95959ff15462ed4d8aac848684e4f5a91be932ebd33eef66` |
| `seed/out/omc-macos` | `a64macos` | `5d6ee34b202bd3d0b16ebfe91f6f26ffa77c3ae9a796be6beb1673858e0d8e00` |

## Apple M2 Benchmark Impact (`bench/omc_perf/run.sh --record F2 --baseline F1`)
| Workload | F1 CPU ms | F2 CPU ms | Speedup | Parity |
| --- | ---: | ---: | ---: | --- |
| `forge:fibonacci` | 330.00 | 240.00 | 1.38x | EXACT |
| `fire:w3_queens9` (wall) | 9.45 | 3.44 | 2.75x | EXACT |
| `fire:w7_adler_neon` (self) | 3.84 | 1.97 | 1.95x | EXACT |
| `fire:w6_lev_myers` (self) | 5.87 | 4.08 | 1.44x | EXACT |
| All 22 workloads (7 Fire + 15 Forge) | - | - | 22/22 PASS | EXACT |

## Positive & Negative Controls Verified
- `pos_f2_tco` (`rc=0`) and `pos_f2_tco_deep` (`rc=0`, 2,000,000 tail calls on AArch64): verifies O(1) stack tail-call elimination and parallel parameter swap.
- `pos_f2_arec` (`rc=0`): verifies `ulong`, signed `long` (including negative base case `-5`), and constant-base recurrences.
- `neg_f2_arec_ovf_101` (`rc=101`): negative control verifying signed `long` overflow still traps `101`.
- `neg_f2_arec_stk_106` (`rc=106`): negative control verifying deep stack exhaustion still traps `106`.
