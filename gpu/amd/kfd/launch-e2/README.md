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
- **Physical MI300X qualification** of the `seed/out/omc`-pinned `launch-e2-x86` binary is **`NOT_RUN`** (pending Session A; `gpu/amd/kfd/launch/` and `gpu/amd/card.tsv` retain the qualified `2026-12-09` baseline untouched).
