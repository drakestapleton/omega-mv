# Receipt: Pure Seeded OM-2 vs. `tczajka/slow-sort` (2026-12-19)

- **Base commit:** `6cef7547ccb36f01dd9efdcbb5ea2edeb4115e46`
- **Scope:** CPU-only host qualification (`a64macos` Apple M2 8 GB RAM and `a64linux` DGX Spark Grace ARMv9 121 GiB RAM). Zero GPU touched.
- **Compiler (`a64linux`):** `seed/out/omc` SHA-256 `7b9a72400e1e701bb2b5226b144a5683564aa9bf43d580caf181b13bcbe9eae7`
- **Compiler (`a64macos`):** `seed/out/omc-macos` SHA-256 `6bd89bf668eedaaa854965cb4dbae398a7cea462f089da1397a1675fab6b7cf4`
- **Compiled `omega_sort` (`a64linux`):** `0d871f7318f26557ad241d90458da7d4258e8f8e17e773a75849780f126bebd9`
- **Compiled `omega_sort` (`a64macos`):** `e3fae7addecadcd87688d4930f8a0736fcfca8df3369d2dba35fc60920ff69f1`
- **Upstream sources:** `https://github.com/tczajka/slow-sort` (`main`):
  - `src/generate.py`: `61affc025e9c1aac3bac60d2fd95c3fa9029729e4e952834e3d697f3849d38b5`
  - `src/sort.cpp`: `1aeb82f16f7bc0c74f2682c00342a92d6590e5cbe11ab9344824c49074fa2068`
  - `src/sort.rs`: `eee76328c0ff97e5d0ec60b8abda5a98b59f97d6a2bddbc95e811f9ead98917b`

## Commands Run

macOS M2 (`a64macos`):

```sh
sh bench/slow_sort/run_bench.sh --phase unit
sh bench/slow_sort/run_bench.sh --phase mutate
sh bench/slow_sort/run_bench.sh --phase bench --timeout 60
```

DGX Spark Grace ARMv9 (`a64linux`, staged in `/tmp/slow-sort-spark` without touching `~/omega-mv`):

```sh
sh /tmp/slow-sort-spark/scripts/run_bench.sh --work /tmp/slow-sort-spark/work --omc /home/drakestapleton/omega-mv/seed/out/omc --phase all --timeout 60
```

## Verification Summary

| Check | Apple M2 (`a64macos`) | DGX Spark (`a64linux`) |
| --- | --- | --- |
| Unit tests vs `LC_ALL=C` GNU `sort --parallel=1` | 10/10 PASS | 10/10 PASS |
| Mutation self-check (`m1` len tie-break, `m2` bucket 0 copy, `m3` LCP off-by-one) | 3/3 CAUGHT (5/10, 3/10, 1/10 failed) | 3/3 CAUGHT (5/10, 3/10, 1/10 failed) |
| Clean `omega_sort` post-mutation re-check | 10/10 PASS | 10/10 PASS |
| 100 MB dataset bit-exact SHA-256 parity | 4/4 EXACT | 4/4 EXACT |

## Raw Result Files

- `docs/evidence/slow-sort-20261219/results_macos_m2.psv`
- `docs/evidence/slow-sort-20261219/results_spark_a64linux.psv`

## DGX Spark Results (`a64linux`, GNU `sort` 9.4, GCC 13.3.0, Rust 1.98.1)

| Dataset (100,000,000 B) | `omega_sort` | GNU `sort --parallel=1` | GCC 13.3.0 `libstdc++` | Rust 1.98.1 `sort_unstable` |
| --- | --- | --- | --- | --- |
| `random.txt` | 1.74 s (`1.53u`/`0.16s`, 477.8 MiB) | 6.54 s (`6.19u`/`0.34s`, 1,242.3 MiB) | 4.25 s (`3.73u`/`0.51s`, 1,026.9 MiB) | 5.78 s (`5.35u`/`0.43s`, 1,336.6 MiB) |
| `slow-libstdc++-16.txt` | 0.49 s (`0.30u`/`0.14s`, 477.8 MiB) | 1.75 s (`1.34u`/`0.38s`, 1,242.3 MiB) | TIMEOUT >60.00 s | 1.19 s (`0.79u`/`0.38s`, 1,384.4 MiB) |
| `slow-libc++-23.txt` | 0.52 s (`0.29u`/`0.18s`, 477.7 MiB) | 1.77 s (`1.36u`/`0.38s`, 1,242.2 MiB) | 3.29 s (`2.73u`/`0.55s`, 1,026.8 MiB) | 1.22 s (`0.79u`/`0.40s`, 1,384.4 MiB) |
| `slow-rust-1.100.txt` | 0.48 s (`0.35u`/`0.08s`, 224.7 MiB) | 0.84 s (`0.66u`/`0.15s`, 482.7 MiB) | 1.52 s (`1.23u`/`0.27s`, 514.8 MiB) | TIMEOUT >60.00 s |

## Apple M2 Results (`a64macos`, `gsort` 9.11, BSD `sort`, Apple Clang 17.0.0 `libc++`, Rust 1.97.1)

| Dataset (100,000,000 B) | `omega_sort` | `gsort --parallel=1` | Apple BSD `sort` | Apple Clang 17.0.0 `libc++` | Rust 1.97.1 `sort_unstable` |
| --- | --- | --- | --- | --- | --- |
| `random.txt` | 2.23 s (`1.36u`/`0.12s`, 479.3 MiB) | 10.03 s (`9.07u`/`0.56s`, 1,228.1 MiB) | 6.24 s (`5.54u`/`0.48s`, 1,237.8 MiB) | 8.05 s (`7.51u`/`0.25s`, 1,153.5 MiB) | 7.05 s (`6.51u`/`0.27s`, 957.0 MiB) |
| `slow-libstdc++-16.txt` | 0.76 s (`0.35u`/`0.07s`, 479.3 MiB) | 3.59 s (`3.27u`/`0.12s`, 1,241.2 MiB) | 2.91 s (`2.23u`/`0.37s`, 1,343.1 MiB) | 5.09 s (`4.58u`/`0.22s`, 1,341.9 MiB) | 1.39 s (`1.00u`/`0.11s`, 1,006.4 MiB) |
| `slow-libc++-23.txt` | 0.76 s (`0.35u`/`0.07s`, 479.3 MiB) | 3.78 s (`3.37u`/`0.19s`, 1,241.2 MiB) | 2.72 s (`2.26u`/`0.23s`, 1,351.4 MiB) | TIMEOUT >60.02 s (1,165.2 MiB) | 1.82 s (`1.02u`/`0.30s`, 1,003.4 MiB) |
| `slow-rust-1.100.txt` | 0.89 s (`0.49u`/`0.06s`, 226.1 MiB) | 1.71 s (`1.48u`/`0.06s`, 481.8 MiB) | 1.64 s (`1.40u`/`0.07s`, 485.9 MiB) | 4.12 s (`3.84u`/`0.09s`, 604.8 MiB) | TIMEOUT >60.01 s (372.1 MiB) |

## Scope Limits & Honest Notes

- Tested toolchain versions differ slightly from upstream `slow-sort`'s pinned versions (GCC 13.3.0 vs GCC 16, Apple Clang 17.0.0 vs Clang 23, Rust 1.97.1/1.98.1 vs Rust 1.100.1). All three quadratic blowups still reproduced cleanly on the installed versions (`gcc_libstdcxx` on Spark, `clang_libcxx` on M2, `rustc_sort_unstable` on both).
- Wall times include piping 100 MB stdout through SHA-256 verification.
- On Spark, GNU `timeout --signal=KILL` sends `SIGKILL`, preventing child `rusage` aggregation into `time -v` on the two timed-out runs (`1.4 MiB` / `0.00u` in `results_spark_a64linux.psv` is the `timeout` wrapper, not the killed sorter).
- `x86linux` and multi-GB inputs: `NOT_RUN`.
- Upstream `tczajka/slow-sort` PR: not opened (single-author repo demonstrating stdlib quadratic inputs; `omega_sort` lives in `omega-mv`).
