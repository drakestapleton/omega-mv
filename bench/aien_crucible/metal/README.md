<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# AIEN Crucible v1.0 — Metal-lang Competitor (`ParkerrDev/metal-lang`)

Pure Metal `task` (`crucible.metl`) implementing all 6 stages of the AIEN Crucible v1.0 with static `u64` / byte buffers, explicit wrapping arithmetic (`wrap_add`, `wrap_sub`, `wrap_mul`), unsigned bitwise ops (`bit`, `bor`, `bxor`, `bnot`, `ushr`, `shl`), and zero external libraries.

## Build and Run

- **x86-64 Linux (native compiler):**
  ```sh
  ./metal build bench/aien_crucible/metal/crucible.metl --io --opt --no-solver -o /tmp/crucible_metal
  /tmp/crucible_metal 262144
  ```
- **AArch64 Linux (cross-compiled with `metal-cross` via `qemu-x86_64`, executed natively on AArch64):**
  ```sh
  qemu-x86_64 ./metal-cross build bench/aien_crucible/metal/crucible.metl --io --opt --no-solver --target aarch64 -o /tmp/crucible_metal
  /tmp/crucible_metal 262144
  ```
- **Shared harness:**
  ```sh
  METAL_DIR=/path/to/metal-lang sh bench/aien_crucible/run.sh --size 262144 --rounds 3 --only omega,metal
  ```

Note: Static `words`/`buf` declarations allocate capacity for up to `n=262144` (64 MiB), and CLI arguments outside `0..262144` are rejected cleanly.
