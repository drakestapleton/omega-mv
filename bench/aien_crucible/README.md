<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# The AIEN Crucible (v2.0 + v1.0 History)

The **AIEN Crucible** lets you judge languages, compilers, runtimes, and GPU engines on one honest test instead of toy loops. Every competitor has to pass the exact same 14 real-world workloads (from parsing untrusted JSON and checking TLS-class authenticated encryption to parallel atomics, TCP/pipe I/O, SQL queries, bytecode compilation, and IEEE-754 matrix/FFT math), produce the exact same 256-bit SHA-256 fingerprint, catch deliberate bugs injected across every module, and prove it is not hardcoding answers by surviving a random nonce seed on every run.

Pure (zero external or algorithmic stdlib helpers) and stdlib tracks are ranked separately, and partial implementations never share a leaderboard rank with full 14/14 passers.

Full v2.0 specification: [`SPEC_V2.md`](SPEC_V2.md). Original v1.0 specification: [`SPEC.md`](SPEC.md). Append-only v2.0 history: [`HISTORY_V2.tsv`](HISTORY_V2.tsv). Append-only v1.0 history: [`HISTORY.tsv`](HISTORY.tsv).

## What Crucible v2.0 Unlocks

- **One apples-to-apples scoreboard across 17 languages/compilers plus GPU and serving:** Compares AOT native compilers (Omega, C++20 Clang/GCC 15, Rust LLVM/Forge, Swift, Go, Fortran, Firelang, Metal-lang, Rattle), JIT VMs (Java 17, Node v22, Deno 2.9), classic interpreters (Lua 5.5, PHP 8.4, Ruby 2.6, Perl 5), an adversarial unchecked-overflow control (`cpp_unchecked_ctrl`), and DGX Spark GB10 live GPU/serving (`M15`/`M16`).
- **Real-world bug discovery:** Running the exact same adversarial fixtures against stock standard libraries exposed real safety bugs immediately: stock Ruby 2.6.10 `JSON.parse` accepts invalid UTF-8 lone surrogate `\uDC00` and silently mangles `\uD800\u0041` (`M02:DISQUALIFIED_UTF8`, `13/14 PARTIAL`), and backtracking regex engines in Java `Pattern`, V8 `RegExp`, PHP PCRE2, Ruby Onigmo, and Swift `Regex` stall exponentially on ReDoS inputs (`R0..R3`), requiring linear-time Thompson NFA guards.
- **Anti-cheat and negative controls built in:** `run_v2.sh` verifies a random nonce seed every run (`--seed-check` on by default), probes M06 constant-time behavior (`--ct-check`), measures peak RSS and leak delta, tracks cold build vs verify vs steady p50/p99 latency with 95% bootstrap CIs via pure seeded OM-2 (`v2/harness_calc.om`, standalone Pure Omega/Perl/C scaffolding), and `gate_crucible_v2.sh` kills 42/42 single-bug mutants across Omega, C++20, and Rust plus a hardcoded-output cheat binary and a 1 MiB RSS limit check.

## Quick Reproduce Commands

```sh
# 1. Verify golden vectors, 42/42 mutants (Omega/C++/Rust), anti-cheat fake binary, and 1 MiB mem-limit
sh bench/aien_crucible/gate_crucible_v2.sh

# 2. Full M2 quick sweep (all 19 wired entries, dual-mode pure + stdlib, 3 interleaved rounds, ct-check)
sh bench/aien_crucible/run_v2.sh --profile quick --mode both \
  --only omega,cpp_clang,cpp_gcc15,rust_llvm,rust_forge,swift,go,java,fortran,firelang,metal,rattle,node,deno,lua,php,ruby,perl,cpp_unchecked_ctrl \
  --rounds 3 --warmup 1 --leak-cycles 3 --timeout 60 --ct-check --record

# 3. Full M2 standard sweep (11 fast compiled/JIT entries, dual-mode, 3 interleaved rounds, ct-check)
sh bench/aien_crucible/run_v2.sh --profile standard --mode both \
  --only omega,cpp_clang,cpp_gcc15,rust_llvm,rust_forge,swift,go,java,fortran,node,deno \
  --rounds 3 --warmup 1 --leak-cycles 3 --timeout 90 --ct-check --record

# 4. Optional DGX Spark GB10 M15/M16 hook (never opens GPU off Linux_aarch64 without --live inside spark-window)
sh bench/aien_crucible/v2/gpu_serving_v2.sh --profile standard
```

## 2026-12-22 RCCA Progression (Pure-OM-2 Speed, `-64%` Peak RSS, and `a64linux` M08)

After consolidating 52 module dynamic pools into 8 shared scratch pools (`sc_u64_0..3`, `sc_u32_0..1`, `sc_u8_0..1`), adding SOS Montgomery `M10`, inlining `sm64_mix`, switching `M06` to 16 B direct Poly1305 and scalar ChaCha20 (`CT_PASS`), switching `M04` to a register-clean LUT helper, `M05` to 32K direct-mapped hashing, `M08` to block SHA-256, `M14` to unit-stride ascending-`k` matmul and `jj`-outer FFT, replacing v1 `sort_128` with American Flag Sort, and adding `v2/omega/lib_linux.om` (`a64linux` `13/14 EXACT` on Spark; `M07` reports `MISSING_PRIMITIVE(atomics)`), combined reruns on Apple M2 (`Darwin_arm64`, 3 rounds, `--warmup 1 --ct-check`, all `14/14 EXACT` & `CT_PASS`) measured:

| Contender | Mode | `standard` p50 (ms) | `standard` RSS (KiB) | `quick` p50 (ms) | `quick` RSS (KiB) | Build (ms) |
| --- | --- | ---: | ---: | ---: | ---: | ---: |
| **`omega` (2026-12-22)** | pure | **842.30** | **13,456** | **54.01** | **2,688** | **100.10** |
| `omega` (2026-12-19 baseline) | pure | 1,251.30 | 37,424 | 85.05 | 4,544 | 96.84 |
| `swift` (`-O`) | pure | 1,077.33 | 23,104 | 87.56 | 3,920 | 10,036.43 |
| `go` (`gc stdlib`) | stdlib | 1,081.00 | 21,072 | 68.79 | 12,112 | 582.12 |
| `cpp_clang` (`-O3`) | pure | 1,083.68 | 15,376 | 90.88 | 2,768 | 1,734.14 |
| `cpp_gcc15` (`-O3`) | pure | 1,151.06 | 16,752 | 104.06 | 8,672 | 4,164.79 |
| `rust_llvm` (`-O3`) | pure | 1,566.28 | 14,608 | 148.28 | 3,488 | 3,117.96 |

AIEN Crucible v1.0 64 MiB (`n=262144`, 3 rounds, Apple M2): **`Omega (omc)` `170.46 ms` (`375.5 MiB/s`, build `14.79 ms`)** ahead of `Rust 1.100.1 (LLVM -O3)` `172.85 ms`, `C++20 (Clang -O3)` `180.00 ms`, and `GFortran 15 (-O3)` `184.76 ms`. Full receipt: [docs/evidence/rcca-competitor-sweep-20261222/RECEIPT.md](../../docs/evidence/rcca-competitor-sweep-20261222/RECEIPT.md) (companion branch `codex/submit-rcca-omc-maze-perf-20261222`).

## AIEN Crucible v2.0 Apple M2 (`Darwin_arm64`) Scoreboard

Host: `Darwin_arm64` (`HOST_VERIFIED`), commit `83b1deb94`, seed `4149454e43525543`, 3 interleaved rounds (`--warmup 1 --leak-cycles 3 --ct-check --seed-check`). Energy counters are honestly `NOT_RUN` on Darwin.

### `standard` Profile (14/14 Modules, Fast Entries)

#### Tier 1: `pure` Mode (`ALL` SHA-256 `ac5954f1d3747b3dd73bd29253a151aef80622680aa9cccb3bc49ee0cb22dd66`)

| Rank | Entry ID | Compiler / Runtime | p50 (ms) | Rel vs Clang | p99 (ms) | Jitter | Build (ms) | RSS (KiB) | Bin (B) | CT Badge |
|---:|---|---|---:|---:|---:|---:|---:|---:|---:|---|
| 1 | `cpp_clang` | C++20 (Clang 17 -O3) | 1131.27 | 1.0000x | 1194.81 | 1.056 | 1856.69 | 16400 | 168048 | `CT_PASS` |
| 2 | `swift` | Swift 6.2.4 (-O) | 1199.55 | 0.9431x | 1249.20 | 1.041 | 9677.00 | 23056 | 260992 | `CT_PASS` |
| 3 | `cpp_gcc15` | C++20 (GCC 15.1 -O3) | 1231.13 | 0.9189x | 1415.89 | 1.150 | 3805.65 | 17056 | 206096 | `CT_PASS` |
| **4** | **`omega`** | **Omega (`omc` Rung-6, pure seeded)** | **1251.30** | **0.9041x** | **1251.66** | **1.000** | **96.84** | **37424** | **280992** | **`CT_PASS`** |
| 5 | `rust_llvm` | Rust 1.97.1 (LLVM -C opt-level=3) | 1540.69 | 0.7343x | 1740.85 | 1.130 | 3127.23 | 14992 | 596448 | `CT_PASS` |
| 6 | `go` | Go 1.24.3 (gc) | 2061.14 | 0.5489x | 2139.25 | 1.038 | 375.50 | 25536 | 3412016 | `CT_PASS` |
| 7 | `java` | Java 17 (OpenJDK C2) | 2473.22 | 0.4574x | 2650.55 | 1.072 | 924.13 | 172032 | 69370 | `CT_PASS` |
| 8 | `rust_forge` | Rust 1.100.1 (Forge v0.2.3) | 2656.89 | 0.4258x | 2929.16 | 1.102 | 918.08 | 14848 | 552784 | `CT_PASS` |
| 9 | `node` | JavaScript (Node v22.18 V8) | 5850.26 | 0.1934x | 6204.39 | 1.061 | 0.00 | 207136 | 0 | `CT_PASS` |
| 10 | `deno` | JavaScript (Deno 2.9.5 V8) | 6133.69 | 0.1844x | 6454.22 | 1.052 | 0.00 | 232720 | 0 | `CT_PASS` |

Tier 2 (`standard` `pure`): `fortran` (GFortran 15.1 -O3) `13/14 PARTIAL`, `p50=1444.74 ms`, `CT_PASS`, `M08:MISSING_PRIMITIVE(sockets)`.

#### Tier 1: `stdlib` Mode (`ALL` SHA-256 `677fa0207a5b17b1b88dc89d0ba9e4ea0ea6d8721d9ac14b2ef3b218f6137c73`)

| Rank | Entry ID | Compiler / Runtime | p50 (ms) | Rel vs Clang | p99 (ms) | Jitter | Build (ms) | RSS (KiB) | Bin (B) | CT Badge |
|---:|---|---|---:|---:|---:|---:|---:|---:|---:|---|
| 1 | `go` | Go 1.24.3 (gc stdlib) | 992.96 | 1.3197x | 1090.70 | 1.098 | 252.15 | 20512 | 4718576 | `CT_PASS` |
| 2 | `swift` | Swift 6.2.4 (-O stdlib) | 1160.55 | 1.1291x | 1178.46 | 1.015 | 9279.09 | 23664 | 279856 | `CT_PASS` |
| 3 | `cpp_gcc15` | C++20 (GCC 15.1 -O3 stdlib) | 1305.04 | 1.0041x | 1306.84 | 1.001 | 7316.69 | 21616 | 403520 | `CT_PASS` |
| 4 | `cpp_clang` | C++20 (Clang 17 -O3 stdlib) | 1310.39 | 1.0000x | 1369.79 | 1.045 | 3481.20 | 21056 | 272496 | `CT_PASS` |
| 5 | `rust_llvm` | Rust 1.97.1 (LLVM -C opt-level=3 stdlib) | 1482.54 | 0.8839x | 1551.38 | 1.046 | 2561.61 | 14848 | 662768 | `CT_PASS` |
| 6 | `java` | Java 17 (OpenJDK C2 stdlib) | 2312.70 | 0.5666x | 2409.01 | 1.042 | 7.59 | 180656 | 49835 | `CT_PASS` |
| 7 | `rust_forge` | Rust 1.100.1 (Forge v0.2.3 stdlib) | 2678.76 | 0.4892x | 2713.51 | 1.013 | 579.34 | 14896 | 618992 | `CT_PASS` |
| 8 | `deno` | JavaScript (Deno 2.9.5 V8 stdlib) | 5793.95 | 0.2262x | 5809.95 | 1.003 | 0.00 | 223200 | 0 | `CT_PASS` |
| 9 | `node` | JavaScript (Node v22.18 V8 stdlib) | 6486.14 | 0.2020x | 7503.42 | 1.157 | 0.00 | 213120 | 0 | `CT_PASS` |

*(Key highlight: on `standard` `pure`, Omega Rung-6 achieves `1251.30 ms` (`0.9041x` of Clang -O3, `1.23x` faster than Rust LLVM, `1.65x` faster than Go, `2.12x` faster than Rust Forge) with `jitter=1.000` and a `96.84 ms` cold build, which is 19.2x faster than Clang, 32.3x faster than Rust LLVM, and 99.9x faster than Swift.)*

### `quick` Profile (All 19 Wired Entries)

#### Tier 1: `pure` Mode (`ALL` SHA-256 `74194a0ddcea865917918aa5f8becb8b4f33a2bf902bb405e05d5f1dd53df1c6`)

| Rank | Entry ID | Compiler / Runtime | p50 (ms) | Rel vs Clang | p99 (ms) | Build (ms) | RSS (KiB) | Bin (B) | CT Badge |
|---:|---|---|---:|---:|---:|---:|---:|---:|---|
| 1 | `swift` | Swift 6.2.4 (-O) | 70.52 | 1.4767x | 73.11 | 9292.11 | 3840 | 260992 | `CT_PASS` |
| **2** | **`omega`** | **Omega (`omc` Rung-6)** | **85.05** | **1.2245x** | **86.96** | **101.44** | **4544** | **280992** | **`CT_PASS`** |
| 3 | `cpp_clang` | C++20 (Clang 17 -O3) | 104.14 | 1.0000x | 118.62 | 1503.92 | 2752 | 168048 | `CT_PASS` |
| 4 | `cpp_gcc15` | C++20 (GCC 15.1 -O3) | 117.50 | 0.8863x | 120.20 | 3879.73 | 8656 | 206096 | `CT_PASS` |
| 5 | `rust_llvm` | Rust 1.97.1 (LLVM -C opt-level=3) | 161.94 | 0.6431x | 178.83 | 3168.21 | 3552 | 596448 | `CT_PASS` |
| 6 | `go` | Go 1.24.3 (gc) | 225.68 | 0.4614x | 233.51 | 350.20 | 11040 | 3412016 | `CT_PASS` |
| 7 | `rust_forge` | Rust 1.100.1 (Forge v0.2.3) | 315.56 | 0.3300x | 365.15 | 906.45 | 3504 | 552784 | `CT_PASS` |
| 8 | `java` | Java 17 (OpenJDK C2) | 407.87 | 0.2553x | 416.53 | 914.72 | 83264 | 69370 | `CT_PASS` |
| 9 | `deno` | JavaScript (Deno 2.9.5 V8) | 582.22 | 0.1789x | 609.27 | 0.00 | 141344 | 0 | `CT_PASS` |
| 10 | `node` | JavaScript (Node v22.18 V8) | 626.21 | 0.1663x | 656.59 | 0.00 | 171648 | 0 | `CT_PASS` |
| 11 | `firelang` | Firelang (`--system` AOT) | 1317.09 | 0.0791x | 1332.51 | 82.60 | 2672 | 166848 | `NOT_RUN` |
| 12 | `php` | PHP 8.4.7 (Zend VM) | 10856.84 | 0.0096x | 11424.24 | 0.00 | 32912 | 0 | `CT_PASS` |
| 13 | `perl` | Perl 5.34.1 (ithreads) | 13240.90 | 0.0079x | 13333.77 | 0.00 | 80240 | 0 | `NOT_RUN` |
| 14 | `ruby` | Ruby 2.6.10 (YARV) | 14315.68 | 0.0073x | 14544.27 | 0.00 | 38704 | 0 | `CT_PASS` |

Tier 2 (`quick` `pure`):
- `cpp_unchecked_ctrl` (Control, `-DMUTANT_MOD=M01`): `13/14 PARTIAL`, `M01:DISQUALIFIED_OVF` (control verified caught).
- `fortran` (GFortran 15.1 -O3): `13/14 PARTIAL`, `p50=140.07 ms`, `M08:MISSING_PRIMITIVE(sockets)`.
- `lua` (Lua 5.5.1 PUC-Rio VM): `12/14 PARTIAL`, `p50=2111.17 ms`, `M07:MISSING_PRIMITIVE(threads_atomics),M08:MISSING_PRIMITIVE(sockets)`.
- `metal` (Metal-lang): `0/14 NOT_SUPPORTED_ON_ARCH` on macOS (verified `12/14 EXACT` on DGX Spark `Linux_aarch64`, `wall_ms=881.392`, `M07`/`M08` `MISSING_PRIMITIVE`).
- `rattle` (`anthropics/rattle`): `0/14 NOT_SUPPORTED_ON_ARCH` (`x86_64_linux_avx2_only`).

#### Tier 1: `stdlib` Mode (`ALL` SHA-256 `684db141ad104c3b1894eeb3eef66d559b300a42390bf78bba6bbc5b78ebf101`)

| Rank | Entry ID | Compiler / Runtime | p50 (ms) | Rel vs Clang | p99 (ms) | Build (ms) | RSS (KiB) | Bin (B) | CT Badge |
|---:|---|---|---:|---:|---:|---:|---:|---:|---|
| 1 | `swift` | Swift 6.2.4 (-O stdlib) | 71.15 | 1.4468x | 72.23 | 9266.46 | 4320 | 279856 | `CT_PASS` |
| 2 | `go` | Go 1.24.3 (gc stdlib) | 99.95 | 1.0299x | 100.14 | 221.61 | 11840 | 4718576 | `CT_PASS` |
| 3 | `cpp_clang` | C++20 (Clang 17 -O3 stdlib) | 102.94 | 1.0000x | 111.77 | 3461.41 | 3664 | 272496 | `CT_PASS` |
| 4 | `cpp_gcc15` | C++20 (GCC 15.1 -O3 stdlib) | 122.19 | 0.8425x | 144.97 | 7160.16 | 8704 | 403520 | `CT_PASS` |
| 5 | `rust_llvm` | Rust 1.97.1 (LLVM -C opt-level=3 stdlib) | 153.06 | 0.6725x | 175.67 | 2453.74 | 3520 | 662768 | `CT_PASS` |
| 6 | `rust_forge` | Rust 1.100.1 (Forge v0.2.3 stdlib) | 332.80 | 0.3093x | 333.29 | 587.37 | 3648 | 618992 | `CT_PASS` |
| 7 | `java` | Java 17 (OpenJDK C2 stdlib) | 442.69 | 0.2325x | 541.46 | 7.04 | 86192 | 49835 | `CT_PASS` |
| 8 | `node` | JavaScript (Node v22.18 V8 stdlib) | 588.18 | 0.1750x | 627.13 | 0.00 | 172848 | 0 | `CT_PASS` |
| 9 | `deno` | JavaScript (Deno 2.9.5 V8 stdlib) | 729.14 | 0.1412x | 744.93 | 0.00 | 146912 | 0 | `CT_PASS` |
| 10 | `perl` | Perl 5.34.1 (ithreads stdlib) | 4171.55 | 0.0247x | 4303.40 | 0.00 | 58912 | 0 | `NOT_RUN` |
| 11 | `php` | PHP 8.4.7 (Zend VM stdlib) | 4840.76 | 0.0213x | 5167.50 | 0.00 | 32352 | 0 | `CT_PASS` |

Tier 2 (`quick` `stdlib`):
- `ruby` (Ruby 2.6.10 YARV stdlib): `13/14 PARTIAL`, `p50=6422.17 ms`, `M02:DISQUALIFIED_UTF8` (stock `JSON.parse` accepts lone surrogate `\uDC00` and mangles `\uD800\u0041`).

## Capability Matrix (`k/14`) & Known Findings

| Entry | `pure` | `stdlib` | Key Notes / Honest Gaps |
|---|---:|---:|---|
| `omega` (`omc` Rung-6) | `14/14` | - | `Darwin_arm64` verified; `Linux_aarch64` build hits missing `dl_sym_str`/`dl_p64`/`dl_init` in `08_m07.om` (Darwin shim only, follow-up) |
| `cpp_clang` (Clang 17) | `14/14` | `14/14` | 0 FMA; golden reference |
| `cpp_gcc15` (GCC 15.1) | `14/14` | `14/14` | 0 FMA; Spark `g++ 13.3.0` cross-arch bit-exact `ALL(pure)` |
| `rust_llvm` (1.97.1) | `14/14` | `14/14` | 0 FMA; golden reference |
| `rust_forge` (1.100.1 + Forge v0.2.3) | `14/14` | `14/14` | 0 FMA, 0 ICEs, 2.1x-3.6x faster builds than LLVM |
| `swift` (6.2.4) | `14/14` | `14/14` | `R0..R3` guarded with Thompson NFA (Swift `Regex` times out >3s on ReDoS); `Foundation` unavailable on CLT SDK |
| `go` (1.24.3) | `14/14` | `14/14` | 0 FMA; stdlib `regexp` (RE2) linear-time; #1 `standard` stdlib |
| `java` (OpenJDK 17.0.15) | `14/14` | `14/14` | `R0..R3` guarded with Thompson NFA (Java `Pattern` backtracks exponentially) |
| `fortran` (GFortran 15.1 + OpenMP) | `13/14` | - | `M08:MISSING_PRIMITIVE(sockets)` (no sockets/pipe/fsync in standard Fortran 2018) |
| `firelang` (`--system` AOT) | `14/14` | - | Pure software IEEE-754 `f32`/`f64` RNE; `fork()`+`mmap`+`OSAtomicAdd64Barrier`; `166,848 B` |
| `metal` (Spark `Linux_aarch64`) | `12/14` | - | `M07:MISSING_PRIMITIVE(atomics)`, `M08:MISSING_PRIMITIVE(sockets)`; `319,348 B` static ELF, 0 shared libs |
| `rattle` (`anthropics/rattle`) | `0/14` | - | `NOT_SUPPORTED_ON_ARCH` on ARM64 (x86-64 Linux AVX2 Bazel only) |
| `node` (v22.18.0 V8) | `14/14` | `14/14` | `R0..R3` guarded with Thompson NFA (V8 `RegExp` backtracks exponentially) |
| `deno` (2.9.5 V8) | `14/14` | `14/14` | Least-privilege perms: `--allow-net --allow-read --allow-write --allow-env --allow-sys --allow-run` |
| `lua` (5.5.1 PUC-Rio) | `12/14` | - | `M07:MISSING_PRIMITIVE(threads_atomics)`, `M08:MISSING_PRIMITIVE(sockets)` |
| `php` (8.4.7 Zend VM) | `14/14` | `14/14` | Parallel M07 via `pcntl_fork`+`shmop`+`sysvsem`; `R0..R3` Thompson NFA guard (PCRE2 ReDoS) |
| `ruby` (2.6.10 YARV) | `14/14` | `13/14` | **Real bug caught:** `JSON.parse` accepts lone surrogates (`M02:DISQUALIFIED_UTF8`, `30/32`); GIL-bound M07; `R0..R3` NFA guard; LibreSSL 3.3.6 lacks ChaCha20-Poly1305 |
| `perl` (5.34.1 `ithreads`) | `14/14` | `14/14` | `ithreads` `lock()` mutexes (no lock-free HW atomics); native regex linear on `R0..R3` |
| `cpp_unchecked_ctrl` (Control) | `13/14` | - | `-DMUTANT_MOD=M01`; caught as `M01:DISQUALIFIED_OVF` |

## DGX Spark GB10 Live Verification (`M15` GPU + `M16` Serving)

Verified live on physical DGX Spark GB10 (`Linux 7.0.0-1019-nvidia aarch64`, driver `580.173.02`, window `20261219T115301Z-4e7fff`, evidence in [`docs/evidence/aien-crucible-v2-20261219/RECEIPT.md`](../../docs/evidence/aien-crucible-v2-20261219/RECEIPT.md)):

- **M15 (live 48-SM GB10 GEMM, `workload_kind=gemm`, `payload_bytes=409600`, `XID_DELTA=0`, full scope tag in `RECEIPT.md`):**
  - Single-file mixed host+GPU compile (`seed/omc/tests/mixed_gb10_m6.om` via `seed/out/omc --target a64linux`): `build=153 ms`, `bin=37,744 B`, SM121 SASS `9,728 B`, SHA-256 `8bd8d3d8e1e98162e5ebe09703a6d9140026ac6baec0d8017b5df879bdbf73c5`.
  - Live 48-SM execution (`gpu/tile/run_gb10.om`, byte-identical 9,728 B SASS): `tiles=4096`, `single_us=3667`, `batch100_us=13019`, `out_sha256=be721c85a7f5382d669766bd53201cba66a6df4506c74df8863202d7ce834be2`, `oracle.om` `CONFORM wrong=0 unwritten=0`.
  - Live GPU mutant killed (`tile_oracle check` caught `wrong=4034`, `rc=1`).
- **M16 (`:18090` + `:18091` live post-window + H2H `~/tortoise-bench/results/*.json`, `runs=3`, `warmup=1`, `max_tokens=256`):**
  - `omega-q36-tile-t3-h3fix-w4` (Native W4 + Arboris): `68.88` (`short_prose`), `68.70` (`short_code`), `66.05` (`i256_o256_prose`), `65.64` (`i256_o256_code`), `49.47` (`long_ctx_2k`) mean e2e tok/s.
  - `omega-q36-native-w4` (Native W4 + Arboris): `64.78`, `64.67`, `61.82`, `61.15`, `43.96` e2e tok/s.
  - `tortoise-v0.1.22-plain` (CUDA NVFP4, no spec): `76.95`, `75.64`, `73.69`, `72.75`, `62.57` e2e tok/s.
  - `tortoise-v0.1.22-run-default` (CUDA NVFP4, `dflash2+sam`): `93.20`, `107.24`, `94.99`, `106.39`, `66.92` e2e tok/s.
- **Cross-arch parity (`Linux_aarch64` vs `Darwin_arm64`):** `v2/cpp/crucible_v2_pure.cpp` (`g++ 13.3.0`) returned `14/14 EXACT`, `ALL(pure)=74194a0ddcea865917918aa5f8becb8b4f33a2bf902bb405e05d5f1dd53df1c6` (`wall_ms=219.228`), bit-exact with Apple M2.

## AIEN Crucible v1.0 History (6-Stage, 64 MiB `n=262144`)

v1.0 remains intact (`run.sh`, `gate_crucible.sh`, `SPEC.md`, `HISTORY.tsv`, `expect/`) as the 6-stage `M01` predecessor. Key recorded Apple M2 (`Darwin_arm64`, `n=262144`, root `341a1c148e6d038fad44c70e11c2ca1d9e9c0a685ecaa52089e84d0202aea416`) results:

| Rank | Language / Compiler | Exec Wall (ms, med) | Throughput (MiB/s) | Cold Build (ms) | Binary (KB) |
|---:|---|---:|---:|---:|---:|
| 1 | Rust 1.100.1 (Forge v0.2.3) | 167.61 | 381.8 | 188.10 | 450.9 |
| 2 | Rust 1.100.1 (LLVM -O) | 175.27 | 365.2 | 855.72 | 480.6 |
| 3 | C++20 (Clang -O3) | 178.23 | 359.1 | 1001.00 | 35.1 |
| 4 | Fortran (GFortran 15 -O3) | 187.25 | 341.8 | 601.42 | 34.0 |
| 5 | **Omega (`omc` H3, pure seeded)** | **192.61** | **332.3** | **15.54 (#1)** | **32.4 (#1)** |
| 6 | C++20 (GCC 15 -O3) | 192.75 | 332.0 | 1049.71 | 33.6 |

Omega compiler progression on v1.0 64 MiB: G3 `277.30 ms` -> H1 `268.48 ms` -> H2 `209.34 ms` -> H3 `189.19 / 192.61 ms` (`1.44x-1.47x`).

## Scope & Unrun Status

- `host_cpu_macos_a64=HOST_VERIFIED` (Apple M2 `Darwin_arm64`: 19 entries on `quick`, 11 fast entries on `standard`, `gate_crucible_v2.sh` 42/42 mutants)
- `host_cpu_spark_a64=HOST_VERIFIED` (DGX Spark `Linux_aarch64`: `cpp_gcc` 14/14 bit-exact, `metal` 12/14 bit-exact)
- `gpu_gb10_m15=PASS` (full-workload GB10 GEMM, `workload_kind=gemm`, `payload_bytes=409600`, `XID_DELTA=0`, oracle parity `wrong=0`, mutant killed `wrong=4034`; receipt in `docs/evidence/aien-crucible-v2-20261219/RECEIPT.md`)
- `serving_gb10_m16=HOST_VERIFIED` (`:18090` + `:18091` live `status=ok` post-window; H2H from `~/tortoise-bench/results/*.json`)
- `stress_profile=NOT_RUN` (pool sizes dimensioned in `SPEC_V2.md`, execution not run in this sweep)
- `energy_darwin=NOT_RUN` (no RAPL hardware counter exposed on macOS)
- `rattle_x86_64=NOT_SUPPORTED_ON_ARCH` (ARM64 hosts; Bazel build documented in `v2/rattle/README.md`)
- `omega_a64linux_v2_m07=MISSING_IMPLEMENTATION` (`08_m07.om` calls Darwin-only `dl_sym_str`/`dl_p64`/`dl_init` on `a64linux`; tracked as follow-up)
