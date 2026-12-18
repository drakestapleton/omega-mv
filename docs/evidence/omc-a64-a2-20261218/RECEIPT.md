# Milestone A2 Receipt: 20-24 GPR Callee-Saved Regalloc, Global Pinning on macOS, Dead-Move Elimination, and Loop Bound Erasure

- Date: 2026-12-18
- Repository: `omega-mv` (`seed/omc/omc.om`, `seed/omc/gate-range.sh`, `seed/out/omc*`)
- Hardware Scope: `HOST_VERIFIED` (Apple M2 ARM64 macOS + DGX Spark Grace AArch64 Linux), `EXERCISED_EMULATED` (`qemu-x86_64`), `physical_gb10_gpu=NOT_RUN`

## What Changed

1. **20-24 GPR AArch64 Callee-Saved Register Allocator (`poolc`/`regidx`/`sp_pro`/`epi`/`save`/`loadarg`/`restore`/`scrub`)**:
   - Extended OM-2 AArch64 integer register pool from 16 caller-saved GPRs (`X0..X6, X8..X15, X17`) up to 24 GPRs by allocating unpinned callee-saved `X26..X19` (strictly preserving `X18` on Darwin/UEFI, `X27`, `X28`, `X29`, `X30`, and keeping float-twin functions on `0..15` so `V16..V31` never overflows).
   - Zero extra prologue/epilogue overhead on small functions (`cs_n == 0`); across `BL` calls, `save`/`restore` skips spilling callee-saved registers and `loadarg` passes them directly via `MOV`.
   - Bumped `rg_*` interval tables from `18 -> 28` slots so `X19..X26` receive full Range Propagation v2 tracking.
2. **Global Base Pinning on `a64macos` (`pinset`/`pinlo`/`om2cg`/`meof`)**:
   - Enabled `pinset` on `a64macos` starting at `X19` (NEVER touching Darwin platform register `X18`), using `mataddr` for pinned pool bases (`pina=1`) and loading pins once in `meof` before `BL main`.
   - Capped pins at `X18..X22` (`a64linux`) / `X19..X22` (`a64macos`) so `X23..X26` are always available for callee-saved locals; skipped pinning 1-element scalars and 1-instruction `MOVZ` lengths.
3. **Dead-Move Elimination (`recl`) and Loop Bound Optimizations (`s_while`/`sf_val`)**:
   - Skipped redundant `recl` temp-to-base `MOV` copies on AArch64 OM-2 when `npar + nslot < a_rmax - 2` (matching x86-64 behavior).
   - Added `rg_wbnd` to erase provably non-trapping `while bound K` counters when `ceil((lim - p0) / step) <= K` (verified with `bound 16384` PASS vs `bound 16383` trap `104`).
   - Clamped `for` induction variable `i` to `[0, bound - 1]` in `sf_val` (erasing `dp[j]` bounds checks inside `for j ulong alen bound 1024` while trapping `103` on smaller arrays) and reused unmutated `i` for the bound compare (freeing 1 register and 2 instructions per `for` loop).

## Verification Gates

| Gate | Host / Target | Result |
| --- | --- | --- |
| Cold bootstrap `sh seed/omega-from-seed.sh` (`seed0 -> hex1 -> asm2 -> om4 -> omc` + `diaggen` + `SIZE_RECORD PASS cases=8`) | DGX Spark Grace AArch64 Linux | PASS (`RC=0`) |
| 3x3 cross-host self-hosting fixpoint (`a64linux`, `x86linux`, `a64macos`) | Spark + `qemu-x86_64` + Apple M2 | PASS (bit-exact across all 3 hosts) |
| `sh seed/omc/gate-range.sh seed/out/omc` (22 positive & negative controls) | Spark AArch64 + `qemu-x86_64` | PASS (22/22) |
| `sh seed/omc/gate-regalloc.sh seed/out/omc` | Spark AArch64 + `qemu-x86_64` | PASS |
| `sh seed/omc/gate-params8.sh seed/out/omc` | Spark AArch64 + `qemu-x86_64` | PASS |
| `sh seed/omc/gate-global-view.sh seed/out/omc` | Spark AArch64 + `qemu-x86_64` | PASS |
| `sh seed/omc/gate-pools.sh seed/out/omc` subtests 1..10 (`g4` pinning `{x18 x19 x20 x21}`) | Spark AArch64 | PASS (1..10; subtest 11 is unrelated pre-existing `enlarge-users.txt` scan) |

## Verified Compiler SHA-256

- `seed/out/omc` (`a64linux`): `43a949eda08c67c016c0a834c76f824d604e49a01a0caae9909ca13f76de5d5b`
- `seed/out/omc-x86_64` (`x86linux`): `03f5150f7308b0fbbaf1811f777c0d4b7fad020e9dddbadf24fb54adda333079`
- `seed/out/omc-macos` (`a64macos`): `8d0c6e52ce0d5ea22b8455e4012b25a3e0c1fdd716644173ba880c11c2c7fc85`

## Apple M2 Head-to-Head Delta (A2 vs A1 vs M1 vs Fire v0.0.3.5 `0e94cbb`)

| Workload | Fire (ms) | Omega M1 (ms) | Omega A1 (ms) | Omega A2 (ms) | A2 Speedup vs M1 | Bit-Exact Output |
| --- | ---: | ---: | ---: | ---: | ---: | --- |
| `W6 Levenshtein (2,556 pairs)` | 21.02 (scalar) | 91.50 | 87.89 | 63.52 | 1.44x | `554324` |
| `W7 Adler-32 (64 MiB/pass)` | 12.82 | 29.50 | 22.91 | 13.58 | 2.17x | `1295265896` |
