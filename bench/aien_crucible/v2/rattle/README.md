<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# AIEN Crucible v2.0 - Rattle Competitor (`anthropics/rattle`)

Status on ARM64 hosts: **`NOT_SUPPORTED_ON_ARCH`** on both Apple M2 (`Darwin_arm64`) and DGX Spark (`Linux_aarch64`).
`anthropics/rattle` (`3237c1496bb7`) targets **x86-64 Linux (AVX2 / x86-64-v3)** only, and neither Bazel nor Rattle runs on Apple Silicon or AArch64 Linux.

## Targets (`BUILD.bazel`)

Mirrors the v1.0 Bazel setup in `bench/aien_crucible/rattle/BUILD.bazel`:

- `crucible_v2_proved`: Full AnTT proof checking + verified MIR-to-x86-64 O3 backend (`o3 = True`, default `proved = True`).
- `crucible_v2_unproved`: O3 backend without proof obligations (`o3 = True`, `proved = False`).
- `crucible_v2_dev`: Unoptimized fast-build dev target (`o3 = False`, `proved = False`).

## Source Provenance

`src/main.rs` is an exact byte-for-byte copy of `bench/aien_crucible/v2/rust/crucible_v2_pure.rs` (commit `90356b996`, SHA-256 `907316c073256d48c1b2a50d51afb93479fdb6b92fb4489104a0e2cdcfd12fa9`, 4,954 lines, 169,928 bytes) so there are zero syntax or algorithmic differences relative to the pure Rust reference.

## Build and Run on x86-64 Linux

```sh
cd bench/aien_crucible/v2/rattle
bazel build --override_module=rattle=/abs/path/to/rattle/rattle \
  //:crucible_v2_proved //:crucible_v2_unproved //:crucible_v2_dev

./bazel-bin/crucible_v2_proved --profile quick --mode pure
./bazel-bin/crucible_v2_proved --profile standard --mode pure
```

Update `local_path_override` in `MODULE.bazel` or pass `--override_module=rattle=/abs/path/to/rattle/rattle` as shown above.

## Verification Status

| Check | Host / Toolchain | Status | Notes |
| --- | --- | --- | --- |
| Rattle Bazel build (`crucible_v2_*`) | Apple M2 (`Darwin_arm64`) | `NOT_SUPPORTED_ON_ARCH` | x86-64 Linux AVX2 only; `bazel` not installed |
| Rattle Bazel build (`crucible_v2_*`) | DGX Spark (`Linux_aarch64`) | `NOT_SUPPORTED_ON_ARCH` | x86-64 Linux AVX2 only |
| `rustc` syntax & `quick` parity check | `rustc 1.97.1 (8bab26f4f 2026-07-14)` | `EXACT` (`14/14`) | 0 warnings; `ALL` hash `74194a0ddcea865917918aa5f8becb8b4f33a2bf902bb405e05d5f1dd53df1c6` |
| `rustc` syntax & `quick` parity check | `rustc 1.100.1 (20ddd0171 2026-11-25)` | `EXACT` (`14/14`) | 2 warnings (`suspicious_runtime_symbol_definitions` on `read`/`write` lines 2786-2787); same `ALL` hash |
| Negative control (`--cfg mutant_M01`) | `rustc 1.97.1` | `CAUGHT` | `status=DISQUALIFIED_OVF`, `ovf=0`, `hash=1a78b2704c5b3ca9595084992bc00210379f8ecfd1666a754754fdb1cf703a58` |

## x86-64 Linux Dialect & Stdlib Notes

Because Rattle itself cannot run on ARM64, its AnTT proof checker and `@rattle//library/std` coverage for Crucible v2.0 are **NOT_RUN**. When running on an x86-64 Linux host, note that `src/main.rs` (exact `crucible_v2_pure.rs`) uses:

- `std::fs`, `std::io`, `std::net::{Shutdown, TcpListener, TcpStream}`, `std::sync::atomic`, `std::sync::Arc`, `std::thread`, `std::time::{Duration, Instant}`.
- One `unsafe` pointer write in M07 (`ptr.add(i).write(h)` at line 2713).
- `#[cfg(unix)] extern "C"` bindings to POSIX `pipe`, `read`, `write`, `close` in M08 (lines 2783-2858).

If Rattle rejects `unsafe`, `extern "C"`, or any of those `std` modules during `crucible_v2_proved`, record the exact compiler/proof error and verdict code rather than silently changing the shared source.
