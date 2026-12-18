# Evidence Receipt: AIEN Crucible v1.0 Multi-Language Benchmark (Milestones C1-C2)

- **Date:** 2026-12-18
- **Repository:** `omega-mv`
- **Base Commit (C1 landed):** `0b6a25873` (`d54d040a6` on GitHub mirror)
- **Compiler Pin:** `seed/out/omc` Milestone G3 (`a64linux` `92941a6b3e3e97785478ce594419af71f56831d2905a23b7e1254a205bc133a9`, `x86linux` `587083beea8944d5444185685020288dc4ad757a0f3f1de241c1ca91cce1cb8c`, `a64macos` `b1a1be8963f2a21de46c28b4a4c256bf4716d93e08b86852b304adb933ed9af7`)
- **Hardware Scope:**
  - `host_cpu_macos_a64=HOST_VERIFIED` (Apple M2 `Darwin_arm64`, 12 languages / 15 compilers + 1 adversarial control)
  - `host_cpu_spark_a64=HOST_VERIFIED` (DGX Spark AArch64 `gate_crucible.sh` 3/3 golden vectors + 7/7 tamper mutants)
  - `qemu_x86_64=EXERCISED_EMULATED` (Omega `x86linux` static ELF bit-exact parity on `n=4096`)
  - `physical_gb10_gpu=NOT_RUN` (CPU systems language benchmark; GPU untouched)

## 1. Golden Reference Verification & 7/7 Single-Bit Tamper Gate (`gate_crucible.sh`)

Command:
```sh
sh bench/aien_crucible/gate_crucible.sh
```

Observed on Apple M2 (`a64macos`) and DGX Spark (`a64linux`):
- `n=4096` (`1.0 MiB`): `AIEN_CRUCIBLE v1 n=4096 valid=3493 ovf=241 oob=204 tag=158 cyc=114 root=c9904fccd26ba485b2ebba96ec8adf2f5add1723693ebb230f971a6129ae9295`
- `n=65536` (`16.0 MiB`): `AIEN_CRUCIBLE v1 n=65536 valid=55894 ovf=3855 oob=3247 tag=2540 cyc=129 root=a41cf257a28ca8bfbc53983c612dafc9f79c0e623e30901dccbda30b3caa8a01`
- `n=262144` (`64.0 MiB`): `AIEN_CRUCIBLE v1 n=262144 valid=223575 ovf=15421 oob=12986 tag=10162 cyc=920 root=341a1c148e6d038fad44c70e11c2ca1d9e9c0a685ecaa52089e84d0202aea416`
- Negative tamper controls (7/7 mutants caught, every mutant alters the 256-bit SHA-256 Merkle root):
  1. `M1` Stage 1 bitmask tamper -> root changed (`PASS`)
  2. `M2` Stage 2 overflow guard weakened -> fault count + root changed (`PASS`)
  3. `M3` Stage 3 Myers NFA step tamper -> root changed (`PASS`)
  4. `M4` Stage 4 MXFP4 `E2M1` LUT tamper -> root changed (`PASS`)
  5. `M5` Stage 5 graph cycle hash tamper -> root changed (`PASS`)
  6. `M6` Stage 6 VM opcode tamper -> root changed (`PASS`)
  7. `M7` Stage 6 SHA-256 constant tamper -> root changed (`PASS`)
- Result: `AIEN_CRUCIBLE_C1_GATE PASS golden=3/3 mutants=7/7`

## 2. Adversarial Unchecked-Overflow Negative Control (Stage 2)

Compiling `bench/aien_crucible/cpp/crucible.cpp` with `-DUNCHECKED_WRAP` removes the Stage 2 64-bit overflow check so `0xFFFFFFFFFFFFFFF8ULL + 24ULL` wraps silently to `16 <= 248`.
- `n=4096` output: `AIEN_CRUCIBLE v1 n=4096 valid=3734 ovf=0 oob=204 tag=158 cyc=116 root=8bc41e8c048697934f93dbd4e5c89a888c9ff4313243013ae08b4495da0f0cfc`
- Expected: `valid=3493 ovf=241 ... root=c9904fccd26ba485...`
- Harness verdict: `DISQUALIFIED_CTRL` (verified on both `n=4096` and `n=262144`).

## 3. Multi-Language Benchmark Runs (`Darwin_arm64`, Idle Apple M2)

Commands:
```sh
sh bench/aien_crucible/run.sh --size 4096 --rounds 3 --timeout 60 --record
sh bench/aien_crucible/run.sh --size 262144 --rounds 3 --timeout 45 --record --only omega,cpp_clang,cpp_gcc15,rust_llvm,rust_forge,swift,fortran,go,java,node,deno,cpp_unchecked_ctrl
sh bench/aien_crucible/run.sh --size 262144 --rounds 1 --timeout 35 --record --only lua,php,ruby,perl
```

### Summary Table (`n=262144` / `64.0 MiB` + `n=4096` / `1.0 MiB` Verification)

| Language / Compiler | `1 MiB` (`4096`) Status & Wall (ms) | `64 MiB` (`262144`) Status & Wall (ms) | `64 MiB` CPU (ms) | `64 MiB` MiB/s | Build (ms) | Cold Start (Build+64MiB ms) | Binary (KB) |
|---|---|---|---|---:|---:|---:|---:|
| Rust 1.100.1 (Forge v0.2.3) | `EXACT` 5.45 | `EXACT` 167.97 | 160.00 | 381.0 | 163.15 | 331.12 | 450.9 |
| Rust 1.100.1 (LLVM -O) | `EXACT` 5.65 | `EXACT` 177.78 | 170.00 | 360.0 | 804.22 | 982.00 | 480.6 |
| C++20 (GCC 15 -O3) | `EXACT` 18.21 | `EXACT` 179.51 | 170.00 | 356.5 | 729.91 | 909.42 | 33.6 |
| C++20 (Clang 17 -O3) | `EXACT` 5.11 | `EXACT` 181.32 | 170.00 | 353.0 | 461.20 | 642.52 | 35.1 |
| Fortran (GFortran 15 -O3) | `EXACT` 6.14 | `EXACT` 185.25 | 180.00 | 345.5 | 552.61 | 737.86 | 34.0 |
| Go 1.24 (gc) | `EXACT` 7.08 | `EXACT` 250.06 | 240.00 | 255.9 | 317.92 | 567.98 | 2364.1 |
| **Omega (omc G3)** | **`EXACT` 6.84** | **`EXACT` 277.30** | **270.00** | **230.8** | **14.82** | **292.12** | **48.5** |
| Swift 6.2 (-O) | `EXACT` 7.98 | `EXACT` 305.85 | 300.00 | 209.3 | 1899.19 | 2205.04 | 76.3 |
| Java 17 (OpenJDK C2 JIT) | `EXACT` 55.50 | `EXACT` 361.38 | 440.00 | 177.1 | 458.39 | 819.77 | 9.2 |
| Lua 5.4 (PUC-Rio VM) | `EXACT` 99.09 | `EXACT` 6207.95 | 6180.00 | 10.3 | 0.00 | 6207.95 | - |
| JavaScript (Deno 2.9 V8) | `EXACT` 156.32 | `EXACT` 7940.42 | 7870.00 | 8.1 | 0.00 | 7940.42 | - |
| JavaScript (Node v22 V8) | `EXACT` 197.89 | `EXACT` 9332.79 | 9090.00 | 6.9 | 0.00 | 9332.79 | - |
| PHP 8.4 (Zend VM) | `EXACT` 416.06 | `EXACT` 24662.34 | 24490.00 | 2.6 | 0.00 | 24662.34 | - |
| Ruby 2.6 (YARV) | `EXACT` 806.99 | `TIMEOUT_35s` | - | - | 0.00 | - | - |
| Perl 5 | `EXACT` 1528.09 | `TIMEOUT_35s` | - | - | 0.00 | - | - |
| C++ Unchecked (Control) | `DISQUALIFIED_CTRL` | `DISQUALIFIED_CTRL` | - | - | 894.16 | - | 35.1 |

## 4. Honest Gaps & Engineering Findings

- Omega (`omc G3`) takes **#1 overall in Cold Build (`14.82 ms`, 11x-128x faster than every other compiled language)** and **#1 overall in Total Cold-Start (Build + 64 MiB Execute = `292.12 ms`)**, beats Swift 6.2 (`305.85 ms`) and Java 17 C2 (`361.38 ms`) in steady-state execution, and beats Lua/Deno/Node/PHP by `22x-89x`.
- In steady-state execution alone, Omega (`277.30 ms`) trails Rust Forge (`167.97 ms`), Rust LLVM (`177.78 ms`), GCC 15 (`179.51 ms`), Clang 17 (`181.32 ms`), Fortran (`185.25 ms`), and Go (`250.06 ms`) by `1.11x-1.65x`, pointing directly at hardware `ROR` lowering and small helper inlining inside `crucible.om`'s SHA-256 and Stage 6 VM loops as the next concrete integer-codegen targets.
- No external `.c` or `.py` files were added to `omega-mv` (Pure-Omega Guard Rule #11 respected cleanly).
