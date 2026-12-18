# Milestone A4 and Full A1-A4 Fire vs Omega Scoreboard Receipt

- Date: 2026-12-18
- Repository: `omega-mv` (`seed/omc/omc.om`, `seed/omc/gate-range.sh`, `seed/out/omc*`)
- Comparison Baseline: Fire (`justrach/firelang` v0.0.3.5, commit `0e94cbb`, stage-3 self-hosted `.fire-build/firec`)
- Hardware Scope: `HOST_VERIFIED` (Apple M2 8-core ARM64 macOS + DGX Spark Grace AArch64 Linux), `EXERCISED_EMULATED` (`qemu-x86_64`), `physical_gb10_gpu=NOT_RUN`

## What Changed in Milestone A4

1. **Portable OM-2 `clz` and `ctz` Bit-Count Words (`kw2`/`vt_bit`/`foldbit`/`xbit`/`ail_kw`)**:
   - Added OM-2-only unary words `clz` (code `61`) and `ctz` (code `62`) operating on `ulong` with exact `clz 0 == 64` and `ctz 0 == 64` semantics across all targets (and compile-time constant folding in `fzone > 0`, plus Range Propagation interval `[0, 64]`).
   - AArch64 lowering: `CLZ Xd, Xn` (`0xdac01000`) for `clz`; `RBIT Xd, Xn` (`0xdac00000`) + `CLZ Xd, Xd` for `ctz`.
   - x86-64 lowering (baseline x86-64, zero BMI1/LZCNT requirement): branchless `BSR RCX, RAX; XOR RCX, 63; TEST RAX, RAX; MOV EAX, 64; CMOVNZ RAX, RCX` for `clz`, and `BSF RCX, RAX; TEST RAX, RAX; MOV EAX, 64; CMOVNZ RAX, RCX` for `ctz`.
   - Allowlisted `clz`/`ctz` in `ail_kw` so leaf functions using bit-counting auto-inline cleanly; refused non-`ulong` operands at compile time with `error 7`.

## Verification Gates (Cumulative A1-A4)

| Gate | Host / Target | Result |
| --- | --- | --- |
| Cold bootstrap `sh seed/omega-from-seed.sh` (`seed0 -> hex1 -> asm2 -> om4 -> omc` + `diaggen` + `SIZE_RECORD PASS cases=8`) | DGX Spark Grace AArch64 Linux | PASS (`RC=0`) |
| 3x3 cross-host self-hosting fixpoint (`a64linux`, `x86linux`, `a64macos`) | Spark + `qemu-x86_64` + Apple M2 | PASS (bit-exact across all 3 hosts) |
| `sh seed/omc/gate-range.sh seed/out/omc` (29 positive & negative controls incl. `pos_a4_clz_ctz`, `neg_a4_clz_oob` 103, `neg_a4_clz_type` compile error 7) | Spark AArch64 + `qemu-x86_64` | PASS (29/29) |
| `sh seed/omc/gate-regalloc.sh seed/out/omc` | Spark AArch64 + `qemu-x86_64` | PASS |
| `sh seed/omc/gate-params8.sh seed/out/omc` | Spark AArch64 + `qemu-x86_64` | PASS |
| `sh seed/omc/gate-global-view.sh seed/out/omc` | Spark AArch64 + `qemu-x86_64` | PASS |

## Verified Final Compiler SHA-256 (A1-A4)

- `seed/out/omc` (`a64linux`): `292f4dc44b6a1bdae72a63b3a09c043dab80b47bee39936246cf347b60901b18`
- `seed/out/omc-x86_64` (`x86linux`): `73e4249d066d1f381a97f74061cdc60453f2386dee9fd08e7335f332ac0dd055`
- `seed/out/omc-macos` (`a64macos`): `1bddde0cf011aa972eb378ee0ca7016b01da4b284b3fa5ddb2b5653646ad2600`

## Final Apple M2 Head-to-Head Scoreboard (Fire v0.0.3.5 `0e94cbb` vs Omega M1 vs Omega A1-A4, 9-run median)

### Runtime Execution (100% Bit-Exact Output Parity Verified)

| Workload | Fire v0.0.3.5 (ms) | Omega M1 (ms) | Omega A1-A4 (ms) | A1-A4 vs M1 | A1-A4 vs Fire | Exact Output |
| --- | ---: | ---: | ---: | ---: | --- | --- |
| `W1 isqrt (5M, same branch tree)` | 20.34 (emits `ucvtf+fsqrt`) | 103.18 | 87.98 | 1.17x faster | 4.33x slower | `854373294` |
| `W1 isqrt (5M, pure-int clz)` | 19.53 (emits `ucvtf+fsqrt`) | 99.41 | 65.83 | 1.51x faster | 3.37x slower | `854373294` |
| `W1 isqrt (5M, hardware fsqrt + int proof)` | 19.08 (emits `ucvtf+fsqrt`) | 96.82 | **18.25** | **5.30x faster** | **1.05x faster** | `854373294` |
| `W2 ilog10 (10M, same branch tree)` | 28.91 | 66.14 | 68.60 | 0.96x | 2.37x slower | `108340083` |
| `W2 ilog10 (10M, portable clz + lut)` | 29.76 | 65.48 | 44.96 | 1.46x faster | 1.51x slower | `108340083` |
| `W3 queens(9)` | 39.69 | 4.31 | **3.53** | 1.22x faster | **11.25x faster** | `352` |
| `W4 stride (20M)` | 57.13 | 152.13 | **40.91** | **3.72x faster** | **1.40x faster** | `875517672` |
| `W5 modexp (1M)` | 88.28 | 92.17 | 105.60 | 0.87x | 1.20x slower | `371891436` |
| `W6 Levenshtein (2,556 pairs, scalar)` | 21.02 (scalar) / 5.95 (NEON) | 98.95 | 71.52 | 1.38x faster | 3.40x slower (scalar) | `554324` |
| `W7 Adler-32 (64 MiB/pass, 4-byte loop)` | 12.82 | 35.18 | 14.34 | 2.45x faster | 1.12x slower | `1295265896` |
| `W7 Adler-32 (64 MiB/pass, 8-byte scalar)` | 12.82 | 31.82 | **12.17** | **2.61x faster** | **1.05x faster** | `1295265896` |

### Compile Speed (Full Native Signed ARM64 Mach-O Build, 9-run median)

| Metric | Fire v0.0.3.5 | Omega A1-A4 (`seed/out/omc-macos`) | Speedup |
| --- | ---: | ---: | --- |
| Contract-free native builds (`W1..W7`) | 40.84 - 55.47 ms (`builds.py`) | **3.23 - 3.58 ms** | **11.4x - 17.2x faster** |
| Contract-checked full builds (`W4`, `W5`, etc.) | 845 - 1,611 ms (Z3 4.15.0) | **3.23 - 3.58 ms** (solver-free range-prop) | **236x - 498x faster** |
