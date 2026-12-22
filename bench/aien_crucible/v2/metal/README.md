<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# AIEN Crucible v2.0 - Metal-lang Competitor

Pure Metal-lang (`ParkerrDev/metal-lang`) implementation of AIEN Crucible v2.0 (`bench/aien_crucible/SPEC_V2.md` @ `1028bbfa7`), targeting native **AArch64 Linux** (`aarch64`) with zero C shims and zero external libraries.

## Summary

- **Scorecard:** **12/14 `EXACT`** (`M01..M06, M09..M14`) across `quick` (`4149454e43525543` and `0x123456789abcdef0`) and `standard` (`4149454e43525543`), matching Rust (`90356b996`), C++20 (`ea53c69e4`), and Pure Seeded Omega (`4cd986869`) bit-for-bit.
- **Unimplemented (honest `MISSING_PRIMITIVE`):**
  - `M07`: `MISSING_PRIMITIVE(atomics)`
  - `M08`: `MISSING_PRIMITIVE(sockets)`
- **Build command (DGX Spark `aarch64`, host cross-compiler via `qemu-x86_64`):**
  ```sh
  qemu-x86_64 /tmp/metal-lang/metal-cross build bench/aien_crucible/v2/metal/crucible_v2.metl --io --opt --no-solver --target aarch64 -o /tmp/crucible_v2_metal
  ```
- **Build time:** `0.060 s` (single-pass compile under `qemu-x86_64`)
- **Binary:** `319,348 B`, `ELF 64-bit LSB pie executable, ARM aarch64, statically linked, no section header` (`not a dynamic executable`, 0 shared libraries)
- **Static memory footprint:** ~178 MiB virtual reservation using shared sequential pools (`w_p0..w_p3` + `b_p0..b_p3`), well under Metal-lang's 512 MiB static task mapping cap (Linux demand-pages touched memory).

## Metal-lang Task Capabilities & Limits (Verified in `/tmp/metal-lang/docs/tasks.md` & `native/task/`)

| Capability | Status on `aarch64` | Details |
|---|---|---|
| Wrapping `u64` / `i64` / bitwise | Supported | `wrap_add`, `wrap_sub`, `wrap_mul`, `bit`, `bor`, `bxor`, `bnot`, `ushr`, `shl` (checked for lost bits; wrapping shifts use `wrap_mul`). |
| IEEE-754 `f32` / `f64` | Supported | Scalar baseline ARM64 (`fadd`/`fsub`/`fmul`/`fdiv`/`fneg`/`fsqrt`), zero FMA contraction, no fast-math, gradual underflow (subnormals on), NaN canonicalized to `0x7FC00000` / `0x7FF8000000000000`. All M04 canaries and M14 pinned Horner twiddles match bit-exact. |
| Monotonic clock | Supported | `monotonic()` requires only `--io` and returns nanoseconds. |
| Multi-core workers (`--io --workers`) | Partial (processes only) | Up to 16 forked Linux processes with isolated address spaces, per-worker pipes (`ordered`), 16-slot 8 KiB packet ring (`pool`/`pipepool`), and 262,144-entry dedup set (`claimpair`). No OS threads, no user-exposed `mmap(MAP_SHARED)`, and no lock-free atomic fetch-add on shared `hist_n[1024]`, so `M07` reports `MISSING_PRIMITIVE(atomics)`. |
| TCP sockets / pipes | Missing server/pipe | `--net` is a client-only outgoing TCP/TLS adapter linked with glibc/OpenSSL and is mutually exclusive with `--workers`, `--spawn`, and `--files`. No `socket()`/`bind()`/`listen()`/`accept()` or `pipe()`. |
| File mutations (`--io --files`) | `E09` on `aarch64` | `create`, `rename`, `unlink`, `resize`, and `mkdir` are x86-64 only (`native/task/files.md:7`); AArch64 rejects them with `E09`. `M08` therefore reports `MISSING_PRIMITIVE(sockets)`. |
| Recursion / `else if` / `break` | Unsupported | Forward-only proc calls (`E17`), `else { if ... }`, loop exit flags, unused binding error `E16`. M02 JSON parser and M13 expression parser are implemented iteratively with explicit stacks. |
| String literals / `0x` hex literals | Limited | No string escape syntax and no `0x` hex integer literals; all constants are decimal (`u`-suffixed for `u64`). |

## Verified Results on DGX Spark (`aarch64`, `--mode pure`)

### Suite Totals

| Profile | Seed | Pass | `ALL` Hash | Wall Time |
|---|---|---:|---|---:|
| `quick` | `4149454e43525543` | `12/14` | `97d9c10a062577763d4d2e2361b5fcdbc1b59095cc6a1e295635b8095ffa0991` | `881.392 ms` |
| `quick` | `123456789abcdef0` | `12/14` | `67450a5ea98268b45c64ef1b46149483e3b3b6a1cc45cea0f75dd84122326e7c` | `814.252 ms` |
| `standard` (`--ct-check`) | `4149454e43525543` | `12/14` | `e8e892fe40261321a814e97e67175a193ebffb2cfd474eee2d6719f37ab6f82b` | `23501.973 ms` |

*(Note: `ALL` hash differs from 14/14 references because `M07` and `M08` emit `0000...0000` per `SPEC_V2.md`. All 12 implemented module hashes match `#108`/`#109`/`#111` bit-for-bit.)*

### Per-Module `standard` (`4149454e43525543`, DGX Spark `aarch64`)

| Mod | Status | Hash | Time (ms) | Notes |
|---|---|---|---:|---|
| `M01` | `EXACT` | `341a1c148e6d038fad44c70e11c2ca1d9e9c0a685ecaa52089e84d0202aea416` | `1856.18` | `valid=223575,ovf=15421,oob=12986,tag=10162,cyc=920` |
| `M02` | `EXACT` | `058f14435d76ae44dc74696da30f2b943b53e24f1b0b162369bec30b07fa554d` | `208.83` | `utf8_rej=32/32,http_rej=4/4` |
| `M03` | `EXACT` | `32a3ea173ecca283ea9bcee84100561aa19bbf625652b7e7ed298b7ba3beb1b0` | `13114.07` | `live=80712,del=9397,lru=4096` (LRU HT uses tombstones without periodic rehash) |
| `M04` | `EXACT` | `a063237237cdcc429733711a25e6351ed1bd360aa584fc441b690862c28b9868` | `91.14` | `inf=16,nan=16,ftz=0,fma=off` |
| `M05` | `EXACT` | `2d036bda81007cf41c41197f854c1051794bf8f17a14095d193a73a598403134` | `171.01` | `comp=583024,ratio=0.5560,crc32c=487b3e4d` |
| `M06` | `EXACT` | `96fc40c94428964d801b1fba8cfefd40cb8913b8fa844e8edf21bbf69aba8cd2` | `1516.08` | `tamper_rej=100/100,ct=CT_PASS` (`--ct-check`) |
| `M07` | `MISSING_PRIMITIVE(atomics)` | `0000...0000` | `-` | No threads or shared-memory atomic fetch-add |
| `M08` | `MISSING_PRIMITIVE(sockets)` | `0000...0000` | `-` | No TCP server/`pipe()`; `--files` is `E09` on `aarch64` |
| `M09` | `EXACT` | `6959aae293185318748b9195b1bdc4d638935dabefd89ebf14eb96f168ab7f01` | `62.27` | `redos_n=32,redos_ms=0.004,t_ratio=0.4944,matches=21314` |
| `M10` | `EXACT` | `c1c505eecd256eb26b020a3f878179cb27bfaf63c7ef8ba19800ef634cd292b0` | `4612.64` | `edge_ok=4/4,mod_bits=256` (bit-shift 512->256 mod) |
| `M11` | `EXACT` | `af6112e47f25de010a17ca8db58ac8cf5c4d65f9aa7216c88d8e513db19539e7` | `44.98` | `q1=8,q2=48,q3=128,q4=256` |
| `M12` | `EXACT` | `3c01b7f5618bfd6bc673d4c1e1cdfb5d99523027ce28931b7600b4e779cec993` | `105.35` | `final_tick=48,deadlock=0` |
| `M13` | `EXACT` | `9783b14696b645bc3e4cbaef2abb97b01a58428d59b051fd04e7b49cfd1a7f67` | `65.77` | `neg_rej=128/128,bc_bytes=405504` |
| `M14` | `EXACT` | `589ef9455cdd11dcf8f52888ac010c7a25c0cc59f26f88c93e700ca8acdb119c` | `284.52` | `mat=256,fft=16384,fma=off,ftz=0` |

## Mutant Verification (12/12 Killed on Spark `aarch64`, `quick`)

All 12 implemented modules killed injected faults on temporary patched copies:

- `M01`: Unchecked Stage 2 wrap (`hdr_off > u64::MAX`) -> killed by runtime trap (`exit=2`, `kern: task failed (I/O, range or overflow)`).
- `M02`: Relaxed surrogate UTF-8 check (`b1 >= 255`) -> `DISQUALIFIED_UTF8` (`87bc08b39f72...`).
- `M03`: Skipped HashMap tombstone on delete -> `DISQUALIFIED_CHEAT` (`36cc087c7d15...`).
- `M04`: Broken subnormal canary -> `DISQUALIFIED_FLOAT`; doubled GEMV term -> hash changed (`a4eebd952322...`). *(Note: changing `x[0]` alone from `2^-149` to `0.0` survived on `quick` because `scale[0] = 3 * 2^-149` underflows `w * x[0] * scale[0]` to `0`.)*
- `M05`: Disabled LZ77 match search (`best_len >= 9999`) -> `DISQUALIFIED_RATIO` (`5ce39b85c305...`).
- `M06`: Constant-time tag compare always returns match -> `DISQUALIFIED_BAD_MAC` (`d2b1af9bf9f0...`).
- `M09`: Forced `R0` match (`r0 = 1`) -> `DISQUALIFIED_REDOS` (`e9e3b27378ef...`).
- `M10`: Clobbered double-carry (`c1 = 1u` instead of `c1 + 1u`) -> `DISQUALIFIED_CHEAT` (`2e0dc17b49b9...`).
- `M11`: Counted `NULL` in `COUNT(amount_cents)` -> hash changed (`75937039dbd6...`).
- `M12`: Reversed min-heap tick ordering (`ta > tb`) -> hash changed (`c629eaed2311...`).
- `M13`: Skipped `if` condition bool type check -> `DISQUALIFIED_TYPECHECK` (`e05c78640e95...`).
- `M14`: Flipped twiddle sine sign -> hash changed (`e5f262828c23...`).

## Status of `stress` Profile

All 12 module pool sizes are dimensioned for `stress` inside the 178 MiB static arena (`M01` `4194304`, `M03` `4194304`, `M05` `16 MiB`, `M11` `1048576`, `M12` `100000`, `M13` `16384`, `M14` `512`/`131072`). `stress` execution itself is **`NOT_RUN`** in this pass.
