# Receipt: Pure Seeded OM-2 Maze BFS Race vs. Rust, Forge v0.2.3 & Rattle (2026-12-20)

- **Scope:** CPU-only host benchmarks (`a64macos` Apple Silicon M2, `a64linux` DGX Spark Grace ARMv9 `Cortex-X925` & `Cortex-A725`, and `x86linux` Google Colab `AMD EPYC 7B12` AVX2 VM). Zero GPU touched.
- **Upstream benchmark:** `https://github.com/bebuu-998/rust-vs-rattle-bfs` (`race.sh`), referenced in `https://x.com/zeroxtlt/status/2134586321960153351`.
- **Base `omega-mv` commit (`spark/main`): `80b2ef78a4961c125b8dca5b50860e9571fdde43` (bench authored atop local `4d378f011`; zero compiler changes).

## Toolchain & Source SHA-256 Digests

| Item | Version / SHA-256 |
| --- | --- |
| `seed/out/omc-macos` (`a64macos`) | `6bd89bf668eedaaa854965cb4dbae398a7cea462f089da1397a1675fab6b7cf4` |
| `seed/out/omc` (`a64linux`) | `7b9a72400e1e701bb2b5226b144a5683564aa9bf43d580caf181b13bcbe9eae7` |
| `seed/out/omc-x86_64` (`x86linux`) | `8c1be04509e56faf54863b5a6c2f2663c5ad8dfce3b0b91f9682349a877a30f8` |
| `rustc` (all 3 hosts) | `1.100.1 (20ddd0171 2026-11-25)` |
| `forge` (all 3 hosts) | `v0.2.3 (1a743bd24ca2, stable channel)` |
| `rattle` (`x86_64-linux` only) | `3237c14-1` (archive `4d1c2af7b9edb14b70ed5a2db8db6e2b75b8c9723425e0686201b0b14277f7ad`, bin `f33002fbf311d44a0c1d4df229dbcbed5bdb06e401a992fb12f615fdc35747e0`) |
| `bench/maze_race/race.txt` | `93a3af5936d4d6cd9a8fd57c9ae524e347943f0bb2846443f7e25f2050ca1c41` |
| `bench/maze_race/race.rt` | `155fd66327eaf979bc55cf1e9a2b6269c54a06875b1f079e36d60656a4c0dc7b` |
| `bench/maze_race/flat_control.rs` | `fcf6759702ba6104c10fa042a257d7f1b65846a7d1a47cce5f67132ebe288990` |
| `bench/maze_race/omega_maze.om` | `2afd3fce022f08cbff83728633de626a0f9cd4bdc6c8937ee8c0911d62604868` |

## `monons` Clock Sanity Verification

- Apple Silicon M2 (`a64macos`, 200 ms `sleepns`): `202,378,583 ns` (202.38 ms)
- DGX Spark (`a64linux`, 200 ms `sleepns`): `200,083,032 ns` (200.08 ms)

## Verification Summary (All 3 Hosts)

| Check | Apple M2 (`a64macos`) | DGX Spark (`a64linux`) | Google Colab (`x86linux`, AVX2) |
| --- | --- | --- | --- |
| Unit tests (`t1..t5`) vs `rust_race` | 5/5 PASS | 5/5 PASS | 5/5 PASS |
| Bounds-check negative control (`neg_oob_bounds_trap`) | PASS (exit `103`) | PASS (exit `103`) | PASS (exit `103`) |
| Mutation self-check (`m1..m4`) | 4/4 CAUGHT | 4/4 CAUGHT | 4/4 CAUGHT |
| Clean post-mutation re-check | 6/6 PASS | 6/6 PASS | 6/6 PASS |
| 14-round trace parity (`98 cells`, `30 moves`, `total=7750000`) | EXACT | EXACT | EXACT |

## Raw Result Files

- `docs/evidence/maze-race-20261220/results_macos_m2.psv`
- `docs/evidence/maze-race-20261220/results_spark_a64linux_cpu5_x925.psv`
- `docs/evidence/maze-race-20261220/results_spark_a64linux_cpu3_a725.psv`
- `docs/evidence/maze-race-20261220/results_colab_x86_64.psv`

## Measured Medians (250,000 Solves / Batch, 12 Samples After 2 Warm-Ups)

### Google Colab `x86-64 Linux AVX2` (`AMD EPYC 7B12`, 2 vCPU, `taskset -c 0`, cloud VM)

| Contender | Track | Bounds Checked | Median (ms) | Min (ms) | Max (ms) | Size |
| --- | --- | --- | --- | --- | --- | --- |
| `rust_race` | `A_race_rt` | 100% | 341.7276 | 332.0672 | 398.6633 | 4.5 MB (static-pie musl, debuginfo) |
| `forge_race` | `A_race_rt` | 100% | 225.3616 | 220.4903 | 323.0129 | 459 KB (dynamic glibc) |
| `rattle_race` | `A_race_rt` | 0% | **179.6330** | 175.7192 | 216.3477 | 160 KB (static-pie, proofs off) |
| `omega_maze` | `A_race_rt` | 100% | 245.8085 | 236.5075 | 417.6166 | **15 KB** (static ELF) |
| `rust_flat` | `B_flat_ctrl` | 100% | 216.2518 | 207.7784 | 245.5235 | 4.5 MB (static-pie musl, debuginfo) |
| `forge_flat` | `B_flat_ctrl` | 100% | **195.5589** | 187.7282 | 240.2114 | 459 KB (dynamic glibc) |

### DGX Spark `a64linux` (`Cortex-X925` 3.9 GHz, CPU 5, bare-metal)

| Contender | Track | Bounds Checked | Median (ms) | Min (ms) | Max (ms) | Size |
| --- | --- | --- | --- | --- | --- | --- |
| `rust_race` | `A_race_rt` | 100% | 104.7624 | 104.3928 | 110.5701 | 4.4 MB |
| `forge_race` | `A_race_rt` | 100% | 112.5106 | 112.3105 | 112.8563 | 487 KB |
| `rattle_race` | `A_race_rt` | 0% | `BLOCKED_HARDWARE` | NA | NA | NA |
| `omega_maze` | `A_race_rt` | 100% | **80.9672** | 80.8212 | 81.1563 | **6.7 KB** |
| `rust_flat` | `B_flat_ctrl` | 100% | 114.5877 | 110.5720 | 116.2061 | NA |
| `forge_flat` | `B_flat_ctrl` | 100% | **76.5699** | 74.9217 | 93.4557 | NA |

### DGX Spark `a64linux` (Archived `Cortex-A725` 2.8 GHz, CPU 3, bare-metal)

| Contender | Track | Bounds Checked | Median (ms) | Min (ms) | Max (ms) |
| --- | --- | --- | --- | --- | --- |
| `rust_race` | `A_race_rt` | 100% | 179.4609 | 174.2204 | 189.0612 |
| `forge_race` | `A_race_rt` | 100% | 197.2250 | 193.2299 | 204.4313 |
| `omega_maze` | `A_race_rt` | 100% | **114.2958** | 111.5372 | 120.4366 |
| `rust_flat` | `B_flat_ctrl` | 100% | 114.6697 | 112.1787 | 116.8487 |
| `forge_flat` | `B_flat_ctrl` | 100% | 123.3680 | 120.0059 | 136.2356 |

### Apple Silicon M2 `a64macos` (bare-metal)

| Contender | Track | Bounds Checked | Median (ms) | Min (ms) | Max (ms) | Size |
| --- | --- | --- | --- | --- | --- | --- |
| `rust_race` | `A_race_rt` | 100% | 134.7543 | 128.3104 | 153.0227 | 482 KB |
| `forge_race` | `A_race_rt` | 100% | 158.7452 | 156.0340 | 240.8443 | 416 KB |
| `rattle_race` | `A_race_rt` | 0% | `BLOCKED_HARDWARE` | NA | NA | NA |
| `omega_maze` | `A_race_rt` | 100% | **89.9790** | 87.8868 | 99.2165 | **50 KB** |
| `rust_flat` | `B_flat_ctrl` | 100% | 85.9369 | 84.0824 | 113.3729 | 482 KB |
| `forge_flat` | `B_flat_ctrl` | 100% | **85.7755** | 83.9378 | 113.1600 | 415 KB |

## Honest Scope Notes

- Forge `v0.3.0` is unpublished as of 2026-12-20; all Forge runs use public release `v0.2.3`.
- Rattle ran without `bwrap --unshare-all` on Google Colab because the container runtime restricts user namespaces; both upstream SHA-256 hashes matched identically before execution.
- Colab VM (`AMD EPYC 7B12`) is shared cloud hardware, which explains occasional upper-tail spikes (`max_ms` ~417 ms on `omega_maze`, ~398 ms on `rust_race`, ~323 ms on `forge_race`) while medians across 12 interleaved rounds remained tight.
- `dist/maze_race_x86_64_4way.mp4`, `dist/maze_race_spark.mp4`, and `dist/maze_race_m2.mp4` are generated locally (excluded from git) via Pure Seeded OM-2 `bench/maze_race/render_video.om` + `rsvg-convert` + `ffmpeg`.
