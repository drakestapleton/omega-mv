<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# Tile SM121 Micro-Kernel Superoptimizer Loop (`gpu/tile/rsi/`)

## What This Unlocks for You

DGX Spark now continuously evolves and verifies genuine 128-bit Blackwell SM121 SASS micro-kernels (`E2M1_NORM`, `FP8_E4M3_NORM`, `WARP_REDUCE_XOR`) in pure seeded OM-2 (zero C, zero Python, zero CUDA, zero PTX), gated by exhaustive 0-ULP oracles, Monk Antibody #17 (`stall >= 4`), independent raw-word semantic replay (`word_replay.om`), and short 2-second cooperative GB10 silicon checks (`XID_DELTA=0`).

- **Zero modification to evidence-pinned files:** [build.sh](build.sh) composes `gpu/tile/{hole_synth,word_replay,run_gb10,check_hole_gb10}.om` byte-for-byte untouched, extracting `wrDecodeSm121`'s 5-way prologue opcode check into `tr_wr_is_prol` during composition so current `seed/out/omc` regalloc compiles cleanly.
- **Fail-closed evolutionary search (`tile_rsi_search.om`):** Explores 16-bit token mutations (NOP collapse, adjacent swap, arg mutation, register renaming, ALU equivalence) and admits candidates only when `hsValidateTokens`, exhaustive `hs_score_spec` (`12/12`, `238/238`, or `128/128`), `hsLowerSm121` (`stall >= 4`), and independent `wrReplaySm121` (incl. `SHFL.BFLY` scoreboard `wb < 6` + `wt`) all pass.
- **Cooperative live GB10 silicon loop (`tile_rsi_run.sh`):** Pinned to Grace cores `12-13` (`nice -n 10`), runs `400`-iteration evolutionary rounds every `20 s`, and takes polite `2`-second `spark-window` + `atlas-vault` leases on startup, improvements, and every `8` rounds (`last_live_warn.txt` captures any `LIVE_WARN` detail).

## Verification Receipts

- **Static inspection (`omega-inspector scan --strict tile_rsi_search.om`):** `rc=0`, `CLEAN` (`functions=25`, `edges=34`, `max_regs=10`, `reg_warn=0`, `reg_over=0`, `spill_regs=0`, `param_over6=0`, `witt_xor_guard=0`).
- **Built-in self-test:** `TILE_RSI_SELFTEST PASS specs=3/3 neg=4/4` (includes `tr_neg_uninit_reg` reproducing the exact GB10-caught `R22` genome `18073, 5123, 4610, 33372, 32910`).
- **Rule 24 Mutation Self-Check (`5/5` killed, cleanly restored):**

| Mutant | Injected Defect | Observed Result |
|---|---|---|
| `MUT1 disable_stall_floor` | Changed `if lt stall 4` to `if lt stall 0` | Caught by `selftest` (`rc=21`) |
| `MUT2 break_fp8_oracle` | Changed `if eq got want` to `if ne got 999999999` | Caught by `selftest` (`rc=12`) |
| `MUT3 disable_shfl_wb_barrier` | Bypassed `ge wb 6` and `shflPend` guards in `wrDecodeSm121` | Caught by `selftest` (`rc=27`) |
| `MUT4a bypass_token_defuse` | Changed `tr_check_def_use` entry `mask = ulong 1` to `ulong 255` | Caught by `selftest` (`rc=28`) |
| `MUT4b bypass_sm121_defuse` | Short-circuited `tr_check_sm121_defuse` to `ret true` | Caught by `selftest` (`rc=31`) |

- **Root Cause & Fix for `spec=2` SM121 Mismatch (`0x80`):**
  - **Cause (`nvdisasm -b SM121`):** Evolved genome `TOKS=18073 5123 4610 33372 32910` (`sass_sha256=75ee7a36...`) emitted `MOV R28, 0x3c000000; IMAD.IADD R23, R22, 0x1, R28` before `R22` was written by `LOP3.LUT R22, R20, 0x80, RZ, 0xc0, !PT`. Host simulators (`hole_synth.om`, `word_replay.om`) zero-initialize registers so they missed the read; on physical GB10 hardware, negative FP8 threads left `R22 = 0x80`, producing `0x3c800080` (`1015021696`) instead of `0x3c800000` (`1015021568`).
  - **Fix (zero edits to evidence-pinned `gpu/tile/{hole_synth,word_replay}.om`):** Added two-layer definite-assignment enforcement in `tile_rsi_search.om`: `tr_check_def_use` on the 16-bit token genome (only `r0` defined at entry) and `tr_check_sm121_defuse` independently on decoded raw SM121 SASS (`wr_s_*`).
  - **Post-fix Live GB10 Verification (`XID_DELTA=0`, `ROUTER_HTTP=200`):**
    - `spec=2 seed=2026122494 iters=400` (previously failing case): `valid_hits=53`, `sass_sha256=18c4d580aabea757613afa3b728a2725ff5e2c06c39c9470611e90239013ea52`, **`MICROKERNEL_SASS_PASS median_64_grids_ns=1066934 tps=245698421 output_sha256=0ca8b7cc70c83dd30a1e9de96d293954e425d61e07f4f597dfd23cacf0bb051a`** (bit-exact match with Milestone 3).
    - `spec=1 seed=2026122297 iters=400`: `valid_hits=56`, `sass_sha256=9331652c278720f16272e153f2bff3c698cd575f034d461c246451e257b6e32e`, **`MICROKERNEL_SASS_PASS median_64_grids_ns=913141 tps=287079432 output_sha256=26fba5d4a233f06bd63202b1c2e350437dc9ebcd1bfbb9aee27ff445fd4025a5`**.
    - `spec=3 seed=2026122691 iters=400`: `valid_hits=64`, `sass_sha256=b83da39ef3aa856a065fffc1b10826099e4759e9e74c33db28a33e27b0ddd769`, **`MICROKERNEL_SASS_PASS median_64_grids_ns=1079174 tps=242911708 output_sha256=997db5bc21ebe00f4fd579a80701ebf164e944200cc42ffda981cf5ab7dd6043`**.
    - Live `tmux omega-tile-rsi` atomically upgraded (`r=40 MICROKERNEL_SASS_PASS`, cruising at `r=54`, `0` `LIVE_WARN`, `xid_delta=0`).
- **Honest Scope:** `physical_gb10_gpu=MICROKERNEL_SASS_PASS` (bounded 512B/640B micro-kernels, `XID_DELTA=0`), `host_cpu_spark_a64=HOST_VERIFIED`, `host_cpu_macos_a64=NOT_RUN`, `physical_amd_gpu=NOT_RUN`, `physical_intel_gpu=NOT_RUN`.

## Live Operations (Spark)

```sh
cat /home/drakestapleton/work/tile-rsi-live/latest.txt
tail -n 20 /home/drakestapleton/work/tile-rsi-live/ledger.tsv
touch /home/drakestapleton/work/tile-rsi-live/PAUSE   # pause between rounds
rm -f /home/drakestapleton/work/tile-rsi-live/PAUSE   # resume
touch /home/drakestapleton/work/tile-rsi-live/STOP    # stop cleanly
```
