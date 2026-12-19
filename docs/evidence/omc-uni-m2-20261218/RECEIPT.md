# Unified Rung-6 `omc` Milestone 2 Qualification Receipt (2026-12-18)

## What This Unlocks

`seed/out/omc` (along with `seed/out/omc-macos` and `seed/out/omc-x86_64`) now directly ingests, verifies, optimizes, and certifies all four Omega intermediate representations inside the single unified Pure Seeded OM-2 compiler grown from the 408-byte `seed0.hex` seed: classic `ir` (`OSC IR v1`), binary `OSC1IR\0` (Omega IR v9/v10 with canonical round-trip, `--opt` LICM/BCE/PHI/ROT optimization, `--egraph` EGP3 structural proof bundle emission, and `--sem-id`), binary `OXIR01\0\0` (OXIR v1 hypergraph + 20-column hardware physics bouncer + unordered 4D `SEMANTIC_ID`), and declarative `tile` streams (`gpu/tile` zero-spill register coloring + L0I/SMEM/L2 budget verification + 96-byte `OM3C01` certificate emission). `seed/ng/target/chips.tsv` is upgraded to the 20-column physics schema (`l0i_kb`, `l1i_kb`, `insn_b`, `max_cryst_b`, `max_barriers`) while keeping full 15-column backward compatibility and zero copy-paste forks or edits to frozen Rung-5 `seed/omc/omc.om`.

## Audit & Hardware Scope

- **Date (UTC):** `2026-12-19` (milestone batch `2026-12-18`)
- **Base commit (`origin/main`):** `a479c4f8028ee60f7444a03f864920af18215687`
- **Integrated source commit (pre-receipt):** `9d5c647887b2344fd370a0c0341385e93821bb67`
- **Frozen Rung-5 `seed/omc/omc.om` SHA-256:** `2da855ad72af473b2ea1ccdf040545e2bcfb2674a096cf07a7b44e342722f6b4` (zero modifications)
- **Hosts verified:**
  - DGX Spark (`Linux_aarch64`, 20-core Grace CPU) in isolated `/tmp/` checkout (`host_cpu_spark_a64=HOST_VERIFIED`)
  - Apple Silicon Mac (`Darwin_arm64`) (`host_cpu_macos_a64=HOST_VERIFIED`)
- **GPU silicon status:** `physical_gb10_gpu=NOT_RUN` (CPU compiler, IR ingestion/verification, 20-col physics dictionary, bootstrap, and host/cross-target qualification only; zero GPU hardware claims)
- **Protected paths untouched:** `seed/omc/omc.om`, `seed/ng/ng.units`, `seed/ng/src/{ir,opt}.om`, `seed/ng/egraph/ir_egraph.om`, `tests/gates/`, `.aien/`, `train/forge/`, existing `evidence/`

## Cold 408-Byte Bootstrap & 3x2 Cross-Host Bit-Exact Reproducibility

### Cold Bootstrap on DGX Spark (`Linux_aarch64`)

Commands run in isolated `/tmp/` checkout of `9d5c647887b2344fd370a0c0341385e93821bb67`:

```sh
timeout --kill-after=10s 120s sh seed/omega-from-seed.sh
timeout --kill-after=10s 120s sh seed/omega-from-seed.sh --verify
```

Observed results:

- Rung-0..4: `seed0` (408 bytes), `hex1` (776 bytes), `asm2` (2464 bytes), `om4.bin` (16200 bytes) PASS.
- Rung-5 `omc_boot` 3-stage fixpoint: `dfa14d05c086d8eca776fb0627a1d2e0af4091bedd476a102ff15f0766be32bc` PASS (`diaggen` identity PASS, `SIZE_RECORD PASS cases=8`, all 4 names-pass probes PASS; `seed/omc/size-history.tsv` unchanged because Rung-5 `omc.om` is frozen).
- Rung-6 M2 `omc_compose` + `seed/omc/uni/omc-uni.units` (54,417 composed OM-2 lines, 0 collisions) -> `uni_stage1 -> uni_stage2 == uni_stage3` bit-exact fixpoint: `8c6d801697ebabea1ad858d3cbe6fd392fa68fd3d1de95bb7cf09355418c90a3` PASS (`RC=0`).
- Read-only `--verify` replay: PASS (`RC=0`, zero tracked file mutations).

### Cross-Host Bit-Exact Compiler Artifacts (Spark `Linux_aarch64` vs Mac `Darwin_arm64`)

| Artifact | Target | Size (bytes) | Spark (`Linux_aarch64`) SHA-256 | Mac (`Darwin_arm64`) SHA-256 | Cross-Host Parity |
|---|---|---:|---|---|---|
| `seed/out/omc` | `a64linux` | 1,422,796 | `8c6d801697ebabea1ad858d3cbe6fd392fa68fd3d1de95bb7cf09355418c90a3` | `8c6d801697ebabea1ad858d3cbe6fd392fa68fd3d1de95bb7cf09355418c90a3` | `BIT_EXACT` |
| `seed/out/omc-macos` | `a64macos` | 1,502,752 | `3ab4c0d316414c5fba397b414c3e1f983ee9ed121a8f868a1d112fee466fea07` | `3ab4c0d316414c5fba397b414c3e1f983ee9ed121a8f868a1d112fee466fea07` | `BIT_EXACT` (`codesign --verify` PASS) |
| `seed/out/omc-x86_64` | `x86linux` | 2,935,302 | `cc67402ddd2b2c6fe4263eed081e11dd735dbe167d3c0970f36cceb64f76481d` | `cc67402ddd2b2c6fe4263eed081e11dd735dbe167d3c0970f36cceb64f76481d` | `BIT_EXACT` |

## Full 7-Stage `verify-compiler.sh` & AIEN Crucible 64 MiB Performance

Commands:

- Spark (`Linux_aarch64`): `timeout --kill-after=10s 180s sh seed/omc/verify-compiler.sh ./seed/out/omc`
- Mac (`Darwin_arm64`): `BASE_OMC="$HOME/.local/bin/omc" sh seed/omc/verify-compiler.sh ./seed/out/omc-macos`

| Stage | DGX Spark (`Linux_aarch64`) | Apple Silicon (`Darwin_arm64`) |
|---|---|---|
| `[1/7] gate-corpus.sh` | `PASS` (`targets=15 skipped=0 preexisting=0`) | `PASS` (`targets=11 skipped=4 preexisting=0`) |
| `[2/7] gate_diff.om` | `PASS` (`cases=32`) | `PASS` (`cases=32`, 0 divergences vs `BASE_OMC`) |
| `[3/7] gate_enc.om` | `PASS` (`tags=2`, `probe-vf`, `probe-vtconv`, `probe-enhelp`) | `PASS` (`tags=2`, `probe-vf`, `probe-vtconv`, `probe-enhelp`) |
| `[4/7] compiler suites` | `PASS` (all 8 suites: range, simd, fma, regalloc, recursion, params8, global-view, contracts-v2) | `PASS` (`GATE-MACOS-LIB PASS`, all 18 checks) |
| `[5/7] AIEN Crucible gate` | `PASS` (`golden=3/3 mutants=7/7`) | `PASS` (`golden=3/3 mutants=7/7`) |
| `[5/7] AIEN Crucible 64 MiB` | `EXACT` `156.04 ms` (solo re-run `167.89 ms`, `min 158.26 ms`, `cpu 150.00 ms`, `381.2 MiB/s`, `build 5.93 ms`, `bin 16.0 KB`; M1 baseline `155.77-156.1 ms`, zero regression) | `EXACT` `191.57 ms` (`min 190.74 ms`, `cpu 180.00 ms`, `334.1 MiB/s`, `build 11.46 ms`, `bin 32.4 KB` vs `BASE_OMC` `201.65 ms`, M1 baseline `192.63 ms`, zero regression) |
| `[6/7] gate-uni-m1.sh` | `PASS` (`checks=25`) | `PASS` (`checks=25`) |
| `[7/7] gate-uni-m2.sh` | `PASS` (`checks=23`) | `PASS` (`checks=23`) |

## Unified M2 Gate (`gate-uni-m2.sh`) & Independent Zero-Shared-Code Verifiers (23/23 PASS)

1. **20-Column `chips.tsv` + Legacy 15-Column Compatibility:** Verified 20-column schema on all 28 rows (`sm121` `l2_kb=24576`, `max_cryst_b=4096`), `seed/ng/target/gate_chips_tsv.om` (`NG-CHIPS-TSV-GATE PASS chips=28 controls=6`), direct 15-column legacy TSV accepted through `$OMC`, malformed 17-column TSV refused (`rc=73`, empty stdout), `gpu/tile/gate.om` (`TILE_UNIFIED_GATE PASS locks=3/3`, `ratchet_fnv64=0x514d53b95bfdb670`), and Pure-OM-2 physics getter probe (`1e`) asserting all 5 new getters (`ct_l0i_kb`, `ct_l1i_kb`, `ct_insn_b`, `ct_max_cryst_b`, `ct_max_barriers`) on canonical 20-col rows (`sm121`, `apple-m`, `amd-mi300x`, `intel-xe3-ptl`, `h200-sxm`), legacy 15-col defaults, and a non-default 20-col override row.
2. **Direct `OSC1IR\0` (Omega IR v9 & v10):** Canonical v9 (`arith.oir`) and v10 (`@pure/@exact` 28-byte contract) round-trips bit-exact and accepted by independent `seed/ng/ngcheck.om`; `--sem-id` verified on v10; `--opt` accepted by independent `ngcheck.om` with strict op reduction (`ops 86 -> 78`) and fixed-point idempotence; `--egraph --chip sm121` EGP3 bundle accepted by independent `seed/ng/verify/egp3_checker.om` (`NG-EGP3-CHECKER PASS certs=1 steps=5 evals=4`); corrupt magic, truncated wire, bad version (`99`), and v9/v2 tag mismatch all refused fail-closed nonzero with empty stdout.
3. **Direct `OXIR01\0\0` (`OXIR v1`):** Valid `RESIDENT_SRAM` hypergraph accepted on `--chip sm121` with `SEMANTIC_ID=5deb1e54da94be4c2d1b11e6c311c4ea87247798b1f5a6da2c1539d7f7a04edc` matching independent zero-shared-code standalone `seed/oxir/oxcheck.om` byte-for-byte; unordered 4D `(A,B) == (B,A)` `SEMANTIC_ID` invariance verified (`9e6c8557851e598451828e6d5b47486503114c60fad7db1a592fba70086c295e`); negative controls `OX_ERR_SPACE_COERCE` (`41`), `OX_ERR_DRAM_IN_RESIDENT` (`42`), `OX_ERR_ICACHE_KERNEL` (`44`), and `OX_ERR_NONCANONICAL` (`60`, truncated + reserved flags) all refused fail-closed with exact exit codes and empty stdout.
4. **Direct `tile\n` Stream & 96-Byte `OM3C01` Certs:** Valid `mxfp4_gemv` and `mxfp4_moe_gemm` pass zero-spill (`spills=0`) and physical L0I/SMEM/L2 checks, emitting identical 96-byte `OM3C01` certificates to `--cert` and raw stdout; negative controls non-NET observer (`rc=76`), domain overflow (`rc=75`), register spill & I-cache cap (`rc=72`), and unknown chip (`rc=73`) all refused fail-closed with empty stdout and no cert file created.
5. **Classic `ir\n` (`OSC IR v1`):** Byte-exact `OSC1IR\0\x01` emission, constant-folding parity, and `requires` contract refusal (`rc=30`, empty stdout) preserved unchanged.
6. **Rung-6 M2 Self-Host Fixpoint:** `omc_compose` -> `uni_s1 -> uni_s2 == uni_s3` bit-exact on both Spark (`8c6d8016...`) and macOS (`3ab4c0d3...`, `codesign --verify` PASS) with live self-hosted M2 IR smoke tests (`OSC1IR`, `OXIR01`, `tile`).

## Author Mutation Self-Checks (9/9 Mutants Killed)

- Silicon table & OXIR v1 (`@silicon`, 4/4 killed in `/tmp/` scratch): corrupt `l0i_kb` parse (`rc=10`), disabled `OX_ERR_SPACE_COERCE` in `ox_lib.om` (`rc=141`), disabled `OX_ERR_ICACHE_KERNEL` in `ox_lib.om` (`rc=144`), disabled `V_ERR_SPACE_COERCE` in standalone `oxcheck.om` (`rc=41`).
- Direct IR core (`@ir-core`, 4/4 killed in `/tmp/` scratch): broken `OSC1IR` magic dispatch (`rc=16`), broken unknown-chip `73` check (`rc=72`), disabled Tile IR `obs` check (`rc=0`), disabled `eg3_opt_ir_block` (`certs=0`).
- Gate integration (`@gates-m2`, 1/1 killed in `/tmp/` scratch): corrupt `ct_g_l0i_kb` parse (`chips_tsv.om:542 -> 999`) caught by `gate-uni-m2.sh` check `1e` (`rc=12`, exit `1`).
