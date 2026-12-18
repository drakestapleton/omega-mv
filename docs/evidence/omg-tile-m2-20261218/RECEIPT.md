# Verification Receipt: Closed-Loop Hex Cascade (`start.hex == end.hex`) + Side-by-Side `omc` Comparison + Live GB10 `.omg.hex` RSI (M2)

**Date:** 2026-12-18  
**Track 1A Worktree (`main`):** `/tmp/omega-m1-modular` (base `d9fd7ae6e`)  
**Track 1B Worktree (side-by-side comparison, held):** `/tmp/omega-m1-embedded`  
**GPU Scope:** `MICROKERNEL_SASS_PASS` (`workload_kind=gemm`, `tiles=4096`, `W=98304 B`, `X=294912 B`, `Y=16384 B` x 100 launches on 48-SM DGX Spark GB10 Blackwell; `XID_DELTA=0`)

## 1. Full Side-by-Side Compiler Matrix (Spark `a64linux`)

| Metric | Baseline `seed/out/omc` | Track 1A: Modular `omc-unified` (Landed) | Track 1B: Direct-Embedded `omc.om` (Held) |
|---|---|---|---|
| `seed/omc/omc.om` lines | `37,839` (untouched) | `37,839` (untouched) | `44,384` (+6,545 lines) |
| Binary size | `1.3 MiB` | `1.7 MiB` | `1.2 MiB` |
| `verify-compiler.sh [1/5] gate-corpus.sh` | `PASS` | `PASS` | `PASS` |
| `verify-compiler.sh [2/5] gate_diff.om` | `PASS` | `PASS` | `PASS` |
| `verify-compiler.sh [3/5] gate_enc.om` | `PASS` | `PASS` | `PASS` |
| `verify-compiler.sh [4/5] compiler suites` | `PASS` | **`PASS` (8/8 suites)** | **`FAIL gate-fma mutant 1 compile`** |
| `verify-compiler.sh [5/5] AIEN Crucible 64 MiB` | `PASS` (`164.80 ms`, `388.3 MiB/s`) | **`PASS` (`3/3` golden, `7/7` mutants, `166.91 ms`, min `155.80`, `383.4 MiB/s`)** | `169.95 ms` (`376.6 MiB/s`) |
| Exact `.omg.hex` close-loop (`start.hex == end.hex`) | Unsupported | **`EXACT`** (`208c5e85...3ca`) | **`EXACT`** (`208c5e85...3ca`) |
| `.omg.hex` -> `HXP1.hex` compile & SHA-256 | Unsupported | `1 ms` (`35a9dd18...877`) | `1 ms` (`35a9dd18...877`) |

## 2. Exact Closed-Loop Hex Cascade & `tile_gate`

- **`tile_gate` (macOS + Spark `a64linux`):**
  `TILE_UNIFIED_GATE PASS locks=3/3 positive=62 spv=10/10 xe_isa=8/8 verify_xe=PASS sm121=5/5 sm90=7/7 a64_neon=PASS superopt=4368 egp3=PASS nocaps=256node om4_breaker=8/8 omgn01_pareto_v2=PASS reg_kill=4/4 ratchet_fnv64=0x514d53b95bfdb670`
- **Closed-loop identity (`start.omg.hex == end.omg.hex`):**
  - `tilec pack-omg --op omg_nvfp4_gemm_fwd --out start.omg.hex --hex` -> `715 B` (`208c5e8574edfe4212299097f79575aa41d167665f91228d3e6fd86e5c8b83ca`)
  - `tilec close-loop start.omg.hex` -> `TILEC_CLOSE_LOOP PASS hex_bytes=715 exact_match=1`
  - `omc-unified --close-loop < start.omg.hex > end.omg.hex` -> `cmp -s` exact `0` diff
  - 1-char tamper (`'z'` at offset 40) -> `TILEC_CLOSE_LOOP FAIL rc=61`

## 3. Live 48-SM GB10 Self-Racing `.omg.hex` RSI (`race_omg_gb10`, `XID_DELTA=0`)

Executed under live `:18080` GPU lease (`ec4b22fea21bbe6ddc0d724a94512e186d16aed843ddd94282718e753b143b6c`), with `q36-serve` `:18091` remaining healthy (`{"status":"ok","engine":"omega-zero-cuda"}`):

| Candidate `.omg.hex` | Close-Loop | SASS Insts | Max Reg | Batch 100 (`us`) | Output SHA-256 |
|---|---|---|---|---|---|
| `omg_nvfp4_gemm_fwd` | `EXACT` | `319` | `54` | `5545` | `42e58f605028b6e878263f4eff6de9c5f76cb12fc4628c803645d9007ce5e31d` |
| `omg_nvfp4_gemm_bwd` **(Winner)** | `EXACT` | `321` | `54` | **`5491`** | `f33a03810aff5b2834a273695353ae9c8fec903a942289c5256e1556367461f6` |
| `omg_adamw_step` | `EXACT` | `25` | `47` | `5542` | `167d73730da92eb6f93f5e26079f5b832e9bca07242989643924d5f4ae0fff46` |
| `omg_unpack_gemm` | `EXACT` | `347` | `54` | `5545` | `167d73730da92eb6f93f5e26079f5b832e9bca07242989643924d5f4ae0fff46` |

- **Negative controls:** `mutant_stall=REJECTED` (pre-launch `TB_ERR_BUDGET`), `mutant_gpu=CAUGHT` (on-GPU output SHA-256 flip), `XID_BEFORE=0`, `XID_AFTER=0`, `XID_DELTA=0`.
- **Winning `.omg.hex` close-loop & Cortex seal:** `WINNER_CLOSE_LOOP=EXACT`, sealed into live `:18080` Cortex space `realizer-omg-rsi` as entity **`rz-50239`** (`2026-12-18T22:19:59Z`).

## 4. Mutation Self-Check (3/3 Caught)

| Mutant | Injected Defect | Observed Result |
|---|---|---|
| Mutant 1 (`omg_strand.om`) | `omgsDecodeHexIn` skips invalid-char `'z'` check (`if false`) | Caught (`rc=105`) |
| Mutant 2 (`omg_strand.om`) | `omgsDecodeHexIn` skips odd-nibble check (`if false`) | `TILE_UNIFIED_GATE FAIL step=161` (`rc=161`) |
| Mutant 3 (`omg_strand.om`) | `omgsCloseLoopCheckIn` skips byte comparison (`if false`) | `TILE_UNIFIED_GATE FAIL step=162` (`rc=162`, caught via non-canonical uppercase hex control) |
| Restored clean source | All mutants reverted | `TILE_UNIFIED_GATE PASS locks=3/3 positive=62` (`rc=0`) |
