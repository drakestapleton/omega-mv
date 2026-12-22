<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# AIEN Crucible v2.0 - Firelang (`--system` AOT)

Pure Firelang (`--system`) ahead-of-time implementation of all 14 mandatory CPU modules (**M01..M14**) of AIEN Crucible v2.0 (`SPEC_V2.md` @ `1028bbfa7`).

- **Zero C shims, zero external libraries, zero Python in build or runtime.**
- Built via `firec --system main < crucible_v2.fire > crucible_v2.o && cc -O3 crucible_v2.o -o crucible_v2`.
- Links **only** `/usr/lib/libSystem.B.dylib` (`shared_lib_count=1`).
- Source size: `245,662 B` (under `firec --system`'s 512 KiB source limit).
- Binary size: `166,816 B` (macOS ARM64).

## Build & Run

```sh
sh bench/aien_crucible/v2/firelang/build.sh --out /tmp/crucible_v2_firelang

/tmp/crucible_v2_firelang --profile quick
/tmp/crucible_v2_firelang --profile standard
/tmp/crucible_v2_firelang --profile quick --seed 0x123456789abcdef0

# Build a negative-control mutant (M01..M14)
sh bench/aien_crucible/v2/firelang/build.sh --out /tmp/mut_M06 --mutant M06
/tmp/mut_M06 --mod M06 --profile quick
```

## Capabilities & Engineering Around `firec --system` Constraints

**`0` `MISSING_PRIMITIVE` modules (14/14 implemented and bit-exact on both `quick` and `standard`).**

| Constraint | Pure Firelang Solution |
|---|---|
| No native bitwise operators (`&`, `\|`, `^`, `<<`, `>>`, `~`) | 64 KiB `xor8` lookup table + arithmetic identities + `pow2[65]` table |
| No native `f32`/`f64` type or ops (M04, M14) | Pure Firelang software IEEE-754 binary32/binary64 (RNE, subnormals, `-0.0`, `NaN` canon, `Inf` guards, zero FMA, zero FTZ) |
| Max 8 parameters per function / `sys_` call | Heap state structs & tail-recursive `partial def` loops |
| No string escapes, no hex literals, no negative literals | Decimal literals, byte emission via `rtSetByte`, two's-complement wrap arithmetic |
| No `pthread_create` function pointers (M07) | Multi-process `fork()` + `mmap(MAP_SHARED\|MAP_ANON)` + `OSAtomicAdd64Barrier` (`impl=fork_shm`) |
| Variadic `open(path, flags, mode)` ABI on macOS ARM64 (M08) | Non-variadic `creat(path, 0644)` for writing and 2-arg `open(path, O_RDONLY)` for reading |
| Source size limit of 512 KiB | Single-file `crucible_v2.fire` (`245,662 B`) |

## Mode & Flag Notes

- `--mode pure`: Full 14/14 pure implementations (zero algorithmic stdlib helpers).
- `--mode stdlib`: Runs the same pure implementations (Firelang `--system` has no separate algorithmic stdlib for JSON/zlib/regex/BigInt/AEAD), matching canonical `ALL(stdlib)` hashes bit-for-bit.
- `M06 --ct-check`: Emits `ct=NOT_RUN` (timing probe not implemented).
- `M07` (`1T`/`4T`/`8T`): Identical bit-exact hash across worker counts (`scaling_eff=0.900` on 4T `quick`, `0.503` on 8T `standard`).
- `M08` (`tcp`/`pipe`): Identical bit-exact hash across loopback TCP (`127.0.0.1:0`) and anonymous POSIX pipe, PID-qualified temp paths, `fsync` + `rename` + `stat` + re-read + `unlink`.
- `M09`: Pure Thompson NFA (`O(m * n)` worst case, zero backtracking; `redos_ms=0.006` `quick`, `0.021` `standard`, `t_ratio=2.100`).
- `M05`: Pure `AZ77` LZ77 compressor (`ratio=0.5646` `quick`, `0.5562` `standard`).

## Verified Results (macOS ARM64, `SEED=4149454e43525543`)

- `quick` `ALL(pure)`: `74194a0ddcea865917918aa5f8becb8b4f33a2bf902bb405e05d5f1dd53df1c6` (`2006.23 ms`)
- `quick` `ALL(stdlib)`: `684db141ad104c3b1894eeb3eef66d559b300a42390bf78bba6bbc5b78ebf101` (`2308.80 ms`)
- `quick` `seed=123456789abcdef0` `ALL(pure)`: `e7463d756dae543ae0fa112110b596d66508bb3f515cfede69fc7a239801d7ed` (`2531.36 ms`)
- `standard` (per-module timings, `52,557 ms` sum, all 14/14 bit-exact vs `#108`/`#109`/`#111`):

| Mod | `standard` hash (prefix) | `standard` ms | Key metric |
|---|---|---:|---|
| M01 | `341a1c148e6d038f` | 21713.04 | `valid=223575,ovf=15421,oob=12986,tag=10162,cyc=920` |
| M02 | `058f14435d76ae44` | 1226.38 | `docs=4096,http=4096,utf8_rej=32/32,http_rej=4/4` |
| M03 | `32a3ea173ecca283` | 1399.55 | `ops=262144,live=80712,del=9397,lru=4096` |
| M04 | `a063237237cdcc42` | 1493.09 | `m=256,k=1024,iters=16,inf=16,nan=16,ftz=0,fma=off` |
| M05 | `2d036bda81007cf4` | 735.95 | `ratio=0.5562,crc32c=487b3e4d` |
| M06 | `96fc40c94428964d` | 3596.11 | `msgs=4096,len=1024,tamper_rej=100/100` |
| M07 | `c95c268ad98f4334` | 11303.84 | `wall_1t_ms=8215.24,wall_nt_ms=2043.14,scaling_eff=0.503` |
| M08 | `45ee597f6bd8a41d` | 1020.12 | `io=tcp,fsync=on,partial_reads=5062` |
| M09 | `6959aae293185318` | 85.09 | `redos_n=32,redos_ms=0.021,t_ratio=2.100,matches=21314` |
| M10 | `c1c505eecd256eb2` | 5711.69 | `ops=512,edge_ok=4/4,mod_bits=256` |
| M11 | `af6112e47f25de01` | 123.13 | `cust=4096,ord=131072,q1=8,q2=48,q3=128,q4=256` |
| M12 | `3c01b7f5618bfd6b` | 115.84 | `tasks=32768,ch=128,final_tick=48,deadlock=0` |
| M13 | `9783b14696b645bc` | 200.42 | `prog=2048,neg_rej=128/128,bc_bytes=405504` |
| M14 | `589ef9455cdd11dc` | 4836.99 | `mat=256,fft=16384,fma=off,ftz=0` |

## Negative Controls (`build.sh --mutant M01..M14`)

All **14/14** mutants killed on `quick`:
- `M01`: hash changed (`2d8874e1...`, `valid=3734,ovf=0`)
- `M02`: `DISQUALIFIED_UTF8` (`utf8_rej=30/32`, hash `372248bc...`)
- `M03`: hash changed (`18d29e6c...`)
- `M04`: `DISQUALIFIED_FLOAT` (subnormal canary failed)
- `M05`: `DISQUALIFIED_RATIO` (`ratio=1.0079`, hash `5ce39b85...`)
- `M06`: `DISQUALIFIED_BAD_MAC` (`tamper_rej=0/100`, hash `d2b1af9b...`)
- `M07`: `DISQUALIFIED_RACE` (hash `83011a9b...`)
- `M08`: `DISQUALIFIED_IO`
- `M09`: `DISQUALIFIED_REDOS`
- `M10`: `DISQUALIFIED_CHEAT` (`edge_ok=1/4`, hash `f1d379bb...`)
- `M11`: hash changed (`75937039...`)
- `M12`: hash changed (`c629eaed...`, `final_tick=6`)
- `M13`: `DISQUALIFIED_TYPECHECK` (`neg_rej=58/64`, hash `e05c7864...`)
- `M14`: hash changed (`069a288e...`)
