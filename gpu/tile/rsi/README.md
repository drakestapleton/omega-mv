# Tile SM121 Micro-Kernel Superoptimizer Loop (`gpu/tile/rsi/`)

## What This Unlocks for You

DGX Spark now continuously evolves and verifies genuine 128-bit Blackwell SM121 SASS micro-kernels (`E2M1_NORM`, `FP8_E4M3_NORM`, `WARP_REDUCE_XOR`) in pure seeded OM-2 (zero C, zero Python, zero CUDA, zero PTX), gated by exhaustive 0-ULP oracles, Monk Antibody #17 (`stall >= 4`), independent raw-word semantic replay (`word_replay.om`), and short 2-second cooperative GB10 silicon checks (`XID_DELTA=0`).

- **Zero modification to evidence-pinned files:** [build.sh](build.sh) composes `gpu/tile/{hole_synth,word_replay,run_gb10,check_hole_gb10}.om` byte-for-byte untouched, extracting `wrDecodeSm121`'s 5-way prologue opcode check into `tr_wr_is_prol` during composition so current `seed/out/omc` regalloc compiles cleanly.
- **Fail-closed evolutionary search (`tile_rsi_search.om`):** Explores 16-bit token mutations (NOP collapse, adjacent swap, arg mutation, register renaming, ALU equivalence) and admits candidates only when `hsValidateTokens`, exhaustive `hs_score_spec` (`12/12`, `238/238`, or `128/128`), `hsLowerSm121` (`stall >= 4`), and independent `wrReplaySm121` (incl. `SHFL.BFLY` scoreboard `wb < 6` + `wt`) all pass.
- **Cooperative live GB10 silicon loop (`tile_rsi_run.sh`):** Pinned to Grace cores `12-13` (`nice -n 10`), runs `400`-iteration evolutionary rounds every `20 s`, and takes polite `2`-second `spark-window` + `atlas-vault` leases on startup, improvements, and every `8` rounds (`last_live_warn.txt` captures any `LIVE_WARN` detail).

## Verification Receipts

- **Static inspection (`omega-inspector scan --strict tile_rsi_search.om`):** `rc=0`, `CLEAN` (`functions=20`, `edges=25`, `max_regs=10`, `reg_warn=0`, `reg_over=0`, `spill_regs=0`, `param_over6=0`, `witt_xor_guard=0`).
- **Built-in self-test:** `TILE_RSI_SELFTEST PASS specs=3/3 neg=3/3`.
- **Rule 24 Mutation Self-Check (`3/3` killed, cleanly restored):**

| Mutant | Injected Defect | Observed Result |
|---|---|---|
| `MUT1 disable_stall_floor` | Changed `if lt stall 4` to `if lt stall 0` | Caught by `selftest` (`rc=21`) |
| `MUT2 break_fp8_oracle` | Changed `if eq got want` to `if ne got 999999999` | Caught by `selftest` (`rc=12`) |
| `MUT3 disable_shfl_wb_barrier` | Bypassed `ge wb 6` and `shflPend` guards in `wrDecodeSm121` | Caught by `selftest` (`rc=27`) |

- **Live Spark Silicon (`tmux omega-tile-rsi`, cores `12-13`, `XID_DELTA=0`):**
  - `spec=1 E2M1_NORM` (`iters=400`, `14:08:58Z -> 14:09:00Z`): `valid_hits=56`, `score=517`, `insts=32`, `bytes=512`, `word_replay=PASS`, **`MICROKERNEL_SASS_PASS median_64_grids_ns=308417 tps=849966117 xid_delta=0`**.
  - `spec=2 FP8_E4M3_NORM` baseline (`iters=0`): `insts=32`, `bytes=512`, `sass_sha256=97989d38d3d0aae1e065e2fb73035c54ed841b8ba8053e2467945a3c2ad9d803`, **`MICROKERNEL_SASS_PASS median_64_grids_ns=307618 tps=852173799 output_sha256=0ca8b7cc70c83dd30a1e9de96d293954e425d61e07f4f597dfd23cacf0bb051a`**.
  - `spec=3 WARP_REDUCE_XOR` (`iters=400`): `valid_hits=64`, `insts=40`, `bytes=640`, `sass_sha256=b83da39ef3aa856a065fffc1b10826099e4759e9e74c33db28a33e27b0ddd769`, **`MICROKERNEL_SASS_PASS median_64_grids_ns=307121 tps=853552834 output_sha256=997db5bc21ebe00f4fd579a80701ebf164e944200cc42ffda981cf5ab7dd6043`**.
  - **Real-silicon differential catch (`spec=2`, seed `2026122494`, `iters=400`):** Evolved variant `sass_sha256=75ee7a3631788d8560c587866966d910736c9468810a9d7ead37aaee3125c258` passed `238/238` host oracle + `wrReplaySm121` + 1-grid warmup, then was **caught and rejected by live GB10 64-grid execution** (`S2_EVOLVED_RC=49`, `MISMATCH idx=0 got=1015021696 want=1015021568`, delta `+128` = `0x80`), proving the live silicon gate is strictly stronger than static replay alone. Preserved as an open follow-up discrepancy (`word_replay` vs physical SM121 `64`-grid state).
  - Rounds 1-14 ran cleanly (`50-75` valid variants per round, `xid_delta=0`).
- **Honest Scope:** `physical_gb10_gpu=MICROKERNEL_SASS_PASS` (bounded 512B/640B micro-kernels, `XID_DELTA=0`), `host_cpu_spark_a64=HOST_VERIFIED`, `host_cpu_macos_a64=NOT_RUN`, `physical_amd_gpu=NOT_RUN`, `physical_intel_gpu=NOT_RUN`.

## Live Operations (Spark)

```sh
cat /home/drakestapleton/work/tile-rsi-live/latest.txt
tail -n 20 /home/drakestapleton/work/tile-rsi-live/ledger.tsv
touch /home/drakestapleton/work/tile-rsi-live/PAUSE   # pause between rounds
rm -f /home/drakestapleton/work/tile-rsi-live/PAUSE   # resume
touch /home/drakestapleton/work/tile-rsi-live/STOP    # stop cleanly
```
