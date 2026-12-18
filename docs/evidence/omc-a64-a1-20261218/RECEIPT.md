# Milestone A1 Receipt: AArch64 Fast Constant/Bounded Div/Rem and Range Propagation v2

- Date: 2026-12-18
- Repository: `omega-mv` (`seed/omc/omc.om`, `seed/omc/gate-range.sh`, `seed/out/omc*`)
- Hardware Scope: `HOST_VERIFIED` (Apple M2 ARM64 macOS + DGX Spark Grace AArch64 Linux), `EXERCISED_EMULATED` (`qemu-x86_64`), `physical_gb10_gpu=NOT_RUN`

## What Changed

1. **AArch64 Fast Constant & Bounded `div`/`rem` Lowering (OM-2)**:
   - `d == 1`: `MOV` / `MOV #0`.
   - Bounded `rem` (`0 <= a < d` -> `MOV`; `0 <= a < 2*d` -> `SUBS` + `CSEL HS`, plus variable-divisor `0 <= a + b < 2*n` -> 2-cycle `SUBS` + `CSEL HS`).
   - Power-of-2 constant `div`/`rem`: single `LSR` / `AND #(2^k-1)` for unsigned or range-proved non-negative signed operands; 5-instruction shift-add-sub for general signed operands.
   - Non-power-of-2 constant `div`/`rem`: Warren magic multiplier (`SMULH`/`UMULH` + shift/add-ind + `MSUB`), zero `SDIV`/`UDIV` emitted for constant positive divisors.
2. **Solver-Free Local Range Propagation v2 (`rg_*`)**:
   - Inter-variable unsigned `lt`/`le` narrowing (`rg_nrrw`), `ulong` addition intervals + double-bound tag `rg_dbl`, variable `rem` range (`0 <= rem a b < b`), signed multiply overflow erasure (`rg_mulok` skips `SMULH/CMP/B.NE` when bounds fit in `[-2^63, 2^63-1]`), and positive constant `+k` stride loop bound tightening (`rg_wstpt` erases all 4 unrolled bounds checks in `adler64` for `N=65536` while preserving trap `103` on `N=65535`).

## Verification Gates

| Gate | Host / Target | Result |
| --- | --- | --- |
| Cold bootstrap `sh seed/omega-from-seed.sh` (`seed0 -> hex1 -> asm2 -> om4 -> omc` + `diaggen` + `SIZE_RECORD PASS cases=8`) | DGX Spark Grace AArch64 Linux | PASS (`RC=0`) |
| 3x3 cross-host self-hosting fixpoint (`a64linux`, `x86linux`, `a64macos`) | Spark + `qemu-x86_64` + Apple M2 | PASS (bit-exact across all 3 hosts) |
| `sh seed/omc/gate-range.sh seed/out/omc` (19 positive & negative controls) | Spark AArch64 + `qemu-x86_64` | PASS (19/19) |
| `sh seed/omc/gate-regalloc.sh seed/out/omc` | Spark AArch64 + `qemu-x86_64` | PASS |
| `sh seed/omc/gate-params8.sh seed/out/omc` | Spark AArch64 + `qemu-x86_64` | PASS |
| `sh seed/omc/gate-global-view.sh seed/out/omc` | Spark AArch64 + `qemu-x86_64` | PASS |

## Verified Compiler SHA-256

- `seed/out/omc` (`a64linux`): `38df93d9e4ce4903be51bd584a6568ea874f09ce7dc9c88fc1afa5afd10cdb09`
- `seed/out/omc-x86_64` (`x86linux`): `80ca6e77ca2fc29daf71589d25d858a34de4d89cec9d0b8773b89efdc63624e1`
- `seed/out/omc-macos` (`a64macos`): `18d7c2edb3c892f0e6abe40e46936c8e798edbf619989b6a39dff27b26d5b2dc`

## Apple M2 Head-to-Head Delta (A1 vs M1 vs Fire v0.0.3.5 `0e94cbb`, 7-run median)

| Workload | Fire (ms) | Omega M1 (ms) | Omega A1 (ms) | A1 Speedup vs M1 | Bit-Exact Output |
| --- | ---: | ---: | ---: | ---: | --- |
| `W1 isqrt (5M)` | 18.97 | 94.62 | 85.93 | 1.10x | `854373294` |
| `W2 ilog10 (10M)` | 28.87 | 61.72 | 64.53 | 0.96x | `108340083` |
| `W3 queens(9)` | 35.69 | 3.33 | 4.19 | 0.80x | `352` |
| `W4 stride (20M)` | 46.48 | 136.48 | 84.22 | 1.62x | `875517672` |
| `W5 modexp (1M)` | 76.60 | 81.62 | 81.51 | 1.00x | `371891436` |
| `W6 Levenshtein (2,556 pairs)` | 21.02 (scalar) | 91.50 | 91.15 | 1.00x | `554324` |
| `W7 Adler-32 (64 MiB/pass)` | 12.82 | 29.50 | 23.66 | 1.25x | `1295265896` |
