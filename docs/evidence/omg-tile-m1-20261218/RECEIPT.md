# Verification Receipt: OMGS01 Unified `.omg` Strand Engine + SM121 Training/Unpack Ops + Side-by-Side `omc` Comparison (M1)

**Date:** 2026-12-18  
**Track 1A Worktree (`main` candidate):** `/tmp/omega-m1-modular` (base `6257e2db9`)  
**Track 1B Worktree (side-by-side comparison, held for decision):** `/tmp/omega-m1-embedded`  
**GPU Scope:** `MICROKERNEL_SASS_PASS` (`workload_kind=gemm`, `tiles=4096`, `W=98304 B`, `X=294912 B`, `Y=16384 B` x 100 launches on 48-SM DGX Spark GB10 Blackwell; `XID_DELTA=0`)

## 1. Side-by-Side Compiler Architecture Benchmark (Spark `a64linux`)

| Metric | Baseline `seed/out/omc` | Track 1A: Modular Unified (`omc-unified`) | Track 1B: Direct-Embedded `seed/omc/omc.om` |
|---|---|---|---|
| `seed/omc/omc.om` lines | `37,839` (untouched) | `37,839` (untouched) | `44,384` (+6,545 lines) |
| Compiler binary size | `1.3 MiB` | `1.7 MiB` | `1.2 MiB` |
| Self-host fixpoint | `EXACT` (baseline) | N/A (modular wrapper) | `EXACT` (`stage1 == stage2`) |
| `verify-compiler.sh` | `PASS` (baseline) | `omc.om` untouched | `FAIL gate-fma mutant 1 compile` (and breaks `om4` OM-1 cold bootstrap) |
| `.om` self-compile (`omc.om`) | `61 ms` | `48 ms` | `25 ms` |
| `.om` output SHA-256 | `dfa14d05c086d8eca776fb0627a1d2e0af4091bedd476a102ff15f0766be32bc` | `dfa14d05c086d8eca776fb0627a1d2e0af4091bedd476a102ff15f0766be32bc` (exact) | `dfa14d05c086d8eca776fb0627a1d2e0af4091bedd476a102ff15f0766be32bc` (exact) |
| `.omg` -> `HXP1` latency | Unsupported | `2 ms` (`tilec`: `1 ms`) | `2 ms` |
| `.omg` -> `HXP1` SHA-256 | N/A | `a2506ddf133e217cfee16e23d274512bbf53730b841c92ba05e27519e43a330e` | `a2506ddf133e217cfee16e23d274512bbf53730b841c92ba05e27519e43a330e` (exact) |
| AIEN Crucible 64 MiB | `164.80 ms` (`388.3 MiB/s`, min `155.69`) | `171.17 ms` (`373.9 MiB/s`, min `155.95`) | `169.95 ms` (`376.6 MiB/s`, min `169.27`) |

## 2. Host & Spark `tile_gate` + `tilec` Verification

- **Spark & macOS `tile_gate`:**
  `TILE_UNIFIED_GATE PASS locks=3/3 positive=62 spv=10/10 xe_isa=8/8 verify_xe=PASS sm121=5/5 sm90=7/7 a64_neon=PASS superopt=4368 egp3=PASS nocaps=256node om4_breaker=8/8 omgn01_pareto_v2=PASS reg_kill=4/4 ratchet_fnv64=0x514d53b95bfdb670`
- **`tilec` `OMGS01` CLI & Tamper Control:**
  - `tilec pack-omg --op omg_nvfp4_gemm_fwd` -> `352 B`, `semantic_id=06901ffcd5ad809749d0650b4ee140353e7d41a75ab3cfff31178a2d554417a2`
  - `tilec verify-omg` -> `PASS bytes=352`
  - 1-bit tamper (`dd` byte flip at offset 70) -> `TILEC_VERIFY_OMG FAIL rc=61` (`rc=61`)
  - `omc-unified < tampered.omg` -> `rc=61`

## 3. Live 48-SM DGX Spark GB10 Silicon Verification (`MICROKERNEL_SASS_PASS`, `XID_DELTA=0`)

Executed under live `:18080` GPU lease (`acab22f5c30401e74416b2d5e2ecefc4612edf5db3ab50fa4a5808712b5be2d6`, released cleanly), with `q36-serve` `:18091` remaining healthy (`{"status":"ok","engine":"omega-zero-cuda"}`):

| Op | SASS Insts | Bytes | Max Reg | Single (`us`) | Batch 100 (`us`) | Output SHA-256 |
|---|---|---|---|---|---|---|
| `omg_nvfp4_gemm_fwd` | `319` | `5120` | `54` | `173` | `5547` | `42e58f605028b6e878263f4eff6de9c5f76cb12fc4628c803645d9007ce5e31d` |
| `omg_nvfp4_gemm_bwd` | `321` | `5248` | `54` | `177` | `5467` | `42e58f605028b6e878263f4eff6de9c5f76cb12fc4628c803645d9007ce5e31d` |
| `omg_adamw_step` | `25` | `512` | `47` | `221` | `5470` | `80e7d3581fb20eb765d1e43b9863ed79c4168177e2c189b7a56110384d59391c` |
| `omg_unpack_gemm` | `347` | `5632` | `54` | `279` | `5654` | `7d950435d685b1071bef846cf5ea771d1d1280d655bd7c3f0e299349953e5176` |
| `omg_nvfp4_gemm_fwd --mutant` | `320` | `5120` | `54` | `169` | `5561` | `efea4cbb2db5a32ca1531f64562338eafaf2c335ef104099020d4d45bba0c8e2` |

`XID_BEFORE=0`, `XID_AFTER=0`, `XID_DELTA=0`.

## 4. Mutation Self-Check (3/3 Caught)

| Mutant | Injected Defect | Observed Result |
|---|---|---|
| Mutant 1 (`omg_strand.om`) | `omgsVerify` skips CRC32C check (`if false`) | `TILE_UNIFIED_GATE FAIL step=146` (`rc=146`) |
| Mutant 2 (`emit_sm121.om`) | `tmStallsValid` skips `< 6` ALU stall floor (`if false`) | `TILE_UNIFIED_GATE FAIL step=73` (`rc=73`) |
| Mutant 3 (`omg_strand.om`) | `omgsRefUnpackPtq1` uses wrong base-3 divisor (`4` vs `3`) | `TILE_UNIFIED_GATE FAIL step=149` (`rc=149`) |
| Restored clean source | All mutants reverted | `TILE_UNIFIED_GATE PASS locks=3/3 positive=62` (`rc=0`) |
