<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# AIEN Crucible & NG E-Graph Superoptimizer Loop (`bench/aien_crucible/rsi/`)

## What This Unlocks for You

DGX Spark now runs a continuous CPU-only compiler and equality-saturation watchdog (`tmux omega-crucible-rsi`, Grace cores `16-17`, zero GPU usage) that protects the 64 MiB AIEN Crucible golden Merkle root (`341a1c14...`) and searches `seed/ng/egraph/ir_egraph.om` cost-model vectors without ever auto-committing to `seed/omc/omc.om`.

- **Fail-closed evaluation gate (`crucible_rsi_eval.om`):** Enforces exact byte-for-byte 64 MiB golden match (`rc=51`), `7/7` mutant kills (`rc=52`), and a strict 3-round median `>= 1.00%` speedup threshold (`med_us * 100 <= base_us * 99`) so thermal/scheduler noise never produces false wins.
- **NG E-Graph cost-model superoptimizer (`egraph_tune.om`):** Composes directly after `seed/ng/src/ir.om` and `seed/ng/egraph/ir_egraph.om` (zero edits to protected compiler sources), evaluates 64 mutated `TargetDesc` cost vectors across 4 algebraic 32/64-bit ΩIR expressions, and emits verified EGP3 binary proof certificates (`certs=4/4`).
- **Safe proposal-only mode (`crucible_rsi_run.sh`):** Logs verified `>= 1%` speedups or improved EGP3 cost schedules to `$WORK/proposals/` for human review; never modifies `seed/omc/omc.om`.

## Verification Receipts

- **Static inspection:**
  - `omega-inspector scan --strict crucible_rsi_eval.om`: `rc=0`, `CLEAN` (`functions=15`, `max_regs=9`, `reg_warn=0`, `spill_regs=0`).
  - `omega-inspector scan --strict egraph_tune.om`: `rc=0`, `CLEAN` (`functions=6`, `max_regs=12`, `reg_over=0`, `spill_regs=0`).
- **Built-in self-test:** `CRUCIBLE_RSI_EVAL_SELFTEST PASS checks=5`.
- **NG E-Graph tuner smoke:** `EGRAPH_TUNE seed=20261221 best_after=4 base_before=43 certs=4 bytes=2076 c=1,6`.
- **Rule 24 Mutation Self-Check (`3/3` killed, cleanly restored):**

| Mutant | Injected Defect | Observed Result |
|---|---|---|
| `MUT1 ignore_golden_mismatch` | Bypassed `if not eq_gold` check | Caught by `selftest` (`rc=12`) |
| `MUT2 skip_mutant_count` | Changed `if lt muts 7` to `if lt muts 0` | Caught by `selftest` (`rc=13`) |
| `MUT3 admit_noise_speedup` | Changed `mul base_us 99` to `mul base_us 100` | Caught by `selftest` (`rc=15`) |

- **Live Spark Rounds (`tmux omega-crucible-rsi`, cores `16-17`, zero GPU):**
  - Round 1: `BASELINE` (`mutants=7/7`, `golden=EXACT`, `base_us=156713`).
  - Round 2: `KEEP` (`mutants=7/7`, `med_us=157605`).
  - Round 3: `KEEP` (`mutants=7/7`, `med_us=157585`).
- **Honest Scope:** `host_cpu_spark_a64=HOST_VERIFIED`, `gpu_usage=NONE`, `host_cpu_macos_a64=NOT_RUN`.

## Live Operations (Spark)

```sh
cat /home/drakestapleton/work/crucible-rsi-live/latest.txt
tail -n 20 /home/drakestapleton/work/crucible-rsi-live/ledger.tsv
touch /home/drakestapleton/work/crucible-rsi-live/PAUSE   # pause between rounds
rm -f /home/drakestapleton/work/crucible-rsi-live/PAUSE   # resume
touch /home/drakestapleton/work/crucible-rsi-live/STOP    # stop cleanly
```
