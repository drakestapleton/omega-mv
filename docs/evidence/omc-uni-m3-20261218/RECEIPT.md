# Unified Rung-6 `omc` Milestone 3 Qualification Receipt (2026-12-18)

## What This Unlocks

One compiler binary (`seed/out/omc`, plus `seed/out/omc-macos` and `seed/out/omc-x86_64`), grown deterministically from the 408-byte `seed0.hex` seed, now speaks every Omega high-level language and verification dialect directly on stdin alongside OM-1, OM-2, `.omi` infix, `om-mod`, `OSC1IR`, `OXIR01`, and `tile`:

- **OM-3 (`om3\n`, `--mode om3`, binary `OM3C01`):** emits canonical 96-byte `OM3C01` rewrite certificates (byte-identical to standalone `seed/ng/om3/om3c.om`), verifies both OM-3 rewrite (`kind=1/2`) and Tile/StableHLO (`kind=3`) binary `OM3C01` certificates (`rc=61` on 1-bit tamper), lowers to Pure OM-2 with `--emit-om2`, and refuses non-NET observers (`rc=76`) and domain/truncation overflows (`rc=75`).
- **OM-4 (`om4cap\n`, `om4cap_version`, `--mode om4`, binary `OM4C01`):** validates all 10 core objects and 14 mandatory fields (`rc=72`), enforces epistemic non-promotion (`rc=73`), 4-axis individual retention (`rc=73`), domain non-extension (`rc=74`), and receiver non-self-certification (`rc=76`), emits canonical 128-byte `OM4C01` capsules (`--cert`, byte-identical to standalone `cap_exec.om`), verifies binary `OM4C01` streams (`rc=61` on tamper), and compiles `.om4cap` directly to runnable native binaries (or Pure OM-2 via `--emit-om2`).
- **LANG-STRAND (`lang-strand\n`, `--mode lang-strand`):** composes canonical `core/physis/*` + `realizer/dsl/{dsl_units,dsl_fsm}.om` directly (zero copy-paste forks) to type-check physical dimensions/affine temperatures/valuations (`rc=71`) and bounded FSMs (`rc=63`) in one stream and compile straight to runnable native binaries (or Pure OM-2 via `--emit-om2`).
- **StableHLO MLIR (`mlir\n`, `module `, `func.func `, `--mode mlir`):** parses StableHLO MLIR directly into `gpu/tile/{ir,budget}.om` + 20-column `chips.tsv` physics checks, emits canonical `SEMANTIC_ID` (`--sem-id`) and 96-byte `OM3C01` certs (`--cert` or raw stdout, matching standalone `shlo_rsi_gate.om`), and fails closed on syntax/shape (`rc=61`), budget/spill/L0I (`rc=72`), unknown chip (`rc=73`), domain (`rc=75`), and non-NET observer (`rc=76`).

Frozen Rung-5 `seed/omc/omc.om`, `seed/ng/ng.units`, and all standalone reference tools and independent verifiers (`ngcheck`, `egp3_checker`, `oxcheck`, `om3c`, `cap_check`, `cap_exec`, `dsl_fuse`, `shlo_rsi_gate`) remain untouched with zero copy-paste forks and zero AIEN Crucible 64 MiB regression.

## Audit & Hardware Scope

- **Date (UTC):** `2026-12-19` (milestone batch `2026-12-18`)
- **Base commit (`origin/main`):** `6a5da95feb9e2e0612c68552d3acd6f599eff67b`
- **Integrated source commit (pre-binaries/receipt):** `712d7ddb0` (incorporating `m3-om34` `70759871d`, `m3-dsl-shlo` `14c4d335d`, `m3-uni` `3f6229134` + Tile `OM3C01` verify dispatch)
- **Frozen Rung-5 `seed/omc/omc.om` SHA-256:** `2da855ad72af473b2ea1ccdf040545e2bcfb2674a096cf07a7b44e342722f6b4` (zero modifications)
- **Hosts verified:**
  - DGX Spark (`Linux_aarch64`, 20-core Grace CPU) in isolated `/tmp/` archive (`host_cpu_spark_a64=HOST_VERIFIED`)
  - Apple Silicon Mac (`Darwin_arm64`) (`host_cpu_macos_a64=HOST_VERIFIED`)
- **GPU silicon status:** `physical_gb10_gpu=NOT_RUN` (CPU compiler, language frontends, offline Tile IR / 20-col physics verification, bootstrap, and host/cross-target qualification only; zero GPU hardware claims)
- **Protected paths untouched:** `seed/omc/omc.om`, `seed/ng/ng.units`, `seed/ng/om3/om3c.om`, `seed/ng/om4/{cap_check,cap_exec}.om`, `core/physis/*`, `realizer/dsl/{dsl_units,dsl_fsm,dsl_fuse}.om`, `gpu/tile/{ir,budget}.om`, `seed/stablehlo/shlo_rsi_gate.om`, `tests/gates/`, `.aien/`, `train/forge/`, existing `evidence/`

## Cold 408-Byte Bootstrap & 3x2 Cross-Host Bit-Exact Reproducibility

### Cold Bootstrap on DGX Spark (`Linux_aarch64`)

Commands run in isolated `/tmp/` archive of `712d7ddb0` (zero mutations to `~/omega-mv`):

```sh
timeout --kill-after=10s 120s sh seed/omega-from-seed.sh
timeout --kill-after=10s 120s sh seed/omega-from-seed.sh --verify
```

Observed results:

- Rung-0..4: `seed0` (408 bytes), `hex1` (776 bytes), `asm2` (2464 bytes), `om4.bin` (16200 bytes) PASS.
- Rung-5 `omc_boot` 3-stage fixpoint: `dfa14d05c086d8eca776fb0627a1d2e0af4091bedd476a102ff15f0766be32bc` PASS (`diaggen` identity PASS, `SIZE_RECORD PASS cases=8`, all 4 names-pass probes PASS; `seed/omc/size-history.tsv` unchanged).
- Rung-6 M3 `omc_compose` + `seed/omc/uni/omc-uni.units` (63,323 composed OM-2 lines, 0 collisions, only 1 new `omc-core` rename `nn -> omc_nn` for `core/physis/witness.om`) -> `uni_stage1 -> uni_stage2 == uni_stage3` bit-exact fixpoint: `97dbe79f42540948f8c22f78a53f13e12e7450fe974c676a670ae3bc64aad993` PASS (`RC=0`).
- Read-only `--verify` replay: PASS (`RC=0`, zero tracked file mutations).

### Cross-Host Bit-Exact Compiler Artifacts (Spark `Linux_aarch64` vs Mac `Darwin_arm64`)

| Artifact | Target | Size (bytes) | Spark (`Linux_aarch64`) SHA-256 | Mac (`Darwin_arm64`) SHA-256 | Cross-Host Parity |
|---|---|---:|---|---|---|
| `seed/out/omc` | `a64linux` | 1,578,332 | `97dbe79f42540948f8c22f78a53f13e12e7450fe974c676a670ae3bc64aad993` | `97dbe79f42540948f8c22f78a53f13e12e7450fe974c676a670ae3bc64aad993` | `BIT_EXACT` |
| `seed/out/omc-macos` | `a64macos` | 1,667,872 | `52a22830bc3fbee5abef89732cc012127f9984557de5e8b39d9cbcae09c93399` | `52a22830bc3fbee5abef89732cc012127f9984557de5e8b39d9cbcae09c93399` | `BIT_EXACT` (`codesign --verify` PASS) |
| `seed/out/omc-x86_64` | `x86linux` | 3,220,224 | `81b44c6fe8c2e235c83ba3688e737008a03070ae8273196c909402b7cd8d2dbb` | `81b44c6fe8c2e235c83ba3688e737008a03070ae8273196c909402b7cd8d2dbb` | `BIT_EXACT` |

## Full 8-Stage `verify-compiler.sh` & AIEN Crucible 64 MiB Performance

Commands:

- Spark (`Linux_aarch64`, isolated `/tmp/` checkout): `timeout --kill-after=10s 180s sh seed/omc/verify-compiler.sh ./seed/out/omc`
- Mac (`Darwin_arm64`): `BASE_OMC="$HOME/.local/bin/omc" sh seed/omc/verify-compiler.sh ./seed/out/omc-macos`

| Stage | DGX Spark (`Linux_aarch64`) | Apple Silicon (`Darwin_arm64`) |
|---|---|---|
| `[1/8] gate-corpus.sh` | `PASS` (`targets=15 skipped=0 preexisting=0`) | `PASS` (`targets=11 skipped=4 preexisting=0`) |
| `[2/8] gate_diff.om` | `PASS` (`cases=32`) | `PASS` (`cases=32`, 0 divergences vs `BASE_OMC`) |
| `[3/8] gate_enc.om` | `PASS` (`tags=2`, `probe-vf`, `probe-vtconv`, `probe-enhelp`) | `PASS` (`tags=2`, `probe-vf`, `probe-vtconv`, `probe-enhelp`) |
| `[4/8] compiler suites` | `PASS` (all 8 suites: range, simd, fma, regalloc, recursion, params8, global-view, contracts-v2) | `PASS` (`GATE-MACOS-LIB PASS`, all 18 checks) |
| `[5/8] AIEN Crucible gate` | `PASS` (`golden=3/3 mutants=7/7`) | `PASS` (`golden=3/3 mutants=7/7`) |
| `[5/8] AIEN Crucible 64 MiB` | `EXACT` `155.63 ms` (`min 155.11 ms`, `cpu 150.00 ms`, `411.2 MiB/s`, `build 3.48 ms`, `bin 16.0 KB`; M2 baseline `156.04 ms`, zero regression) | `EXACT` `195.76 ms` (`min 194.36 ms`, `cpu 180.00 ms`, `326.9 MiB/s`, `bin 32.4 KB` vs `BASE_OMC` `238.20 ms` / `min 197.03 ms`, zero regression) |
| `[6/8] gate-uni-m1.sh` | `PASS` (`checks=25`) | `PASS` (`checks=25`) |
| `[7/8] gate-uni-m2.sh` | `PASS` (`checks=23`) | `PASS` (`checks=23`) |
| `[8/8] gate-uni-m3.sh` | `PASS` (`checks=15`) | `PASS` (`checks=15`) |

## Unified M3 Gate (`gate-uni-m3.sh`) & Standalone Reference Parity (15/15 PASS)

1. **OM-3 (`om3\n` / `--mode om3` / binary `OM3C01`):** 96-byte `OM3C01` certificate (`fnv64=0x79ad1cde6001e16c`) matches standalone `seed/ng/om3/om3c.om` byte-for-byte on raw stdout, `--cert`, and `--mode om3`; binary `OM3C01` auto-verifies (`OM3C01_VERIFY_OK`) and is accepted by standalone `om3c --verify-cert`; `--emit-om2` compiles and executes bit-identically on 64-byte runtime vector; negative controls refuse non-NET observer (`rc=76`), domain overflow `dom 2` & `rtrunc 1` (`rc=75`), and 1-bit payload/checksum tamper & truncation (`rc=61`) with empty stdout and no cert file.
2. **OM-4 (`om4cap\n` / `om4cap_version` / `--mode om4` / binary `OM4C01`):** `docs/evidence/om4-m5/sample_w4_add.om4cap` validates (`OM4_CAP_VALID`) and emits canonical 128-byte `OM4C01` matching standalone `seed/ng/om4/cap_exec.om` byte-for-byte (with and without `om4cap\n` header); binary `OM4C01` auto-verifies (`OM4C01_VERIFY_OK`) and passes standalone `cap_exec --verify-om4c`; direct `.om4cap` -> native binary compilation and `--emit-om2` execute identically to standalone `cap_exec --lower-om2` (`OM4_CAP_REPLAY_PASS cap=w4_add_conservation total_a=17 total_b=17 total_sum=34 net_sum=-1`); negative controls match standalone `cap_check` / `cap_exec` (`rc=72` schema, `rc=73` epistemic promotion, `rc=73` individual retention regression, `rc=74` domain extension, `rc=76` self-cert, `rc=61` 1-bit `OM4C01` tamper; empty stdout).
3. **LANG-STRAND (`lang-strand\n` / `--mode lang-strand`):** unified physical-units + bounded FSM stream compiles directly to runnable native binary (`FUSED_OK state=0 val=354 last_formula=2 steps=3`, exact parity with standalone `realizer/dsl/dsl_fuse.om` on macOS where sibling `omega-inspector` is present); `--emit-om2` and `--mode lang-strand` match; negative controls refuse `Joule + USD` (`rc=71`), `K_abs + K_abs` (`rc=71`), missing `bound` (`rc=63`), zero `bound 0` (`rc=63`), and invalid syntax (`rc=72`) with empty stdout.
4. **StableHLO MLIR (`mlir\n` / `module ` / `func.func ` / `--mode mlir`):** `vaddi32` and `dot_general` MLP MLIR lower directly through `gpu/tile/{ir,budget}.om` + 20-column `chips.tsv` on `sm121`, emitting 96-byte `OM3C01` certs (`--cert == raw stdout`, `om3c01=0x83f1f70d01c52375` matching standalone `seed/stablehlo/shlo_rsi_gate.om`, verified by `$OMC < cert` as `OM3C01_VERIFY_OK kind=tile`, and 1-bit tamper refused `rc=61`) plus canonical `--sem-id`; negative controls refuse hallucinated op (`rc=61`), shape mismatch (`rc=61`), SMEM/budget overflow (`rc=72`), and unknown chip (`rc=73`) with empty stdout and no cert file.
5. **Rung-6 M3 Self-Host Fixpoint:** `omc_compose` -> `uni_s1 -> uni_s2 == uni_s3` bit-exact on both Spark (`97dbe79f...`) and macOS (`52a22830...`, `codesign --verify` PASS) with live 4-frontend smoke checks on `uni_s3`.

## Author Mutation Self-Checks (13/13 Mutants Killed)

- OM-3 & OM-4 frontend libraries (`@om34-front`, 6/6 killed in `/tmp/` scratch): disabled OM-3 observer check `76`, disabled OM-3 domain check `75`, disabled OM-3 `OM3C01` tamper check `61` @ byte 64, disabled OM-4 epistemic check `73`, disabled OM-4 individual retention check `73`, disabled OM-4 `OM4C01` tamper check `61`.
- LANG-STRAND & StableHLO frontend libraries (`@dsl-shlo-front`, 4/4 killed in `/tmp/` scratch): disabled `dsl_front_lib` dimensional check `71`, disabled `dsl_front_lib` bound check `63`, disabled `shlo_front_lib` MLIR syntax check `61`, disabled `shlo_front_lib` budget check `72`.
- Unified M3 router & gate (`@uni-m3`, 3/3 killed by `gate-uni-m3.sh` in `/tmp/` scratch): `M1_break_om4c_autodetect` (caught in `2b`, `error 16`), `M2_break_tile_om3c_verify` (caught in `4a`, `rc=61`), `M3_break_lstrand_autodetect` (caught in `3a`, `error 25`).
