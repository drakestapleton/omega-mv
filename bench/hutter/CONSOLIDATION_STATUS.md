<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# Omega RSI Fleet Slowdown & Consolidation Status (`2026-12-21`)

This document is the single source of truth for the Spark Omega RSI fleet and the consolidated `codex/rsi-consolidated` branch.

## What This Unlocks

Instead of six competing RSI loops saturating DGX Spark (`load average 21.64`, `97%` disk) and four forked MacBook worktrees drifting out of sync, only the two loops still making measurable gains keep running, and all Hutter, Forge RLVR, Tile RSI, Crucible RSI, Fleet Dashboard, and self-healing supervisor code lives in one clean branch (`codex/rsi-consolidated`).

## Live Spark Fleet Status

| Loop | State | Best Result Achieved | Notes |
| --- | --- | --- | --- |
| **`omega-mp3-rsi`** | **RUNNING** | `32` promotions, `pages=561,114` (`-32,742` vs. `593,856` originals) | Still gaining (`+3` promotions since reboot) |
| **`omega-hutter-rsi`** (M2-PAR) | **RUNNING** | `m10=1,931,415 B`, `fit=703,023 B`, `sep=474,697 B` | Promoted `r=150` (`-567 B` on `m10`) |
| **`omega-hutter-m3-lm`** | **PAUSED (`STOP`)** | `20` promotions, `1.377141 bpb`, `181,064,377 B` projected MDL | Best checkpoint saved (`champion.ck`, `champion.omq4`); drifted to `1.434 bpb` in `r=67` |
| **`omega-forge-rlvr`** | **PAUSED (`STOP`)** | `2` promotions, `30/165` pass (`162/165` compile, `sp_pool=4,001`) | Plateaued since `r=11` (`seen=0` after historical `r=1`) |
| **`omega-tile-rsi`** | **PAUSED (`STOP`)** | `45` silicon passes (`xid_delta=0`), scores `517/517/655` | `0` improvements in `895` rounds |
| **`omega-crucible-rsi`** | **PAUSED (`STOP`)** | `7/7` mutants, `eg_after=4`, `med_us=159,598` (`base_us=156,713`) | `0` admissions in `589` rounds |

Companion services kept running: `omega-mp3-files`, `omega-rsi-view` (`:41915`), `omega-fleet-dash` (`:18779`), and `omega-rsi-fleet` (under nested `aien-studio` `aien-supervise`).

### Controls

- **Resume any paused loop:** `rm -f /home/drakestapleton/work/<dir>/STOP` (`omega-rsi-fleet` restarts it within `30s`).
  - `<dir>` is one of: `hutter-m3-lm-live`, `forge-rlvr-live`, `tile-rsi-live`, `crucible-rsi-live`.
- **Pause all auto-restarts:** `touch /home/drakestapleton/work/fleet-dash-live/STOP_FLEET` (remove to re-enable).

## Consolidated Branch Lineage (`codex/rsi-consolidated`)

Base: `6984253cb` (shared ancestor of both `codex/hutter-m3-fix` and `codex/crucible-rsi-loop`).

1. `7119f4066` `feat(omc)`: 256-bit x86-64 AVX2/FMA3 SIMD, paired-NEON lowering, and `vdot16`
2. `748d570bb` `bench(hutter)`: M1 reversible MediaWiki XML, case, and co-designed dict transform
3. `372b6b0e7` `feat(hutter)`: M2 policy-driven core, Turing RSI, and Evidentia MDL proof
4. `9c287f77f` `feat(hutter)`: M2-PAR 6-core parallel RSI, folded champion, and co-evolving dict knobs
5. `25fc92903` `feat(hutter)`: M3 compact neural Wikipedia subword LM loop and `OMEV02` MDL proof
6. `697609bef` `fix(hutter-m3)`: `best.ck` promotion, `state.env` persistence, RNE `f16` `Q4_0`, fail-closed `dequant`
7. Cherry-picked from `codex/crucible-rsi-loop` (`cc18ce2f9..7fd1af750`):
   - `f54bde0b9` (`cc18ce2f9`): `train/forge/rlvr_loop/` and `tools/rsi_fleet_dash/` (kept `697609bef` `bench/hutter/m3/m3_lm_run.sh`)
   - `22d81ec27` (`b58a3f785`): `gpu/tile/rsi/`
   - `de9699de5` (`4d6ced969`): `bench/aien_crucible/rsi/`
   - `26b7a3141` (`7fd1af750`): `tile-rsi` uninitialized SM121 register read guard
8. Consolidation commit: `tools/rsi_fleet_dash/omega-rsi-fleet-ensure`, `tools/rsi_fleet_dash/omega-rsi-fleet.svc`, and this status record.

## Prerequisite Before Landing on `omega-mv` `main` (`bf68f1eef`)

Do **not** open `codex/submit-*` yet. Spark `omega-mv` `main` (`bf68f1eef`) includes the unified `omc`/`omgc` compiler rewrite (`e5999687b..bf68f1eef`), whereas `7119f4066` adds `+922` lines to the older `seed/omc/omc.om`. Rebasing `7119f4066` onto `bf68f1eef` is a separate compiler-bootstrap milestone that requires a diff-matched `omc-gate-stamp`, downstream corpus build, `gate_diff.om`, `gate_enc.om`, and the AIEN Crucible gate before landing.
