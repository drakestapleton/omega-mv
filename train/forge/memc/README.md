<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# Compile a finite row function

`omgc --memory` and `omc --memory` dispatch to the same
[`omemcCommand`](main.om) in the [unified compiler](../../../gpu/tile/OMGC.md).
The separate [driver](driver.om) supplies the same function with an argument
offset of one. The merged compiler uses two. Only these entry points
interpret the command line. The fit, emitters and linker are shared.

## Reproduce the small example

On Apple Silicon or AArch64 Linux, from the repository root, run the
following commands. The table contains synthetic inputs. The tests do
not require a checkpoint, GPU, network or installed model runtime.

```sh
set -eu
make -f gpu/tile/omgc.mk OUT_DIR=build/unified check-memory
cd build/unified
./omgc --memory --report 1024 256 128 < memory/table
./omgc --memory --emit-om 1024 256 128 < memory/table > predict.om
./omgc --pack-native predict.om > predict.omg
./omc < predict.omg > predict.a64linux
cmp predict.a64linux memory/portable
./omgc --memory --emit-elf 1024 256 128 < memory/table > direct.a64linux
cmp direct.a64linux memory/emit-elf
```

To run the portable version on a Mac, prepend the target line. Leave the
generated `om2` line intact. From that same build directory run the example.

```sh
{ printf 'target a64macos\n'; cat predict.om; } | ./omc > predict.mac
chmod 700 predict.mac
codesign --force --sign - predict.mac
./predict.mac < memory/ids > reproduced
cmp reproduced memory/table
```

## Interface

The ordinary arguments are `MODE FIRST ROWS WIDTH`. Supply exactly
`ROWS * WIDTH` consecutive bytes on stdin, in row order. `FIRST` sets
the first valid row ID. The ID range ends before `FIRST + ROWS` and fits
in 32 bits. Use between 1 and 4,096 rows for one function. Width is a
multiple of eight bytes between 8 and 264 inclusive. Scans take an extra
block size in rows, with the same per-block limit.

| Mode | Output |
|---|---|
| `--emit-om` | Standalone OM-2 program |
| `--emit-unit` | Library with `omemPredict` |
| `--emit-ans-om`, `--emit-ans-unit` | Portable OM-2 program or library using causal-anchored 4-way 11-bit rANS v2 |
| `--emit-ans-x86-elf`, `--emit-ans-x86` | Linux x86-64 ELF64 executable or raw SysV AMD64 leaf using causal-anchored 4-way 11-bit rANS v2 |
| `--emit-ans-a64-elf`, `--emit-ans-a64` | Linux AArch64 ELF64 executable or raw AAPCS64 leaf using causal-anchored 4-way 11-bit rANS v2 |
| `--ans-object OFFSET ROWS WIDTH TOTAL` | `OMNA02` fragment (64-byte header + FNV-1a checksum + verified v2 payload) for tables up to 4,294,967,296 rows |
| `--link-ans-x86`, `--link-ans-a64` | One Linux x86-64 or AArch64 executable linking up to 16,384 ordered `OMNA02` fragments |
| `--emit-elf`, `--emit-a64` | Linux AArch64 executable or raw function |
| `--emit-mix-elf`, `--emit-mix-a64` | Executable or raw function using signed sums |
| `--report`, `--scan` | Size and fit counts for one block or a stream of blocks |
| `--scan-mix` | Complete AArch64 executable sizes for blocks using signed sums |
| `--scan-ans` | Complete x86-64 ELF64 executable sizes, wins, and `tx[0..2]` / `K[1..4]` histograms for blocks using rANS v2 |
| `--mix-object OFFSET ROWS WIDTH TOTAL K` | A fragment, given its rows and the next row. The final fragment receives row zero as its successor. Use a shared K between 4 and 7. |
| `--link-mix FIRST ROWS WIDTH` | One Linux AArch64 executable, given all fragments in increasing offset order |

Programs read a stream of little-endian unsigned 64-bit IDs and return
one row per request. The ID must be in range. A partial ID or an
out-of-range ID returns 2. Earlier rows can already have been written.
The library accepts a destination measured in 64-bit words. Raw AArch64
functions expect a row ID, destination and **byte** capacity. Raw x86-64
functions follow SysV AMD64 (`rdi=row`, `rsi=dst`, `rdx=byte_capacity`).
Both rANS v2 leaves return `0`, `2` (domain/capacity), or `61`
(malformed/tampered payload or descriptor). They need a compatible caller
and do not run through the SI2 test leaf.

The compiler returns 2 on bad arguments, 61 for a rejected input and 70
for an I/O failure. Direct fragment and link output to fresh, empty,
seekable files. Discard the output after any nonzero exit, as a failed
link may already have written a prefix. Keep all programs, fragments
and reports as private as the original rows.

## Exactness and cost

The [fitter](fit.om) tries constant, linear, quadratic and multilinear
Boolean forms for each 64-bit lane. It reconstructs every input word
before emitting the program. The [alternative emitter](mix_a64.om)
consumes a stream of signed coefficients for every request. The requested
ID changes signs while the access order stays fixed.

The [causal-anchored 4-way 11-bit rANS v2 backend](ans.om) (with native
[x86-64](ans_x86.om), native [AArch64](ans_a64.om), [multi-shard
linker](ans_link.om), and [portable OM-2](ans_om.om) emitters) replaces
cyclic sums + global Rice coding with:
- Bijective byte transforms (`tx=0` FP8 sign-below-magnitude, `tx=1` INT8 zigzag, `tx=2` raw unsigned).
- Parity-free telescoping differences `c(i) = z(i) - z(i+1)` and closing term `c(n-1) = z(n-1) + z(0)`, recovered obliviously with all `n` terms participating via `sum_{i>=x} c(i) - sum_{i<x} c(i) = 2*z(x)` (branchless sign mask only).
- Causal running-anchor cancellation (`am=0` plain diff, `am=1` truncating running mean using a single per-row 36-bit reciprocal with zero per-column division, `am=2` running max) removing the convolution penalty and centering heterogeneous column scales with zero stored `z(0)` or per-column metadata.
- Up to `K=4` column contexts (each selecting its own `am_k`) clustered with pure-integer Q8 cross-entropy refinement, compacted to omit empty buckets, encoded with 4-way interleaved 11-bit byte-renormalized rANS (`M=2048`, `L=65536`) using packed 32-bit LUT entries `(sym<<23)|(freq<<11)|(slot-cum)`, branchless first-byte renormalization, single-block `K=1` specialization, and independent exact round-trip verification before emitting.
- Multi-shard streaming `OMNA02` objects (`--ans-object`) and O(1)-RAM linking (`--link-ans-x86`, `--link-ans-a64`) supporting up to 16,384 blocks (4,294,967,296 rows) with O(log B) descriptor lookup and fixed-size executable backpatching.

None of the backends perform an input-indexed fetch from a stored row table.
All can encode as much information as the input. Exact representation alone
gives no size or latency guarantee.

## Reproduce on x86-64 Linux

```sh
set -eu
make -f gpu/tile/omgc.mk OUT_DIR=build/unified check-memory
make -f gpu/tile/omgc.mk OUT_DIR=build/unified check-memory-proof
```

`check-memory` compares output against both the original standalone
driver and a declaration-ordered build for all 21 modes (11 original + 10
rANS v2). It tests fragment joins, incomplete/duplicate/out-of-order/corrupt
inputs, strict `omega-inspector` scans on `ordered.om`, `--emit-om`, and
`--emit-ans-om`, five shapes across ordered/reversed/permuted queries,
five synthetic 256x128 distributions (`--structured`, `--fp8`,
`--sparse-fp8`, `--hetero-fp8`, `--ple-outlier`) asserting rANS v2 beats
both raw size and `--scan-mix`, an 8,192x128 (1 MiB) 32-shard linked
executable on both native x86-64 and `qemu-aarch64-static` (when
installed), out-of-range/short ID (`rc=2`), and 1-bit payload/descriptor
tamper (`rc=61`) controls.

`check-memory-proof` replays the zero-axiom Evidentia `OMEV02` proof
[`proofs/memc/telescoping.evp`](../../../proofs/memc/telescoping.evp)
(`telescoping.omev2`, `61` decls, `axiom_mask=0`) covering causal predictor
round-trip over Grothendieck `Z`, general N-step all-terms telescoping recovery,
and exact 8-bit `Byte8` bijectivity for FP8 rotation and INT8 zigzag, along
with negative (`rc=76`) and tamper (`rc=74`) controls.

```sh
make -f gpu/tile/omgc.mk OUT_DIR=build/unified check-memory-guest ARM64_KERNEL="$image"
```

Supply a local uncompressed Linux ARM64 test Image with PL011, procfs
and initramfs. The diskless guest compiles source and images again, runs
two enumeration programs and checks every response for four executables
on ordered, reversed and permuted requests. It includes upper and lower
range errors and a short ID. The [frontend](qwen4.om) for reading model
files is compile-checked only. `qemu-aarch64-static` emulated AArch64
execution passes for `ans_a64.om` and `--link-ans-a64`; real model input,
JIT execution, physical AArch64 execution of the new rANS v2 additions,
and physical GPU qualification are **NOT_RUN** in this suite. Shipped
`seed/out/omc*` binaries remain at `v1.0.0`.

## Source

The original 15 Omega files here came from the Spark Forge workspace on
2026-12-20, based on `80b2ef78a4961c125b8dca5b50860e9571fdde43`.
The files were uncommitted when imported. Their sorted sha256sum
manifest, using repository-relative paths, has SHA-256
`c4c6bbd05c11ec90f3b595c149b71d2c596714831264b8d62dc3980fdcd59f8f`.
This snapshot includes the shared `omemcMixTerm` emitter plus the
causal-anchored 4-way 11-bit rANS v2 backend (`ans.om`, `ans_x86.om`,
`ans_a64.om`, `ans_link.om`, `ans_om.om`). The batch runtime is separate
and is not linked into the compiler. The Rung-6 manifest includes the
sixteen library files. The remaining four supply the standalone driver,
example data, exhaustive test and checkpoint frontend.
