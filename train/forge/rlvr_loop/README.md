<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# Omega Forge Continuous RLVR Self-Play Loop (`train/forge/rlvr_loop/`)

## What This Unlocks for You

Instead of running one-off manual RLVR campaigns, DGX Spark now continuously trains and evaluates our `22.91M`-parameter `16`-effective-layer looped-core Pure-Omega coder (`champ_22.9m_p26_c994.ck`, `26/165` pass, `99.4%` compile, `1.071 bpb`) in polite cooperative bursts alongside `omega-mp3-rsi`, `omega-hutter-rsi`, and `omega-hutter-m3-lm`:

- **Fail-closed Pure-OM admission (`rlvr_gate.om` + `rlvr_gate_policy.evp`):** Every candidate must pass `seen == 0`, `passcut == 0`, `nan_skips == 0`, and strict Pareto improvement (`pass > best_pass`, or tie on `pass` with higher `compile`, or tie on both with lower held-out `bpb_micro`).
- **Proven zero-leakage corpus catch in Round 1:** During live Round 1, `rlvr_gate.om` caught a `6`-task overlap inside legacy `ollm-loop-20261121/data/repo-train.om` (`u-007, u-009, u-030, p-004, p-006, t-003` -> `SCORE tasks 159 pass 22 passcut 0 seen 6`) and aborted promotion with `GATE_REJECT_rc41`. Switching to `/home/drakestapleton/work/forge-gb10-overnight/data/train.om` restored full `tasks 165 seen 0` auditing across `61,748+` functions.
- **Fast streaming `OLLMCK03` prep & soup (`2 s`):** Verifies header magic, shape, and 64-bit FNV-1a across the entire `525 MiB` checkpoint payload, resets Adam moments, and supports 50/50 weight soups between competitive candidates (`cand_pass >= best_pass - 1`) and the incumbent champion.
- **Live AienOS-branded Fleet Dashboard (`tools/rsi_fleet_dash/`):** Pure seeded OM-2 loopback HTTP server (`fleet_dash_httpd.om`) serving live 5-second telemetry for all active loops (`http://127.0.0.1:18779` over SSH tunnel).

## Files

| File | Purpose |
|---|---|
| `rlvr_gate_policy.evp` | Evidentia `OMEV02` proof of fail-closed zero-leak, zero-passcut, zero-NaN admission and strict pass-gain witnesses (`axiom_mask=0`). |
| `rlvr_gate.om` | Pure seeded OM-2 gate, `OLLMCK03` streaming `ck-prep`, and `ck-soup` utility (`omega-inspector CLEAN`). |
| `rlvr_loop_run.sh` | Spark cooperative loop runner (CPU cores `8-11`, `STEPS=450`, `WARMUP=30`, `WALL_CAP=240s`, `BURST_COOLDOWN=300s`, `spark-window` + `atlas-vault` realizer leases). |

## Verification Receipts

- **Evidentia `OMEV02` (`rlvr_gate_policy.evp`):**
  - `OMEV02_KERNEL_V2_PASS profile=1 decls=23 slab_merkle_root=9ff3f050e0a8ec262b2aa2bfa1fde740dbed22354464989a37478c1f2dcf4aab payload_sha256=95909b8b696fbc7ee730c5e87bdd1d756c7dbd65ef01616ea883efe249bb3f38 axiom_mask=0 declared_axioms=NONE`
- **Static Inspection & Self-Test (`rlvr_gate.om`):**
  - `omega-inspector scan --strict rlvr_gate.om`: `rc=0`, `CLEAN` (`functions=39`, `edges=75`, `max_regs=54`, `param_over6=0`, `err9_params=0`, `err16_syntax=0`, `err11_ambig=0`).
  - `RLVR_GATE_SELFTEST PASS checks=14` (Spark AArch64 Linux).
  - `ck-prep` smoke on `525 MiB` `champ_22.9m_p26_c994.ck`: `CK_PREP_OK params=22914432 step=0 total=1000 lr_micro=50 in_fnv=586c9238ea8a6887 out_fnv=282dac9e68dab0ab` (`2 s`).
- **Rule 24 Mutation Self-Check (`3/3` killed, cleanly restored):**

| Mutant | Injected Defect | Observed Result |
|---|---|---|
| `MUT1 bypass_seen_zero` | Changed `if ne seen 0` to `if gt seen 999` | Caught by `selftest` (`rc=15`) |
| `MUT2 admit_regressed_pass` | Changed `if gt pass best_pass` to `if ge pass best_pass` | Caught by `selftest` (`rc=14`) |
| `MUT3 evp_bad_zero_leak` | Changed `zeroLeak (Nat.succ k) = 0` to `= 1` | Rejected by `evidentia_kernel_v2` (`OMEV02_KERNEL_V2_REJECT rc=76`) |

- **Live Spark Silicon Verification (`tmux omega-forge-rlvr`, `XID_DELTA=0`):**
  - **Round 1 (legacy `repo-train.om`, caught live):** Phase A `sp_kept=72`, Phase B `440` BF16 steps (`bpb 1.071291 -> 1.064393`, `nan_skips=0`, `xid_delta=0`), Phase C caught `SCORE tasks 159 pass 22 passcut 0 seen 6` -> **`GATE_REJECT_rc41`** (zero promotion).
  - **Round 2 (zero-leak `forge-gb10-overnight/data/train.om`):**
    - Phase A (`61 s`, cores `8-11`): `sp_kept=72` (`sp_pool=690`), `repo_pct=30`, `lr_micro=60`, **`SEENSUM tasks 165 seen 0 functions 61748`**.
    - Phase B (`45 s` train / `53 s` wall, lease `13:57:30Z -> 13:58:26Z`, `xid_delta=0`): `450` BF16 steps reaching `lr_nano=6000` at **`40,960 tok/s`**, `nan_skips=0`, `seal_bytes=1400`, `tamper_rc=61`, held-out `bpb_micro=1072574`.
    - Phase C: **`SCORE tasks 165 pass 22 passcut 0 seen 0`** (`compile=163`), `rlvr_gate` returned `rc=0` **`KEEP`** (incumbent `26/165` preserved).
  - **Round 3** started cleanly (`sp_kept=72`, `SEENSUM tasks 165 seen 0 functions 61820`, GB10 lease `14:03:28Z -> 14:04:26Z`, `xid_delta=0`).
- **Companion Fix (`bench/hutter/m3/m3_lm_run.sh`):** Fixed cumulative step tracking via `state.env`, `latest.ck` offset `72` fallback, and `FORGE_CKPT` parsing (live Round 7 reached `total_steps=7500`, `promoted=5`, unseen `enwik9` `1.567 bpb`, `204,744,127 B` projected total MDL).
- **Honest Scope:** `physical_gb10_gpu=FULL_WORKLOAD_GPU_PASS` (`XID_DELTA=0`), `host_cpu_spark_a64=HOST_VERIFIED`, `host_cpu_macos_a64=NOT_RUN` (local `~/.local/bin/omc` emitted Linux ELF64 without macOS target flag), `physical_amd_gpu=NOT_RUN`, `physical_intel_gpu=NOT_RUN`.

## Live Operations (Spark)

```sh
cat /home/drakestapleton/work/forge-rlvr-live/latest.txt
tail -n 20 /home/drakestapleton/work/forge-rlvr-live/ledger.tsv
touch /home/drakestapleton/work/forge-rlvr-live/PAUSE   # pause between rounds
rm -f /home/drakestapleton/work/forge-rlvr-live/PAUSE   # resume
touch /home/drakestapleton/work/forge-rlvr-live/STOP    # stop cleanly
```

## Live Fleet Dashboard

`tools/rsi_fleet_dash/fleet_dash_httpd.om` (`omega-inspector CLEAN`, `FLEET_DASH_HTTPD_SELFTEST PASS checks=4`, AienOS `brand check: 0 failure(s), 0 warning(s)`) runs on Spark `127.0.0.1:18779` inside `tmux omega-fleet-dash`. Forward to your MacBook with:

```sh
ssh -fNT -o ExitOnForwardFailure=yes -L 127.0.0.1:18779:12779 spark
# Open http://127.0.0.1:18779
```
