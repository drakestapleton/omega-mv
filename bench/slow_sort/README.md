<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# Pure Seeded Omega vs. `tczajka/slow-sort`

`bench/slow_sort/omega_sort.om` is a 100% Pure Seeded OM-2 streaming line sorter (zero C, zero `gcc`, zero Python) built to test Omega directly against the four 100,000,000-byte adversarial datasets from https://github.com/tczajka/slow-sort across both Apple Silicon macOS (`a64macos`) and DGX Spark Grace ARMv9 Linux (`a64linux`).

**What this unlocks:** A single-threaded, dependency-free Omega binary (`omega_sort`) beats GNU `sort`, Apple BSD `sort`, GCC `libstdc++`, Apple Clang++ (`libc++`), and Rust (`sort_unstable` / `ipnsort`) in both wall time and peak memory on every 100 MB dataset across both platforms, reproducing zero quadratic blowups while all three standard-library introsort implementations time out past 60 seconds on their adversarial inputs.

## How It Works

Instead of introsort with a heapsort fallback (which degrades to quadratic byte work on variable-length strings when two long equal or near-equal strings collide inside heapsort), [omega_sort.om](omega_sort.om) uses:

- **Iterative 257-way MSD radix sort** (`0` = terminated at current depth, `1..256` = byte `0..255`), stored in growable `global ... *` runtime pools (`enlarge`) with an explicit work stack (largest bucket pushed first to keep stack depth logarithmic).
- **LCP prefix skipping** (`lcp_advance`): when all strings in a bucket share the same byte and none terminate, scan straight to the first differing or terminating byte in one pass.
- **Bottom-up merge sort** (`sort_small_merge`) for buckets of size `<= 32` (never heapsort).
- **1 MiB buffered stdout** with direct uncopied writes for lines over 64 KiB.

## Verified Results: DGX Spark Grace ARMv9 (`a64linux`, 2026-12-19)

CPU-only run (121 GiB RAM, Ubuntu 24.04 AArch64, GNU `sort` 9.4, GCC 13.3.0 `libstdc++`, Rust 1.98.1 `sort_unstable`), piped into `sha256sum` under `/usr/bin/time -v`. `omega_sort` matched `LC_ALL=C sort --parallel=1` bit-for-bit on all 4/4 datasets.

| Dataset (100 MB) | Omega `omega_sort` | GNU `sort --parallel=1` | GCC 13.3.0 `libstdc++` | Rust 1.98.1 `sort_unstable` |
| --- | --- | --- | --- | --- |
| `random.txt` (25,000,000 lines) | **1.74 s** (`1.53u`/`0.16s`, **477.8 MiB**) | 6.54 s (`6.19u`/`0.34s`, 1,242.3 MiB) | 4.25 s (`3.73u`/`0.51s`, 1,026.9 MiB) | 5.78 s (`5.35u`/`0.43s`, 1,336.6 MiB) |
| `slow-libstdc++-16.txt` (25,000,026 lines) | **0.49 s** (`0.30u`/`0.14s`, **477.8 MiB**) | 1.75 s (`1.34u`/`0.38s`, 1,242.3 MiB) | **TIMEOUT >60.00 s** | 1.19 s (`0.79u`/`0.38s`, 1,384.4 MiB) |
| `slow-libc++-23.txt` (25,000,110 lines) | **0.52 s** (`0.29u`/`0.18s`, **477.7 MiB**) | 1.77 s (`1.36u`/`0.38s`, 1,242.2 MiB) | 3.29 s (`2.73u`/`0.55s`, 1,026.8 MiB) | 1.22 s (`0.79u`/`0.40s`, 1,384.4 MiB) |
| `slow-rust-1.100.txt` (8,408,785 lines) | **0.48 s** (`0.35u`/`0.08s`, **224.7 MiB**) | 0.84 s (`0.66u`/`0.15s`, 482.7 MiB) | 1.52 s (`1.23u`/`0.27s`, 514.8 MiB) | **TIMEOUT >60.00 s** |

## Verified Results: Apple M2 (`a64macos`, 2026-12-19)

8 GB RAM, macOS ARM64, GNU `gsort` 9.11, Apple BSD `sort`, Apple Clang 17.0.0 (`libc++`), Rust 1.97.1 (`sort_unstable`), piped into `shasum -a 256` under `/usr/bin/time -l`. `omega_sort` matched `LC_ALL=C gsort --parallel=1` bit-for-bit on all 4/4 datasets.

| Dataset (100 MB) | Omega `omega_sort` | GNU `gsort --parallel=1` | Apple BSD `sort` | Apple `clang++` (`libc++`) | Rust 1.97.1 `sort_unstable` |
| --- | --- | --- | --- | --- | --- |
| `random.txt` (25,000,000 lines) | **2.23 s** (`1.36u`/`0.12s`, **479.3 MiB**) | 10.03 s (`9.07u`/`0.56s`, 1,228.1 MiB) | 6.24 s (`5.54u`/`0.48s`, 1,237.8 MiB) | 8.05 s (`7.51u`/`0.25s`, 1,153.5 MiB) | 7.05 s (`6.51u`/`0.27s`, 957.0 MiB) |
| `slow-libstdc++-16.txt` (25,000,026 lines) | **0.76 s** (`0.35u`/`0.07s`, **479.3 MiB**) | 3.59 s (`3.27u`/`0.12s`, 1,241.2 MiB) | 2.91 s (`2.23u`/`0.37s`, 1,343.1 MiB) | 5.09 s (`4.58u`/`0.22s`, 1,341.9 MiB) | 1.39 s (`1.00u`/`0.11s`, 1,006.4 MiB) |
| `slow-libc++-23.txt` (25,000,110 lines) | **0.76 s** (`0.35u`/`0.07s`, **479.3 MiB**) | 3.78 s (`3.37u`/`0.19s`, 1,241.2 MiB) | 2.72 s (`2.26u`/`0.23s`, 1,351.4 MiB) | **TIMEOUT >60.02 s** (1,165.2 MiB) | 1.82 s (`1.02u`/`0.30s`, 1,003.4 MiB) |
| `slow-rust-1.100.txt` (8,408,785 lines) | **0.89 s** (`0.49u`/`0.06s`, **226.1 MiB**) | 1.71 s (`1.48u`/`0.06s`, 481.8 MiB) | 1.64 s (`1.40u`/`0.07s`, 485.9 MiB) | 4.12 s (`3.84u`/`0.09s`, 604.8 MiB) | **TIMEOUT >60.01 s** (372.1 MiB) |

Notes on scope:

- Across both hosts, all three targeted quadratic blowups reproduced against the installed toolchains: GCC 13.3.0 `libstdc++` (Spark), Apple Clang 17.0.0 `libc++` (MacBook M2), and Rust `sort_unstable` (`1.97.1` on M2, `1.98.1` on Spark). Upstream `slow-sort` pins GCC 16, Clang 23, and Rust 1.100.1.
- Wall times include piping 100 MB into SHA-256 verification.
- On Spark's two `TIMEOUT(>60s)` runs, `timeout --signal=KILL` prevented GNU `time -v` from collecting child `rusage`, so peak RSS/CPU for those two killed runs are omitted rather than reporting `timeout`'s own 1.4 MiB wrapper footprint.

## Reference SHA-256 Digests (8/8 EXACT across M2 and Spark)

| Dataset | Output SHA-256 |
| --- | --- |
| `random.txt` | `2cbdf2318529f3f6559682e853d1b28da57da7c184fc9d40d8e09162c7fcc4c7` |
| `slow-libstdc++-16.txt` | `c1e158372525007fdfc28a7df1bf8951cf01984e23b7f3a368f4d00bdabdb605` |
| `slow-libc++-23.txt` | `33f2c405da12edf7c84cabbe0d9c161013bb25ae2d27f40d525155ccb90cf7b6` |
| `slow-rust-1.100.txt` | `80fe84be8b79f8a7ba4a962ac7552a95d440ff8972832c25adee07fdd9ba41cd` |

## Toolchain & Source Digests

| Item | Version / SHA-256 |
| --- | --- |
| `seed/out/omc` (`a64linux`, Rung-6 M6) | `7b9a72400e1e701bb2b5226b144a5683564aa9bf43d580caf181b13bcbe9eae7` |
| `seed/out/omc-macos` (`a64macos`, Rung-6 M6) | `6bd89bf668eedaaa854965cb4dbae398a7cea462f089da1397a1675fab6b7cf4` |
| `omega_sort` (`a64linux` binary) | `0d871f7318f26557ad241d90458da7d4258e8f8e17e773a75849780f126bebd9` |
| `omega_sort` (`a64macos` binary) | `e3fae7addecadcd87688d4930f8a0736fcfca8df3369d2dba35fc60920ff69f1` |
| Upstream `src/generate.py` | `61affc025e9c1aac3bac60d2fd95c3fa9029729e4e952834e3d697f3849d38b5` |
| Upstream `src/sort.cpp` | `1aeb82f16f7bc0c74f2682c00342a92d6590e5cbe11ab9344824c49074fa2068` |
| Upstream `src/sort.rs` | `eee76328c0ff97e5d0ec60b8abda5a98b59f97d6a2bddbc95e811f9ead98917b` |

## Verification & Mutation Self-Check (Both Hosts)

- **Unit suite (10/10 PASS on both macOS M2 and DGX Spark):** empty input, single line with/without trailing `\n`, empty lines mixed with text, high bytes `0x80..0xff`, 1,000 identical 10 KB strings, 64 reverse-sorted 50 KB shared-prefix strings, two 1 MB strings mixed with 50,000 short lines, 100,000 random mixed-length lines, and a 23-line strict-prefix chain hitting `sort_small_merge`.
- **Mutation self-check (3/3 CAUGHT on both macOS M2 and DGX Spark):**
  - `mutant1_no_len_tiebreak` (`gt la lb` returns `0` instead of `1` in `cmp_lines`): 5/10 failed (caught).
  - `mutant2_skip_bucket0_copy` (skips copying terminated bucket `0` back from `tmp` to `recs`): 3/10 failed (caught).
  - `mutant3_lcp_off_by_one` (`lcp_advance` returns `d + 1` instead of `d` on mismatch): 1/10 failed (caught).
  - Clean `omega_sort` re-verified: 10/10 passed on both hosts.

## Evidence Bundle

Raw machine-readable results and checksums are recorded under [docs/evidence/slow-sort-20261219/](../../docs/evidence/slow-sort-20261219/).

## Reproduce

All downloaded sources, compiled binaries, and 400 MB of generated inputs stay in `/tmp/slow-sort-bench` (or pass `--work <dir>`).

```sh
sh bench/slow_sort/build.sh
sh bench/slow_sort/run_bench.sh --phase all --timeout 60
```
