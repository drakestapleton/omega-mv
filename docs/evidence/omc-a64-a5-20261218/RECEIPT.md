# Milestone A5 Receipt: AArch64 `CCMP`, Branchless `CSINC`/`CSEL`, `for`-Bound Erasure, and Fire vs Omega Scoreboard

- **Date (UTC):** 2026-12-18
- **Repository:** `omega-mv` (`seed/omc/omc.om`, `seed/omc/gate-range.sh`, `seed/omc/size-history.tsv`, `seed/out/omc*`)
- **Base commit:** `e9cfa9181339c5cebf475dc3a9be0238b0afd75f` (Milestone A4)
- **Hardware / Execution Scope:**
  - `host_cpu_spark_a64=HOST_VERIFIED` (DGX Spark Linux AArch64: cold bootstrap from 408-byte `seed0.hex`, `diaggen`, 8 `size-record` cases, 4 probes, `gate-range.sh` 34/34, `gate-regalloc.sh`, `gate-params8.sh`, `gate-global-view.sh`)
  - `host_cpu_macos_a64=HOST_VERIFIED` (Apple M2 macOS ARM64: 3rd leg of 3x3 cross-host bit-exact fixpoint + 9-round Fire vs Omega benchmark parity and timing)
  - `qemu_x86_64=EXERCISED_EMULATED` (x86-64 Linux via `qemu-x86_64`: cross-host fixpoint + `gate-range.sh` 34/34 + `gate-regalloc.sh` + `gate-params8.sh` + `gate-global-view.sh`)
  - `physical_gb10_gpu=NOT_RUN` (`XID_DELTA=0` / no GPU opened)

## What Changed in `seed/omc/omc.om`

1. **AArch64 `CCMP` for chained boolean `and` comparisons** (`ccmp_nz`, `ccmp_reg`, `ccmp_ld`, `ccmp_em`, `ccmp_c1`, `ccmp_go`, `ccmp_try`, hooked in `rdval` at `c == 38 && ak == 4`):
   - Lowers chained pure register/immediate integer comparisons (`eq`, `ne`, `lt`, `le`, `gt`, `ge`, both signed and unsigned) into branchless `CMP` + `CCMP` flag chains with exact `nzcv` fail masks.
   - Preserves strict OM-2 evaluation and trap semantics: any non-pure or potentially trapping RHS atomically rolls back (`cur`/`line`/`oc`/`nslot`) and falls back to the general path, and clears `rg_c_oc = 0` so downstream range narrowing never misreads a compound condition.
2. **Branchless `if-conversion` (`CSINC`/`CSEL`)** (`cs_skip`, `cs_end`, `cs_em`, `cs_val`, `cs_em2`, `cs_rhs`, `if_csel`, `global cs_p ulong 4`, hooked in `s_if`):
   - Lowers single-assignment `if <flags>: x = rhs end` (without `else`) into branchless `CSINC` (`x = add x 1` / `CINC`) or `CSEL` (`x = sub x 1`, `x = y`, `x = const`) on both register-allocated and spilled destinations.
   - Restricted strictly to non-trapping `ulong` arithmetic (`add`/`sub`) or pure register/constant moves so signed overflow (`long` trap `101`) is never suppressed.
3. **Proven `for`-loop bound erasure (`rg_fbnd`) & 28-slot `rg_forv` fix**:
   - Extended `rg_forv` from the legacy 18-slot check to all 28 register slots (`if lt kr 28`).
   - Added `rg_fbnd kr n` in `sf_val`: when `c == 255` (loop counter `i` is unmodified in the body), `kr` is loop-invariant (`rg_wmod[kr] == 0`), and range propagation proves `0 <= kr <= n`, the redundant per-iteration `CMP Xi, #n; B.HS trap 4` check is erased while `for` loops without a proven bound still trap `104` and contract violations at call sites still trap `109`.

## Verification Receipts

### 1. Cold Bootstrap & 3x3 Cross-Host Bit-Exact Fixpoint

Command on DGX Spark (`Linux aarch64`):
```sh
timeout --kill-after=10s 120s sh seed/omega-from-seed.sh
```
Result:
- `PASS seed0 408 bytes, rebuilds itself`
- `PASS hex1 776 bytes, born from seed0`
- `PASS asm2 2464 bytes, born from hex1`
- `PASS om4 om4.bin 16200 bytes`
- `PASS diagnostic source identity and generated strings`
- `PASS omc fixpoint 3a0370484792f9f02d2e51e9804966f29cb895a40f231c32a77039783e238b80`
- `SIZE_RECORD PASS cases=8` and 4 names-pass probes `PASS` (`RC=0`)

3x3 cross-host bit-exact fixpoint (`seed/out/omc` on Spark AArch64, `seed/out/omc-x86_64` under `qemu-x86_64`, `seed/out/omc-macos` on Apple M2 macOS) produced byte-identical SHA-256 digests across all 9 build combinations:
- `seed/out/omc` (`a64linux`): `3a0370484792f9f02d2e51e9804966f29cb895a40f231c32a77039783e238b80`
- `seed/out/omc-x86_64` (`x86linux`): `8706f0d8e9bc628aa084eb4ecde4999aea338af48987b709ef68c240e9f7b586`
- `seed/out/omc-macos` (`a64macos`): `819202ae62f391edfe5ac87edb6319f17e27dd1436c013aa26e039c398229e6a`

### 2. Compiler Gate Suites (Positive + Negative Controls)

| Gate | Host / Target | Result |
|---|---|---|
| `seed/omc/gate-range.sh` (34 cases, incl. `pos_a5_ccmp_csel` + 4 A5 negative controls `neg_a5_and_trap_div0=102`, `neg_a5_signed_ovf=101`, `neg_a5_for_bound=104`, `neg_a5_for_req_fail=109`) | Spark AArch64 (`HOST_VERIFIED`) | `GATE-RANGE PASS` (34/34) |
| `seed/omc/gate-range.sh` (34 cases) | `qemu-x86_64` (`EXERCISED_EMULATED`) | `GATE-RANGE PASS` (34/34) |
| `seed/omc/gate-regalloc.sh` (incl. `sim100` 100 live locals + `neg_om1_e12`) | Spark AArch64 + `qemu-x86_64` | `GATE-REGALLOC PASS` |
| `seed/omc/gate-params8.sh` (incl. 4 negative controls) | Spark AArch64 + `qemu-x86_64` | `GATE-PARAMS8 PASS` |
| `seed/omc/gate-global-view.sh` (incl. 7 negative controls) | Spark AArch64 + `qemu-x86_64` | `GATE-GLOBAL-VIEW PASS` |

### 3. Fire vs Omega A5 Benchmark (Apple M2 macOS ARM64, 9-Round Median)

- **Fire compiler:** `justrach/firelang` `0e94cbb` (`firec` SHA-256 `78e5705f62bba987d40734f5a3c88f828470560ebdde4b91e07302d3ecc6136d`)
- **Omega compiler:** `seed/out/omc-macos` (`819202ae62f391edfe5ac87edb6319f17e27dd1436c013aa26e039c398229e6a`)
- **All checksums verified bit-exact between Fire and Omega before timing.**

| Workload | Checksum | Fire (ms) | Omega A5 (ms) | Ratio (Fire/Omega) | Notes |
|---|---:|---:|---:|---:|---|
| W1 `isqrt` (20M, `fsqrt` + int guard) | `854373294` | `20.45` | **`19.48`** | `1.05x` | Omega integer-only baselines: `93.36 ms` bsearch, `64.34 ms` `clz` Newton |
| W2 `ilog10` (10M, `clz`+LUT+`CSEL`) | `108340083` | `31.71` | **`23.58`** | `1.34x` | Omega bsearch baseline: `69.58 ms` |
| W3 N-Queens `N=9` | `352` | `36.32` | **`3.05`** | `11.91x` | Fire uses GMP `nat`; Omega uses native `ulong` |
| W4 Stride-4 loop (20M) | `875517672` | `46.79` | **`35.34`** | `1.32x` | Auto-inlined + range-proved bounds erasure |
| W5 `modexp` (1M) | `371891436` | **`79.24`** | `84.56` | `0.94x` | Fire wins by `1.07x` (64-bit `rem` hot loop) |
| W6 Levenshtein (72 words / 2,556 pairs, 3-row scalar DP) | `554324` | `21.02` | **`20.92`** | `1.005x` | Exact same 3-row scalar DP (`cmp; ccmp; ccmp; cinc` x3, 23-insn inner loop) |
| W6 Levenshtein (64-bit Myers bit-parallel vs Fire `--grid` NEON) | `554324` | `5.95` (`--grid` NEON) | **`4.05`** (portable 64-bit Myers) | `1.47x` | Different algorithm (transparently labeled, 100% portable OM-2) |
| W7 Adler-32 (16 MiB, 8-byte unroll vs Fire scalar / NEON) | `1295265896` | `12.82` (scalar) / `3.31` (NEON) | **`11.76`** (8-byte scalar) / `13.49` (byte) | `1.09x` vs scalar | Fire NEON (`3.31 ms`) wins vs scalar |
