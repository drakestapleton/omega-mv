# Omega Realizer Rung 4 Verification Receipt (2026-12-18)

## What This Unlocks

Two separate typed domain-specific languages (**DSL 1: physical-units formulas** and **DSL 2: bounded state machines**) now compile together into **one zero-FFI static native binary** using 100% pure seeded Omega (`.om`), linking real `core/physis` dimensional/affine/valuation checks, real `omega-inspector` `pz_scan_om` loop-bound and hazard inspection, real 672-byte Goldilocks `F_p` `OMSC01` sealing, and real FIPS 180-4 SHA-256 verification. Zero Python, zero C, zero `gcc`, and zero internal FFI are used on the compile or run path.

## Artifact Hashes and Environment

| Item | Value |
| --- | --- |
| Base commit | `aa3b64132` (`omega-mv`, branch `swarm-r4-dsl-235808d3`) |
| Spark compiler (`~/omega-mv/seed/out/omc`) | `2c13a7631353cddd95a52185333657c8fd03156db0cca6d4e834ce55c4ec9186` |
| macOS compiler (`seed/out/omc-macos`) | Apple Silicon ARM64 Mach-O (local check) |
| Spark `omega-inspector` core deps (`defs`, `codec`, `capsule`, `eng_pnp_zeon`) | Streamed verbatim from `~/workspace/omega-inspector/src/core/` |
| Spark `dsl_fuse` binary (`a64linux`, cleaned from `/tmp/r4_dsl`) | `4800605a8ffcc3c3982559369f8866d28b0b69fb447577fa3809b90170accc7a` |
| Spark `fused_dsl_app` (static ELF64 ARM aarch64, zero FFI) | `27089c23086b1839b944314a9fecfae18eb7764332bd97fb2e627335e12a9928` |
| Spark `fused.om` (`2268 B`) | `f5ff93458eaf8d80862a38d1bcaeb5c32341eace193d74d271a8ba64b08151a4` |
| Spark `fused.omrz` (`672 B` `OMSC01` + `32 B` SHA-256 + `8 B` len + `fused.om`) | `e9725593d19b379f770624070eebd8f289c96cb9f901ef5bcb56304d16d54639` |
| Shared `fused.oir` (`omega.ng.ir.v2` text contract, identical on Spark & macOS) | `d0d7ae5bb3ddcbe271848c0d6f624edfbca9e80ebc783f34721f14f4e2d5f30e` |
| macOS `dsl_fuse` binary (`a64macos`, cleaned from `/tmp/r4_dsl`) | `89f767a8b308efec61957ac308b98954b91c73942f47123e5d14276e7706dca8` |
| macOS `fused_dsl_app` (Mach-O 64-bit ARM64, zero FFI) | `4a872addedf3851eff8c0a99c934ee7daabd9f6d3ded2d50a34ccd45ed3c7597` |
| macOS `fused.om` (`2284 B`, includes `target a64macos`) | `6697b5608140e24f9cff87d1c8bd7fb02eb00a30386e871b79f554a68e2826a1` |
| macOS `fused.omrz` | `33850133c4aa800c611166f9e555fbac26351f2d94448e299c3748c285d8d8b5` |

*Scope:* CPU-only execution (`GPU=NOT_RUN`, `:18080` untouched, `BOARD.md` untouched).

## Verification Summary (DGX Spark AArch64 + Apple Silicon macOS)

| Gate | Check / Command | Spark Result | macOS Result |
| --- | --- | --- | --- |
| Build | `sh realizer/dsl/build.sh` | `PASS` (`4800605a...`) | `PASS` (`89f767a8...`) |
| `selftest` | `dsl_fuse selftest` | `PASS` (`SELFTEST_ALL_PASS`) | `PASS` (`SELFTEST_ALL_PASS`) |
| Positive fusion + execute | `compile` -> `verify` -> `omc` -> `fused_dsl_app` | `PASS` (`FUSED_OK state=0 val=354 last_formula=2 steps=3`) | `PASS` (`FUSED_OK state=0 val=354 last_formula=2 steps=3`) |
| Neg 1a: `10:J + 5:USD` | `compile n1a.dsl pos.fsm ...` | `PASS` (refused `rc=71`) | `PASS` (refused `rc=71`) |
| Neg 1b: `300:K_abs + 280:K_abs` | `compile n1b.dsl pos.fsm ...` | `PASS` (refused `rc=71`) | `PASS` (refused `rc=71`) |
| Neg 2a: unbounded FSM (no `bound`) | `compile pos.dsl n2.fsm ...` | `PASS` (refused `rc=63`) | `PASS` (refused `rc=63`) |
| Neg 2b: unreachable FSM state | `compile pos.dsl n2u.fsm ...` | `PASS` (refused `rc=63`) | `PASS` (refused `rc=63`) |
| Neg 3a: 1-byte flip in `OMSC01` (offset `100`) | `verify t_cap.omrz` | `PASS` (refused `rc=61`) | `PASS` (refused `rc=61`) |
| Neg 3b: 1-byte flip in payload (offset `720`) | `verify t_pay.omrz` | `PASS` (refused `rc=61`) | `PASS` (refused `rc=61`) |
| Cleanup | `rm -rf /tmp/r4_dsl` | `PASS` (`SPARK_TMP_CLEANED=1`) | `PASS` |

## Honest Gaps

1. **Emission format:** `realizer/dsl/` emits pure seeded OM-2 compiled by `seed/out/omc[-macos]` plus an `omega.ng.ir.v2` text contract file (`fused.oir`); it does not yet invoke `seed/ng/ngas` or `seed/ng/src/opt.om` to emit binary `OSC1IR\0` v10 bytes inside `dsl_fuse`.
2. **DSL 1 arithmetic scope:** Integer 64-bit arithmetic with outward-rounded integer intervals (`core/physis/intervals.om`). Automatic unit-prefix scaling conversions and IEEE `f64` transcendentals are not implemented in Rung 4.
3. **Full 5-organ `OMRZ01` envelope:** `dsl_fuse` seals Gates 1 (`omc`), 2 (`pz_scan_om` + 672-byte `OMSC01`), and 3 (`core/physis`). Gates 4 (`OM4D02` causal replay) and 5 (`evidentia_kernel_v2` `.omev2` proof replay) stay in `realizer/src/rz_admit_organs.om` and are not linked into `dsl_fuse`.
4. **Live Spark `~/omega-mv` untouched:** Verification streamed the minimal source set into isolated `/tmp/r4_dsl` without modifying Spark's checkout, live `:18080`, GPU, or `BOARD.md`.
5. **Unpushed workspace branch:** Committed locally on `swarm-r4-dsl-235808d3` per assignment; not pushed to any remote.
