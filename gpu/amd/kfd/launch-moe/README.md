<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# gpu/amd/kfd/launch-moe: `OMPLAN04` MoE Direct-KFD Launcher

Pure seeded Omega (`OM-2`) direct-KFD launcher variant used by the M11 MoE package (`gpu/m11/gate.sh`, `gpu/m11/pack-m11.sh`). It builds by concatenating `common.om`, `elf.om`, `device.om`, `dispatch.om`, `plan.om`, `main.om`, and `gpu/amd/kfd/cli.om` under `om2`.

## Differences from `gpu/amd/kfd/launch-e2/`

1. **`OMPLAN04` plan format (`plan.om`):**
   - Adds `planv4` (`magic 0x34304e414c504d4f`, 120-byte header) alongside `OMPLAN01`/`02`/`03`.
   - Validates piece table offset/count (`planpiecescheck`, bounded to `98,304` piece entries) and enforces `kind == 5` zeroed offset/size checks (`preason12`, `preason17`).
2. **1 MiB staging buffer (`common.om`):**
   - Expands `global chunk uchar` from `4,096 B` to `1,048,576 B` (1 MiB) and guards `zeromap` for `n == 0`.
3. **Shared `OMEGA_KFD_NODE` pinning and dispatch:**
   - Retains single-node pin-to-node checks (`discover`, `OMEGA_KFD_NODE=<N>`), `run`/`inspect`/`vadd` modes, staged AQL publication, and 10 s alarm diagnostics.

## Status

- **Host-verified** via `gpu/m11/gate.sh` (and packaged for target execution by `gpu/m11/pack-m11.sh`).
- **Physical AMD GPU execution** of the M11 122B worker remains unmeasured (`gpu/m11/serve/README.md`).
