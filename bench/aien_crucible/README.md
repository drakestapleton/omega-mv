# The AIEN Crucible v1.0

The **AIEN Crucible** is a zero-dependency, 0-ULP, bit-for-bit systems and general-purpose language benchmark. Every language and compiler must run six tightly coupled bit-level stages in RAM from the same deterministic adversarial stream, catch malformed headers and 64-bit integer wrap traps without undefined behavior, and print the exact 256-bit FIPS 180-4 SHA-256 Merkle root.

No external libraries, no `libcrypto` or `zlib`, no floating-point drift, and no escape hatches. If a compiler or implementation drops a single bit or lets an integer wrap silently in Stage 2, its Merkle root diverges and the harness marks it `DISQUALIFIED`.

## What It Tests (6 Stages Sealed by One SHA-256 Root)

1. **Stage 1 (Non-Aligned Bitstream):** Golomb-Rice + rANS decoding across non-byte-aligned bit offsets.
2. **Stage 2 (Adversarial Fault Quarantine):** Deterministic injection of `0xFFFFFFFFFFFFFFF8 + 24` 64-bit wrap traps, out-of-bounds slices, and invalid tags. Every trap must be caught and counted exactly.
3. **Stage 3 (Bit-Parallel Myers NFA):** 64-state bit-parallel edit-distance automaton + byte-class mixing over every surviving payload byte.
4. **Stage 4 (0-ULP MXFP4 Fixed-Point Tensor + Symplectic Step):** Exact 4-bit `E2M1` + shared shift dot product and 4-step integer conservation update.
5. **Stage 5 (Graph Cycle Isolation + 128-Bit Canonical Sort):** Flat-arena functional-graph cycle walk followed by lexicographical 128-bit `(hi, lo)` sort.
6. **Stage 6 (16-Opcode Register VM + FIPS 180-4 SHA-256 Merkle Seal):** 64-step 8-register VM over every record, folded into 1024-byte leaves hashed with pure-source FIPS 180-4 SHA-256 into one final 256-bit Merkle root.

Full mathematical specification: [`SPEC.md`](SPEC.md).

## Reproducible Commands

```sh
# 1. Verify Omega reference against all 3 golden vectors + 7 single-bit tamper mutants
sh bench/aien_crucible/gate_crucible.sh

# 2. Quick 1 MiB (n=4096) verification and timing across every installed language
sh bench/aien_crucible/run.sh --size 4096 --rounds 3

# 3. Full 64 MiB (n=262144) benchmark across all compiled, JIT, and VM languages
sh bench/aien_crucible/run.sh --size 262144 --rounds 3 --timeout 45 --record
```

## Recorded Apple M2 (`Darwin_arm64`) Scoreboard

All 15 compilers and runtimes across 12 distinct languages match the golden `n=4096` (`1 MiB`) Merkle root `c9904fccd26ba485b2ebba96ec8adf2f5add1723693ebb230f971a6129ae9295`, and all 13 completing entries on `n=262144` (`64 MiB`) match `341a1c148e6d038fad44c70e11c2ca1d9e9c0a685ecaa52089e84d0202aea416`. The adversarial `C++ Unchecked (Control)` (`-DUNCHECKED_WRAP`) is automatically caught and marked `DISQUALIFIED_CTRL`.

Full append-only log: [`HISTORY.tsv`](HISTORY.tsv).

### Full 64 MiB (`n=262144`, `223,575` valid frames, `15,421` ovf / `12,986` oob / `10,162` tag / `920` cyc)

| Rank (Steady) | Language / Compiler | Status | Exec Wall (ms) | Throughput (MiB/s) | Cold Build (ms) | Cold Start (Build+Run ms) | Binary (KB) |
|---:|---|---|---:|---:|---:|---:|---:|
| 1 | Rust 1.100.1 (Forge v0.2.3) | `EXACT` | 167.97 | 381.0 | 163.15 | 331.12 | 450.9 |
| 2 | Rust 1.100.1 (LLVM -O) | `EXACT` | 177.78 | 360.0 | 804.22 | 982.00 | 480.6 |
| 3 | C++20 (GCC 15 -O3) | `EXACT` | 179.51 | 356.5 | 729.91 | 909.42 | 33.6 |
| 4 | C++20 (Clang 17 -O3) | `EXACT` | 181.32 | 353.0 | 461.20 | 642.52 | 35.1 |
| 5 | Fortran (GFortran 15 -O3) | `EXACT` | 185.25 | 345.5 | 552.61 | 737.86 | 34.0 |
| 6 | Go 1.24 (gc) | `EXACT` | 250.06 | 255.9 | 317.92 | 567.98 | 2364.1 |
| 7 | **Omega (omc G3, pure seeded)** | **`EXACT`** | **277.30** | **230.8** | **14.82** | **292.12 (#1)** | **48.5** |
| 8 | Swift 6.2 (-O) | `EXACT` | 305.85 | 209.3 | 1899.19 | 2205.04 | 76.3 |
| 9 | Java 17 (OpenJDK C2 JIT) | `EXACT` | 361.38 | 177.1 | 458.39 | 819.77 | 9.2 |
| 10 | Lua 5.4 (PUC-Rio VM) | `EXACT` | 6207.95 | 10.3 | 0.00 | 6207.95 | - |
| 11 | JavaScript (Deno 2.9 V8) | `EXACT` | 7940.42 | 8.1 | 0.00 | 7940.42 | - |
| 12 | JavaScript (Node v22 V8) | `EXACT` | 9332.79 | 6.9 | 0.00 | 9332.79 | - |
| 13 | PHP 8.4 (Zend VM) | `EXACT` | 24662.34 | 2.6 | 0.00 | 24662.34 | - |
| - | Ruby 2.6 (YARV) | `TIMEOUT_35s` | >35000 (806.99 on 1 MiB) | 1.2 (1 MiB) | 0.00 | - | - |
| - | Perl 5 | `TIMEOUT_35s` | >35000 (1528.09 on 1 MiB) | 0.7 (1 MiB) | 0.00 | - | - |
| - | C++ Unchecked (Control) | `DISQUALIFIED_CTRL` | - | - | 894.16 | - | 35.1 |

### Hardware Scope

- `host_cpu_macos_a64=HOST_VERIFIED` (Apple M2, `Darwin_arm64`, all 15 compilers + 1 adversarial control)
- `host_cpu_spark_a64=HOST_VERIFIED` (DGX Spark AArch64, `gate_crucible.sh` 3/3 golden vectors + 7/7 tamper mutants)
- `qemu_x86_64=EXERCISED_EMULATED` (Omega `x86linux` cross-compiled bit-exact parity)
- `physical_gb10_gpu=NOT_RUN` (CPU benchmark only)
