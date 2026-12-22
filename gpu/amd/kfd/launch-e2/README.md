<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# gpu/amd/kfd/launch-e2: Pin-to-Node & E2 Staged Direct-KFD Launcher (Candidate)

Pure seeded Omega (`OM-2`) candidate upgrade to `gpu/amd/kfd/launch/` combining:

1. **Single-node KFD pin-to-node (`OMEGA_KFD_NODE`, DRA-523):**
   - `nodepin` runs before `/dev/kfd` is opened. Unset `OMEGA_KFD_NODE` refuses with exit `66` (`OMEGA refuse topology field=node-unset`); malformed values refuse with exit `66` (`OMEGA refuse topology field=node-value`).
   - `OMEGA_KFD_NODE=<N>` reads only `/sys/class/kfd/kfd/topology/nodes/<N>/{gpu_id,properties}` and opens only that node's `/dev/dri/renderD<minor>`, avoiding scans of unrelated topology nodes on shared hosts.
   - `discover` performs a one-time topology scan to identify `<N>`.
   - `OMEGA_KFD_NODE=scan` is an explicit opt-in for single-tenant hosts and CPU gate fixtures.

2. **Staged AQL publication & diagnostic plan modes (DRA-534):**
   - `plan`: baseline contract (system fence scope on all packets, single doorbell per step).
   - `plan2`: interior agent-scope fences + staged doorbells (`1, 2, 4 .. 256` packets).
   - `plan3`: `plan2` plus agent-scope acquire on packet 0 during decode steps (`step >= n_prompt`).
   - `plan3a`, `plan3c`, `plan3t`, `plan3v`, `planscope`, `planstage`: diagnostic isolation modes (2 MiB buffer alignment, cached AQL ring, per-step `OMEGA_PHASE` timings, VRAM token cell, and single-axis scope/stage toggles).

3. **10 s alarm diagnostics:**
   - When a dispatch wait crosses 10 s, `slowdiag` prints `alarm_read_pointer`, `alarm_write_pointer`, and `alarm_signal_value` once per alarmed wait alongside caller-deadline enforcement (`exit 75`).

## Status

- **Host-verified** via `gpu/amd/e2/gate.om` (`OMEGA-GPU-AMD-E2 PASS ... hardware=NOT_RUN`).
- **Physical MI300X / MI325X qualification:** E2 `plan3` and hybrid E4v2 runs are archived in `evidence/amd-session-b-20261211/`, `evidence/amd-session-c-20261211/`, `evidence/amd-session-e-mi300x-20261212/`, and `evidence/amd-session-e-mi325x-20261212/` (`gpu/amd/kfd/launch/` and `gpu/amd/card.tsv` retain the historical `2026-12-09` baseline untouched).
