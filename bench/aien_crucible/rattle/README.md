<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# AIEN Crucible v1.0 — Rattle Competitor (`anthropics/rattle`)

Requires an **x86-64 Linux (AVX2 / x86-64-v3)** host with a bootstrapped Rattle compiler (`anthropics/rattle` `3237c1496bb7`).

## Targets

- `crucible_proved`: Full AnTT proof checking + verified MIR-to-x86-64 O3 backend (`o3 = True`, `proved = True`).
- `crucible_unproved`: O3 backend without proof obligations (`o3 = True`, `proved = False`).
- `crucible_dev`: Unoptimized fast-build dev target (`o3 = False`, `proved = False`).

`src/main.rs` uses Rattle's Rust dialect automatically (`.rs` file extension). It matches `bench/aien_crucible/rust/crucible.rs` line-for-line so the only difference between Rust (LLVM), Rust (Forge), and Rattle is the compiler, proof checker, and backend.

## Build and Run on x86-64 Linux

```sh
# 1. Build all three targets against your bootstrapped Rattle checkout
cd bench/aien_crucible/rattle
bazel build --override_module=rattle=/abs/path/to/rattle/rattle \
  //:crucible_proved //:crucible_unproved //:crucible_dev

# 2. Or run directly through the shared harness (automatically detects RATTLE_DIR)
RATTLE_DIR=/abs/path/to/rattle/rattle sh bench/aien_crucible/run.sh --size 262144 --rounds 3 --record
```

## Notes

- Rattle's Rust dialect treats integer overflow, division by zero, and out-of-bounds indexing as panics. Stage 2 explicitly uses `checked_add` so `0xFFFFFFFFFFFFFFF8 + 24` increments `f_ovf` cleanly without panicking or wrapping.
- Status on non-x86-64 hosts (Apple M2 `Darwin_arm64`, DGX Spark `Linux_aarch64`): `NOT_SUPPORTED_ON_ARM64` (`anthropics/rattle` supports x86-64 Linux only).
