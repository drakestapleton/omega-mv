# Realizer Rung 2 Receipt: Split-Class Racing Lowerer (`RACE` Stage, CPU-Only)

**What this unlocks:** Before committing a kernel to production, `realizer/race/race_harness` compiles and races candidate lowerers on real DGX Spark Grace CPU silicon in isolated copy-on-write forks, enforces bit-exact FIPS 180-4 SHA-256 parity across every valid arm, catches and quarantines 1-bit mutants before selection, blocks PE JIT on dynamic text corpora by policy, and fuses winning kernels into a single zero-FFI static AArch64 ELF beating scalar on both workload classes.

- **Date:** 2026-12-18
- **Repository / Worktree:** `omega-mv` (branch `swarm-r2-race-8123ee9a`, base commit `aa3b64132`)
- **Scope:** CPU-only (`realizer/race/*`, `docs/evidence/realizer-r2-20261218/*`). No GPU opened, live `:18080` untouched, `~/handoffs/BOARD.md` untouched, `realizer/src/` untouched.
- **License:** `Apache-2.0 WITH LLVM-exception`
- **Host:** `spark-b87b` (`Linux 7.0.0-1019-nvidia #19~24.04.2-Ubuntu SMP PREEMPT_DYNAMIC aarch64`, 20 cores: `10x Cortex-X925 + 10x Cortex-A725`)
- **Power telemetry:** `POWER_SENSOR=UNAVAILABLE` (`/sys/class/hwmon/hwmon0..2` expose `temp*_input` only; no `power*_input` or `/sys/class/powercap` RAPL interface). All timing values are honest `monons` active/wall nanoseconds (1 warmup + 9 timed passes, `med9`). Zero fabricated watts or joules.
- **Timing pinning:** Single-core Workload A arms and `B1_SCALAR` pinned to `X925` core 5 (`cpuset 236` in launcher fork child before `execprog`, or in-process for `A1_SCALAR`/`B1_SCALAR`). `B3_SPARK_20CORE` pins each shard worker `w` to core `w` (`0..19`).

## Toolchain and Input SHA-256s

| Artifact | Size (B) | SHA-256 | Dynamic Section |
| --- | ---: | --- | --- |
| `/home/drakestapleton/omega-mv/seed/out/omc` | - | `2c13a7631353cddd95a52185333657c8fd03156db0cca6d4e834ce55c4ec9186` | - |
| `/home/drakestapleton/omega-fleet/bin/ng` | - | `f94bd71669ee2c763c1697be4a47d9db51a8d6aabd2f196c2eee77b9c39405fb` | - |
| `ngas` (built from `seed/ng/ngas.units`) | - | `142ce78219f451c432d0fed87bce45f7e49045ce2756a855f30a4775a56589ca` | - |
| `ngcheck` (built from `seed/ng/ngcheck.units`) | - | `6b30f8c2ebfb9ea19c95db5bf75d53e1937b3a37a711053c66bb411126d3a50a` | - |
| `cortex.rzl` (read-only copy, `50,209` `CXLOG001` records) | `96,696,853` | `31f6d74c9d70ab288739c3e06f8e553a0f6ae7324b5693b5584ad0f3b92c87f8` | data |
| `build/race_harness` | `134,636` | `f086b2b732bc6bf4accc6510948040b0886d264d2940f57619a400fec48c293f` | none (static ELF64) |
| `work/a_pe.bin` (`WEIGHT_RAM_BYTES=0`) | `25,932` | `7f965c20085a6012a3018b4adb3148259c4450029959c5127b9759dbcb20b691` | none (static ELF64) |
| `work/a_neon.bin` (`@ng opt` + `@ng a64`) | `7,572` | `d4ba095c01f1efd26dcb28c987a6346a14fbe57a3aa905d862cb047e08bc27e2` | none (static ELF64) |
| `work/a_neon_noopt.bin` (`@ng a64`, no `@ng opt`) | `7,552` | `f1488d04d575850e5c2201986d41cb85669a0e69f3ce7a06be02bbbab7162e04` | none (static ELF64) |
| `work/realizer_r2_fused` (`A2_PE_JIT_0BRAM` + `B3_SPARK_20CORE`) | `40,468` | `48ae5e292da9cb01439604e8af4ae1ade6e6dae2bf6c1d2a7096f67ced8135c1` | none (static ELF64) |

## Workload A: Static Quantized Matvec (`300x64 x 2000 = 38.4M` int32 MACs + FIPS 180-4 SHA-256)

Reference digest over `2,400,000` little-endian score bytes (`2000 * 300 * 4 B`):
`5ad371530988e14825bebb8d2b4ef1c74b923e2a8766d447a934dcb2079e6882`

Exact IEEE-754 f32 note: `rm_x` lies in `[-127, 128]` and `rm_w` lies in `[-63, 64]`, so `max |dot64| = 524,288 << 2^24 = 16,777,216`. Every `vec f32 4` `FMLA.4S` lane accumulation is exact to int32 arithmetic.

| Arm | `med9_ns` | Speedup vs Scalar | `compile_us` | `WEIGHT_RAM_B` | SHA-256 Parity | Notes |
| --- | ---: | ---: | ---: | ---: | --- | --- |
| `A1_SCALAR` | `34,898,860` | `1.00x` | `0` | `256` | `REF` | In-process baseline on core 5 |
| `A2_PE_JIT_0BRAM` | `25,408,265` | `1.37x` | `3,342` | `0` | `BIT_EXACT_SHA256` | `src_bytes=14900 pruned_zero=1 strength_red=1 baked_imm=62` |
| `A3_NG_NEON_OPT` | `24,544,032` | `1.42x` | `2,844` | `256` (global `@g0`) | `BIT_EXACT_SHA256` | `ngcheck ACCEPT ecaec253...` (`ngas+ngcheck+opt+a64`) |
| `A3_NG_NEON_NO` | `21,228,062` | `1.64x` | `748` (`a64` only) | `256` (global `@g0`) | `BIT_EXACT_SHA256` | Fastest standalone Workload A arm; skips `@ng opt` |

### Machine Code & `@ng opt` Finding

- `ngcheck`: `ACCEPT ecaec2535dab836d55d3d12912c83b8e7ea0e1502734b93b1ea9d5f48d144899 fns=6 blocks=71 ops=1005`
- `ng @ng opt-count`: `opt fns=6 loops=20 inloop=525->466 phi=0 bce=45 hoisted=33 merged=2 rotated=20 preheaders=1`
- Disassembly (`objdump -b binary -m aarch64 -D --start-address=0xb0`): both `a_neon.bin` and `a_neon_noopt.bin` contain `16` `fmla v*.4s, v*.4s, v*.4s` instructions, `32` `ldr q*` instructions, and `1` `dup v0.4s, v0.s[0]` instruction, with zero dynamic section.
- **Real regression isolated:** `@ng opt` was slower (`24.54 ms` vs `21.23 ms` without `@ng opt`). Disassembly showed `@ng opt` hoisted 16 constant indices into GPRs, increasing register pressure so `gaddr @g0` was spilled to `[sp, #48]` and reloaded `ldr x16, [sp, #48]` 16 times per row (`9.6M` extra stack loads over `2000 x 300` rows). Both binaries also showed `v31` aliasing on the first 4 FMAs before using `v1..v4` cleanly on the remaining 12 FMAs.

## Workload B: Dynamic Cortex Search/Hash Loop (`CXLOG001`, 20 Shards, NO PE JIT)

Corpus: `cortex.rzl` (`50,209` records, `96,696,853` bytes). Byte-weighted heterogeneous shards (`min(rlen, 4096) + 64`, `X925:A725 = 200:100`, cores `5..9,15..19` vs `0..4,10..14`). Case-insensitive dynamic search for `cortex`, `laminar`, `omega`, `evidentia` + CRC-32C + FNV-1a + per-shard FIPS 180-4 SHA-256 + deterministic 20-shard fold.

Reference digest (`hits=14694`):
`30d205385f7bd715b0823823ad046dd0f0217f61537d5df1e9ec2b91aa898201`

| Arm | `med9_ns` | Speedup vs Scalar | Hits | SHA-256 Parity | Notes |
| --- | ---: | ---: | ---: | --- | --- |
| `POLICY_B_PE_JIT` | - | - | - | `REFUSED_CLASS_POLICY` | Dynamic text corpus; PE JIT forbidden |
| `B1_SCALAR` | `768,206,602` | `1.00x` | `14,694` | `REF` | Single-core X925 sequential scan (core 5) |
| `B3_SPARK_20CORE` | `138,537,827` | `5.55x` | `14,694` | `BIT_EXACT_SHA256` | 20-core Grace CoW fork/pipe worker shard scan |
| `B2_NG_OPT_A64` | - | - | - | `NOT_RUN` | See honest `NOT_RUN` notes below |

## Negative Controls (`ADMIT` 1-Bit Mutant Quarantine)

Both mutants executed in isolated CoW forks and were rejected before winner selection:

- `ADMIT_MUTANT_A` (`w[0] xor 1`): `sha256=6e9a8024939237eb49c8f4934e29c1b81403856d8425e44fe1366c217ffbaf4f` -> `QUARANTINED_AND_REJECTED (1-bit weight flip caught!)`
- `ADMIT_MUTANT_B` (query token 0 byte 0 `'c' xor 1`): `hits=11439 sha256=235128dab188fab8af2fa1e747b2cb6d4a3eae6bd86e23f3b8f2ae7a2d35fc5a` -> `QUARANTINED_AND_REJECTED (1-bit query flip caught!)`

## Fused Zero-FFI Binary (`work/realizer_r2_fused`)

- Emitted directly by `race_harness`, compiled by `omc` (`40,468` bytes, static ELF64 AArch64, `There is no dynamic section in this file.`).
- Pairs `A2_PE_JIT_0BRAM` (`WEIGHT_RAM_BYTES=0`) + `B3_SPARK_20CORE` (the fastest `omc`-compatible winning pair).
- `FUSED_A`: `med9_ns=25,321,448` (`1.38x` vs `A1_SCALAR`), `sha256=5ad371530988e14825bebb8d2b4ef1c74b923e2a8766d447a934dcb2079e6882`, `BIT_EXACT_SHA256`
- `FUSED_B`: `med9_ns=132,483,779` (`5.80x` vs `B1_SCALAR`), `sha256=30d205385f7bd715b0823823ad046dd0f0217f61537d5df1e9ec2b91aa898201`, `BIT_EXACT_SHA256`
- `FUSED_VERIFY`: `BIT_EXACT_SHA256_BOTH_WORKLOADS (zero-FFI static ELF)`

## Static Inspection (`omega-inspector scan`)

- `realizer/race/race_cortex_scan.om`: `verdict=CLEAN`, `rc=0`, `functions=23`, `unbounded_while=0`, `nested_new=0`, `spill_regs=0`, `param_over6=0`, `call_cycles=0`
- `realizer/race/race_harness.om`: `verdict=CLEAN`, `rc=0`, `functions=34`, `unbounded_while=0`, `nested_new=0`, `spill_regs=0`, `param_over6=0`, `call_cycles=0`
- `realizer/race/race_matvec.om`: `verdict=CLEAN`, `rc=0`, `functions=37`, `unbounded_while=0`, `nested_new=0`, `spill_regs=0`, `param_over6=0`, `call_cycles=0`

## Honest `NOT_RUN` and Backend Limits

- **`B2_NG_OPT_A64` (`NOT_RUN`):** `seed/ng/src/a64.om` implements packed float NEON (`vec f32 4` and `vec f64 2`) only, with no integer `vec u8 16` byte-lane SIMD for dynamic text search.
- **`A3_NG_NEON_NO` + `B3_SPARK_20CORE` single-ELF fusion (`NOT_RUN`):** `@ng a64` currently refuses `host 236` (`cpuset`), returning `a64: unsupported 236` (exit 5). `realizer_r2_fused` therefore fuses `A2_PE_JIT_0BRAM` + `B3_SPARK_20CORE` via `omc` while `A3_NG_NEON_NO` (`21.23 ms`, `1.64x`) is reported as the fastest standalone Workload A binary.
- **`seed/ng/ng.units` direct `omc` build (`NOT_RUN`):** Concatenating `seed/ng/ng.units` directly into `seed/out/omc` hit pre-existing `omc: line 499: error 12`; this run used the prebuilt `/home/drakestapleton/omega-fleet/bin/ng` (`f94bd716...`). `ngas` and `ngcheck` built cleanly from `seed/ng/*.units`.
- **Power / joules (`POWER_SENSOR=UNAVAILABLE`):** Spark `hwmon0..2` have no `power*_input` and `/sys/class/powercap` is absent. No watts or joules are reported.
- **GPU execution (`NOT_RUN`):** This milestone is strictly CPU-only.

## Reproduction Command

```sh
OMC=/home/drakestapleton/omega-mv/seed/out/omc RACE_BUILD_DIR=/tmp/r2_race/build sh realizer/race/build.sh
/tmp/r2_race/build/race_harness \
  /tmp/r2_race/cortex.rzl \
  om/sha256/sha256-om2.om \
  /home/drakestapleton/omega-mv/seed/out/omc \
  /home/drakestapleton/omega-fleet/bin/ng \
  /tmp/r2_race/tools/ngas \
  /tmp/r2_race/tools/ngcheck \
  /tmp/r2_race/work \
  realizer/race/race_cortex_scan.om
```
