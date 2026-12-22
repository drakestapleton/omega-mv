<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# Pure Seeded Omega vs. Rust, Forge 0.2.3 & Rattle (11x9 Maze BFS Race)

`bench/maze_race/` recreates the exact 11x9 (99-cell, 30-move) BFS maze benchmark from https://github.com/bebuu-998/rust-vs-rattle-bfs (`race.sh`), featured in `@zeroxtlt`'s Forge comparison thread, adding **Pure Seeded OM-2** (`omega_maze.om`) and a **zero-heap stack-array Rust/Forge control** (`flat_control.rs`) with full 100% bounds checking active on every language except Rattle (which runs with proofs off).

**What this unlocks:** A single 6.7 KB to 50 KB dependency-free Pure Seeded OM-2 binary (`omega_maze`, zero C, zero LLVM, zero Python) keeps full runtime bounds checks active (`trap 3 BOUNDS`, exit `103`) while running **1.3x to 1.6x faster than Rust LLVM `1.100.1`** on unmodified `race.rt` across all three tested architectures (`x86_64` AMD EPYC 7B12, `a64linux` DGX Spark Grace ARMv9, and `a64macos` Apple Silicon M2), and renders the 60fps side-by-side animated BFS replay videos directly via a Pure Seeded OM-2 SVG generator (`render_video.om`).

## Key Results (250,000 Solves / Batch, Median of 12 Interleaved Runs After 2 Warm-Ups)

Every run on every host verified **byte-for-byte identical 98-cell BFS trace**, `30 moves`, and `total = 7750000`.

### Track A: Exact Upstream `race.rt` vs. Pure Seeded OM-2 `omega_maze.om`

| Host & Scope | Rust `1.100.1` (`-O3`, 100% bounds) | Forge `v0.2.3` (zero-LLVM, 100% bounds) | Rattle `3237c14-1` (`-O3`, 0% bounds, proofs off) | Omega `omega_maze` (OM-2, 100% bounds) |
| --- | --- | --- | --- | --- |
| **DGX Spark `Cortex-X925` 3.9 GHz** (CPU 5, bare-metal `a64linux`) | 104.76 ms (4.4 MB) | 112.51 ms (487 KB) | `BLOCKED_HARDWARE` (ARM64) | **80.97 ms** (**6.7 KB**) |
| **Apple Silicon M2** (bare-metal `a64macos`) | 134.75 ms (482 KB) | 158.75 ms (416 KB) | `BLOCKED_HARDWARE` (ARM64) | **89.98 ms** (**50 KB**) |
| **Google Colab `AMD EPYC 7B12` AVX2** (CPU 0, cloud VM `x86linux`) | 341.73 ms (4.5 MB musl) | 225.36 ms (459 KB glibc) | **179.63 ms** (160 KB static-pie) | 245.81 ms (**15 KB**) |
| *Archived: DGX Spark `Cortex-A725` 2.8 GHz (CPU 3, `a64linux`)* | *179.46 ms* | *197.23 ms* | *`BLOCKED_HARDWARE`* | ***114.30 ms*** |

### Track B: Zero-Heap Stack-Array Control (`flat_control.rs`, `#![forbid(unsafe_code)]`, 100% Bounds-Checked)

Because upstream `race.rt` allocates `Vec`/`VecDeque` on the heap per solve while `omega_maze.om` uses fresh local stack arrays per solve, Track B tests Rust LLVM and Forge v0.2.3 with the exact same flat CSR adjacency and fresh per-call stack arrays (`[usize::MAX; 128]`).

| Host & Scope | Rust `1.100.1` `flat_control.rs` | Forge `v0.2.3` `flat_control.rs` | Omega `omega_maze.om` (from Track A) |
| --- | --- | --- | --- |
| **DGX Spark `Cortex-X925` 3.9 GHz** (CPU 5) | 114.59 ms | **76.57 ms** | 80.97 ms |
| **Apple Silicon M2** | 85.94 ms | **85.78 ms** | 89.98 ms |
| **Google Colab `AMD EPYC 7B12` AVX2** (CPU 0) | 216.25 ms | **195.56 ms** | 245.81 ms |
| *Archived: DGX Spark `Cortex-A725` 2.8 GHz (CPU 3)* | *114.67 ms* | *123.37 ms* | ***114.30 ms*** |

## Honest Notes & Scope

- **Forge version:** Uses the latest public release **Forge v0.2.3** (`1a743bd24ca2`, `https://github.com/0xtlt/forge/releases/tag/v0.2.3`). Forge 0.3.0 from `@zeroxtlt`'s post is unpublished as of 2026-12-20.
- **Rattle scope:** Rattle's compiler only ships for x86-64 Linux with AVX2. On ARM64 hosts (M2 and DGX Spark) it is honestly recorded as `BLOCKED_HARDWARE`. On Google Colab (`AMD EPYC 7B12`, `AVX2=yes`, shared GCE VM), both published SHA-256 hashes from `race.sh` were verified before running; because the container restricts `bwrap --unshare-all`, Rattle executed directly after hash verification.
- **Linkage on Colab x86-64:** `rust_race` and `rust_flat` linked `static-pie` (`x86_64-unknown-linux-musl`, unstripped 4.5 MB), `forge_race` and `forge_flat` linked dynamically against `glibc` (`459 KB`), `rattle_race` linked `static-pie` (`160 KB`), and `omega_maze` linked as a zero-dependency static ELF (`15 KB`).
- **Compiler flag parity:** `omega_maze.om` compiles under `om2` with full runtime bounds checking enabled (proven by `neg_oob_bounds_trap` exiting `103` = `trap 3 BOUNDS`).
- **CPU pinning on DGX Spark:** DGX Spark's Grace CPU mixes `Cortex-A725` (2.8 GHz, CPUs `0..4, 10..14`) and `Cortex-X925` (3.9 GHz, CPUs `5..9, 15..19`). Primary Spark results pin to CPU 5 (`Cortex-X925`); the initial CPU 3 (`Cortex-A725`) run is preserved alongside it.

## Verification & Mutation Self-Check (All 3 Hosts)

- **Unit suite (6/6 PASS on M2, Spark, and Colab):** `t1_maze99` (99 cells, 30 moves), `t2_single` (1-cell `start == goal`), `t3_disconn` (unreachable `path []`), `t4_diamond` (BFS tie-break order), `t5_chain200` (`bfs_large` > 128 cells), and **`neg_oob_bounds_trap`** (neighbor `200` inside `bfs_small` exits `103` = `trap 3 BOUNDS`).
- **Mutation self-check (4/4 CAUGHT on M2, Spark, and Colab):** `m1_skip_reverse`, `m2_skip_visited`, `m3_dfs_pop_back`, and `m4_off_by_one_repeats`. Clean `omega_maze` re-verified 6/6 PASS after mutations.

## Reproduce

```sh
# Full unit + mutation + 14-round interleaved benchmark (auto-enables Rattle on x86_64 Linux + AVX2)
sh bench/maze_race/run_bench.sh --phase all --work /tmp/maze-race-bench --forge-home /path/to/forge_home

# Render 60fps side-by-side MP4 BFS replay via Pure Seeded OM-2 render_video.om
sh bench/maze_race/render_video.sh \
  --psv docs/evidence/maze-race-20261220/results_colab_x86_64.psv \
  --trace /tmp/maze-race-bench/trace_ref.txt \
  --host-id 2 --four-way \
  --out dist/maze_race_x86_64_4way.mp4
```

## 2026-12-22 RCCA Progression (Untraceable Fast Path + `omc` Fixes)

After specializing `bfs_small_fast`/`bfs_large_fast` (eliminating 100% of x86-64 local spilling while keeping 100% bounds checks active) and applying the 2026-12-22 `seed/omc/omc.om` fixes (`canail`, `rg_wbnd`, `CMN #1`, `CMP LSL #12`, `vfill_a`, x86-64 `canonto`/`rep stosq`/`s_while`/`wlmark`), 250k-solve 14-round interleaved medians improved across all three architectures:

| Host & Scope | Rust `race.rt` | Forge `v0.2.3` `race.rt` | Rattle `3237c14-1` (0% bounds) | Rust `flat_control.rs` | Forge `v0.2.3` `flat_control.rs` | Omega `omega_maze` (100% bounds) |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| **DGX Spark `Cortex-X925` (CPU 5, `a64linux`)** | 104.85 ms | 112.51 ms (2026-12-20 ref) | `BLOCKED_HARDWARE` | 114.67 ms | 76.57 ms (2026-12-20 ref) | **61.13 ms** |
| **Apple Silicon M2 (`a64macos`)** | 133.58 ms | 158.75 ms (2026-12-20 ref) | `BLOCKED_HARDWARE` | 85.69 ms | 85.78 ms (2026-12-20 ref) | **83.28 ms** (81.04 idle) |
| **Google Colab `Intel(R) Xeon(R) CPU @ 2.20GHz` (CPU 0, `x86linux` AVX2)** | 533.63 ms | 360.38 ms | 219.13 ms (min 198.67) | 202.51 ms | **190.60 ms** | **217.58 ms** (17 KB) |

On Google Colab `x86_64` (2026-12-22 Intel Xeon vs 2026-12-20 AMD EPYC; ratio comparison), `omega_maze` moved from `1.368x` slower than `rattle_race` to **`0.993x`** (faster on median while keeping 100% bounds checks), `1.091x -> 0.604x` vs `forge_race`, `0.719x -> 0.408x` vs `rust_race`, `1.137x -> 1.074x` vs `rust_flat`, and `1.257x -> 1.142x` vs `forge_flat`. Full receipt and verbatim PSV: [docs/evidence/rcca-competitor-sweep-20261222/RECEIPT.md](../../docs/evidence/rcca-competitor-sweep-20261222/RECEIPT.md).

## Evidence Bundle

All raw 12-sample PSV files, SHA-256 digests, and build/test records are committed under [docs/evidence/maze-race-20261220/](../../docs/evidence/maze-race-20261220/) and [docs/evidence/rcca-competitor-sweep-20261222/](../../docs/evidence/rcca-competitor-sweep-20261222/).
