<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# AIEN Crucible v2.0 Golden Reference Vectors

Every `<profile>/<M>.txt` file contains the canonical stdout line (excluding variable timing/CT `metrics=`) verified bit-for-bit at `SEED = 0x4149454E43525543` across three independent implementations:

- Pure Seeded Omega (`bench/aien_crucible/v2/omega/`, `omc` `target a64macos`, `4cd986869`)
- C++20 Clang (`bench/aien_crucible/v2/cpp/`, `Apple clang 17`, `-O3 -ffp-contract=off`, `ea53c69e4`)
- Rust LLVM (`bench/aien_crucible/v2/rust/`, `rustc 1.97.1`, `-C opt-level=3`, `90356b996`)

## Status

| Profile | Directory | Status | Suite Root (`pure`) | Suite Root (`stdlib`) |
|---|---|---|---|---|
| `quick` | `expect/v2/quick/` | Locked (`M01..M14`, 3-way verified) | `74194a0ddcea865917918aa5f8becb8b4f33a2bf902bb405e05d5f1dd53df1c6` | `684db141ad104c3b1894eeb3eef66d559b300a42390bf78bba6bbc5b78ebf101` |
| `standard` | `expect/v2/standard/` | Locked (`M01..M14`, 3-way verified) | `ac5954f1d3747b3dd73bd29253a151aef80622680aa9cccb3bc49ee0cb22dd66` | `677fa0207a5b17b1b88dc89d0ba9e4ea0ea6d8721d9ac14b2ef3b218f6137c73` |
| `stress` | `expect/v2/stress/` | `NOT_RUN` (generate on DGX Spark or dedicated window) | pending | pending |

## Generating `stress` vectors

Run all three reference binaries with `--profile stress --mod all`, assert identical 64-hex `hash=` values across `omega`, `cpp_clang`, and `rust_llvm` for every module `M01..M14`, and strip ` metrics=.*` before saving `expect/v2/stress/M01.txt .. M14.txt`, `ALL_pure.hash`, and `ALL_stdlib.hash`.
