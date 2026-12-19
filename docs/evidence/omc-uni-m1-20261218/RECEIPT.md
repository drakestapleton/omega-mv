# Unified Rung-6 `omc` Milestone 1 Qualification Receipt (2026-12-18)

## What This Unlocks

`seed/out/omc` (along with `seed/out/omc-macos` and `seed/out/omc-x86_64`) now acts as a single unified Pure Seeded OM-2 compiler grown deterministically from the 408-byte `seed0.hex` seed through Rung-5 `omc_boot` (`seed/omc/omc.om`, kept untouched and frozen) into Rung-6. Existing zero-arg `omc < in.om > out` pipelines stay 100% bit-compatible and zero-regression, while `.omi` infix source, `--target` / `--mode` / `--out` CLI flags, and `om-mod` / `OMMD01` module bundling, sealing, and tamper-checked verification now run natively inside `omc` with zero Perl, zero Python, and zero C scaffolding on the build or delivery path.

## Audit & Hardware Scope

- **Date (UTC):** `2026-12-19` (milestone batch `2026-12-18`)
- **Base commit (`origin/main`):** `ae3e955435d5fc0af9324367f299a6166388e43c`
- **Integrated source commit (pre-receipt):** `9f1d453f552540c671c299dade0f6dc404b81ca2`
- **Frozen Rung-5 `seed/omc/omc.om` SHA-256:** `2da855ad72af473b2ea1ccdf040545e2bcfb2674a096cf07a7b44e342722f6b4` (zero modifications)
- **Hosts verified:**
  - DGX Spark (`Linux_aarch64`, 20-core Grace CPU) in isolated `/tmp/` checkout
  - Apple Silicon Mac (`Darwin_arm64`)
- **GPU silicon status:** `physical_gb10_gpu=NOT_RUN` (CPU compiler, frontend, bootstrap, and host/cross-target qualification only; zero GPU hardware claims)
- **Protected paths untouched:** `seed/omc/omc.om`, `tests/gates/`, `.aien/`, `train/forge/`

## Cold 408-Byte Bootstrap & 3x2 Cross-Host Bit-Exact Reproducibility

### Cold Bootstrap on DGX Spark (`Linux_aarch64`)

Command run in isolated `/tmp/` checkout of `9f1d453f552540c671c299dade0f6dc404b81ca2`:

```sh
timeout --kill-after=10s 120s sh seed/omega-from-seed.sh
timeout --kill-after=10s 120s sh seed/omega-from-seed.sh --verify
```

Observed results:

- Rung-0..4: `seed0` (408 bytes), `hex1` (776 bytes), `asm2` (2464 bytes), `om4.bin` (16200 bytes) PASS.
- Rung-5 `omc_boot` 3-stage fixpoint: `dfa14d05c086d8eca776fb0627a1d2e0af4091bedd476a102ff15f0766be32bc` PASS (`diaggen` identity PASS, `SIZE_RECORD PASS cases=8`, all 4 names-pass probes PASS).
- Rung-6 `omc_compose` + `seed/omc/uni/omc-uni.units` -> `uni_stage1 -> uni_stage2 == uni_stage3` bit-exact fixpoint: `3fe7a67ebfae45c073329736d229d7c9b825689607f4a6148c7e60b2ac173354` PASS (`RC=0`).
- Read-only `--verify` replay: PASS (`RC=0`, zero tracked file mutations).

### Cross-Host Bit-Exact Compiler Artifacts (Spark `Linux_aarch64` vs Mac `Darwin_arm64`)

| Artifact | Target | Size (bytes) | Spark (`Linux_aarch64`) SHA-256 | Mac (`Darwin_arm64`) SHA-256 | Cross-Host Parity |
|---|---|---:|---|---|---|
| `seed/out/omc` | `a64linux` | 1,183,732 | `3fe7a67ebfae45c073329736d229d7c9b825689607f4a6148c7e60b2ac173354` | `3fe7a67ebfae45c073329736d229d7c9b825689607f4a6148c7e60b2ac173354` | `BIT_EXACT` |
| `seed/out/omc-macos` | `a64macos` | 1,255,072 | `75150c3c026772e4f2a5c9a607cbcbe8795e9017f2d4b1cb37474054606af811` | `75150c3c026772e4f2a5c9a607cbcbe8795e9017f2d4b1cb37474054606af811` | `BIT_EXACT` (`codesign --verify` PASS) |
| `seed/out/omc-x86_64` | `x86linux` | 2,492,345 | `8d1d59e6246bf64c4ce055f8c41ddae9d2517f5b0254b088bfcc9b3bd704d717` | `8d1d59e6246bf64c4ce055f8c41ddae9d2517f5b0254b088bfcc9b3bd704d717` | `BIT_EXACT` |

## Full 6-Stage `verify-compiler.sh` & AIEN Crucible 64 MiB Performance

Commands:

- Spark (`Linux_aarch64`): `timeout --kill-after=10s 120s sh seed/omc/verify-compiler.sh ./seed/out/omc`
- Mac (`Darwin_arm64`): `BASE_OMC="$HOME/.local/bin/omc" sh seed/omc/verify-compiler.sh ./seed/out/omc-macos`

| Stage | DGX Spark (`Linux_aarch64`) | Apple Silicon (`Darwin_arm64`) |
|---|---|---|
| `[1/6] gate-corpus.sh` | `PASS` (`targets=15 skipped=0 preexisting=0`) | `PASS` (`targets=11 skipped=4 preexisting=0`) |
| `[2/6] gate_diff.om` | `PASS` (`cases=32`) | `PASS` (`cases=32`, 0 divergences vs `BASE_OMC`) |
| `[3/6] gate_enc.om` | `PASS` (`tags=2`, `probe-vf`, `probe-vtconv`, `probe-enhelp`) | `PASS` (`tags=2`, `probe-vf`, `probe-vtconv`, `probe-enhelp`) |
| `[4/6] compiler suites` | `PASS` (all 8 suites: range, simd, fma, regalloc, recursion, params8, global-view, contracts-v2) | `PASS` (`GATE-MACOS-LIB PASS`, all 18 checks) |
| `[5/6] AIEN Crucible gate` | `PASS` (`golden=3/3 mutants=7/7`) | `PASS` (`golden=3/3 mutants=7/7`) |
| `[5/6] AIEN Crucible 64 MiB` | `EXACT` `155.77 ms` (`min 155.76 ms`, `410.9 MiB/s`; verify run `174.74 ms` under load vs Rung-5 `169.73 ms`, M0 baseline `155.87 ms`, zero regression) | `EXACT` `192.63 ms` (`min 192.15 ms`, `332.2 MiB/s` vs `BASE_OMC` `213.64 ms`, M0 baseline `192.59 ms`, zero regression) |
| `[6/6] gate-uni-m1.sh` | `PASS` (`checks=25`) | `PASS` (`checks=25`) |

## Unified Gate (`gate-uni-m1.sh`) Positive & Negative Controls (25/25 PASS)

1. Plain OM-1 & OM-2 zero-arg stdin-to-stdout compile & run (`rc=42`, `rc=75` + `uni-om2-ok`), >70 KiB multi-chunk `a_rdin` forwarding (`rc=61`), `om2 diag` positive (`omc-site`, `rc=37`) & negative (`rc=3`, `omc-diag 1 code=3`, empty stdout), `om2 fmt` canonical output & idempotence.
2. `.omi` infix via `omi\n` header & `--mode omi` (`rc=42`) plus fail-closed negative controls: invalid operator `**` (`rc=2`, empty stdout) and chained comparison `1 < x < 10` (`rc=8`, empty stdout).
3. CLI flags `--target a64macos` (Mach-O `cffaedfe0c000001` + `codesign --verify` + run `rc=55` on Darwin), `--target a64linux` (ELF64 `EM_AARCH64` + run `rc=55` on Spark), `--target x86linux` (ELF64 `EM_X86_64`), `--out <file>`, plus fail-closed negative controls: `--bogus-flag` (`rc=2`, empty stdout), `--target bogus99` (`rc=2`), `--out` file not created on frontend failure (`rc=2`).
4. `om-mod` / `OMMD01` directly through `$OMC`: `bundle` (`.omi` + `.om` -> `rc=42`), `key` (64-hex SHA-256), `seal` (80-byte `OMMD01`), `verify` (`CACHE_HIT`, `rc=0`), plus 5 negative controls: 1-bit artifact tamper (`rc=4`), 1-bit manifest digest tamper (`rc=4`), 1-bit magic tamper (`rc=1`), source drift (`rc=2`), and binary `OMMD01` stdin auto-detect (`CACHE_HIT` + 1-bit tamper `rc=4`).
5. Rung-6 self-host fixpoint via `omc_compose` (`uni_s2 == uni_s3` bit-exact on both Spark and macOS + `.omi` smoke test `rc=42`).

## Author Mutation Self-Checks (15/15 Mutants Killed)

- Composer (`omc_compose.om`, 5/5 killed): dropped `r_cur` rename (`error 7`), disabled bare `om2` strip (`error 16`), emitted `target a64linux` (`error 25`), disabled `text`-line skip (text preservation failure), disabled `fn main` rename (`error 10`).
- Frontend (`uni_{cli,dispatch,main}.om`, 5/5 killed by `gate-uni-m1.sh`): unknown-flag accept (`3d`), skipped `omi` auto-detect (`2a`), injected `target a64linux` (`3b`, `error 25`), ignored `OMMD01` tamper (`4d`), truncated `a_rdin` to 1 chunk (`1c`).
- Bootstrap & gate (`birth.om`, `gate-uni-m1.sh`, 5/5 killed): Rung-5 compiler lacking `omi` (`2a`, `rc=1`), non-idempotent `om2 fmt` wrapper (`1f`, `rc=1`), 64 KiB `a_rdin` truncation wrapper (`1c`, `rc=1`), unknown gate flag `--bogus` (`rc=2`), missing `b_uh3` declaration in `birth.om` (`error 3`).
