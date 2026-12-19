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

Side-by-side Apple M2 (`Darwin_arm64`, 3-round median wall / minimum CPU, commit `81783474b` for `Omega (omc H3)` and compiled/JIT peers; PHP/Ruby/Perl carried from the C2 15-compiler sweep on the same machine):

| Rank (Steady) | Language / Compiler | Status | Exec Wall (ms, med) | CPU (ms, min) | Throughput (MiB/s) | Cold Build (ms) | Cold Start (Build+Run ms) | Binary (KB) |
|---:|---|---|---:|---:|---:|---:|---:|---:|
| 1 | Rust 1.100.1 (Forge v0.2.3) | `EXACT` | 167.61 | 160.00 | 381.8 | 188.10 | 355.71 | 450.9 |
| 2 | Rust 1.100.1 (LLVM -O) | `EXACT` | 175.27 | 170.00 | 365.2 | 855.72 | 1030.99 | 480.6 |
| 3 | C++20 (Clang -O3) | `EXACT` | 178.23 | 170.00 | 359.1 | 1001.00 | 1179.23 | 35.1 |
| 4 | Fortran (GFortran 15 -O3) | `EXACT` | 187.25 | 180.00 | 341.8 | 601.42 | 788.67 | 34.0 |
| 5 | **Omega (omc H3, pure seeded)** | **`EXACT`** | **192.61** (min 187.67) | **180.00** | **332.3** | **15.54 (#1)** | **208.15 (#1)** | **32.4 (#1)** |
| 6 | C++20 (GCC 15 -O3) | `EXACT` | 192.75 | 170.00 | 332.0 | 1049.71 | 1242.46 | 33.6 |
| 7 | Go 1.24 (gc) | `EXACT` | 254.54 | 240.00 | 251.4 | 379.88 | 634.42 | 2364.1 |
| 8 | Swift 6.2 (-O) | `EXACT` | 309.74 | 300.00 | 206.6 | 2271.27 | 2581.01 | 76.3 |
| 9 | Java 17 (OpenJDK C2 JIT) | `EXACT` | 368.91 | 460.00 | 173.5 | 658.63 | 1027.54 | 9.2 |
| 10 | Lua 5.4 (PUC-Rio VM) | `EXACT` | 6849.55 | 6180.00 | 9.3 | 0.00 | 6849.55 | - |
| 11 | JavaScript (Deno 2.9 V8) | `EXACT` | 8522.15 | 8060.00 | 7.5 | 0.00 | 8522.15 | - |
| 12 | JavaScript (Node v22 V8) | `EXACT` | 9471.84 | 9200.00 | 6.8 | 0.00 | 9471.84 | - |
| 13 | **Firelang (`--system` AOT, `305c74f94`)** | **`EXACT`** | **9737.78** (min 9592.28) | **9120.00** | **6.6** | **46.88** | **9784.66** | **48.8** |
| 14 | PHP 8.4 (Zend VM, C2 sweep) | `EXACT` | 24662.34 | 24490.00 | 2.6 | 0.00 | 24662.34 | - |
| - | Ruby 2.6 (YARV) | `TIMEOUT_35s` | >35000 (806.99 on 1 MiB) | - | 1.2 (1 MiB) | 0.00 | - | - |
| - | Perl 5 | `TIMEOUT_35s` | >35000 (1528.09 on 1 MiB) | - | 0.7 (1 MiB) | 0.00 | - | - |
| - | C++ Unchecked (Control) | `DISQUALIFIED_CTRL` | - | - | - | 878.80 | - | 35.1 |

### Additional Recorded Competitors (Spark `Linux_aarch64` & x86-64 Linux)

| Language / Compiler | Host / Scope | Status | Exec Wall (ms, med) | CPU (ms, min) | Throughput (MiB/s) | Cold Build (ms) | Binary (KB) |
|---|---|---|---:|---:|---:|---:|---:|
| **Omega (`omc`, `305c74f94`)** | DGX Spark (`Linux_aarch64`) | `EXACT` | **154.02** | **150.00** | **415.5** | **7.20** | **16.0** |
| **Metal-lang (`--io --opt a64`, `305c74f94`)** | DGX Spark (`Linux_aarch64`, built via `metal-cross` + `qemu-x86_64`, run natively on AArch64) | `EXACT` | **1310.79** | **1300.00** | **48.8** | **19.60** | **32.6** |
| **Rattle (`anthropics/rattle`)** | `bench/aien_crucible/rattle/` (`proved`, `unproved`, `dev`) | `NOT_SUPPORTED_ON_ARM64` | - | - | - | - | - |

*Note:* Omega H3 (`192.61 ms` median) and GCC 15 (`192.75 ms` median) are separated by `0.14 ms` (`0.07%`), within run-to-run jitter; GCC 15 was faster on min wall (`182.20` vs `187.67 ms`) and CPU (`170.00` vs `180.00 ms`). Rust LLVM uses `-O` (`opt-level=2`) with default unwind panics while Rust Forge uses `-O -C panic=abort`; C++ and Fortran use `-O3`.

### Omega Compiler Progression (G3 -> H1 -> H2 -> H3 on 64 MiB AIEN Crucible)

| Milestone | Key Upgrades in `seed/omc/omc.om` | Exec Wall (ms) | CPU (ms) | Throughput (MiB/s) | Binary (KB) | Speedup vs G3 |
|---|---|---:|---:|---:|---:|---:|
| G3 Baseline (`08641c6fd`) | Prior 14-program Forge-beating compiler | 277.30 | 270.00 | 230.8 | 48.5 | 1.00x |
| H1 (`a4093753a`) | Range-proved casts, `pow2 mul -> LSL`, inline ranges, loop-local reg recycling (`HISTORY.tsv:34`; prior unrecorded solo run was `252.32 ms`) | 268.48 (min 259.24) | 250.00 | 238.4 | 48.5 | 1.03x |
| H2 (`a5bd109f7`) | Nested branchless `if/else-if`, `ORN`/`BIC`, shifted-reg ALU, logical-imm `ORR`/`EOR`, MSB `CMP`, `sp_rhs_atom` lookahead | 209.34 | 200.00 | 305.7 | 48.5 | 1.32x |
| **H3 (`81783474b`)** | **Multi-pin globals, guarded-break `BR X16` rep (16 sites), `wlmark` fix, `fn_inl==3` const-fold, zero-copy `recl_rw`, 64-bit loop const hoist** | **189.19** (solo) / **192.61** (H4 side-by-side) | **180.00** | **338.3 / 332.3** | **32.4** | **1.47x / 1.44x** |

### Hardware Scope

- `host_cpu_macos_a64=HOST_VERIFIED` (Apple M2, `Darwin_arm64`, all 15 compilers + 1 adversarial control)
- `host_cpu_spark_a64=HOST_VERIFIED` (DGX Spark AArch64, `gate_crucible.sh` 3/3 golden vectors + 7/7 tamper mutants)
- `qemu_x86_64=EXERCISED_EMULATED` (Omega `x86linux` cross-compiled bit-exact parity)
- `physical_gb10_gpu=NOT_RUN` (CPU benchmark only)
