<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# Omega v1.5 Milestone 2b Receipt: SM121 Wave C Tile IR Lift & Live GB10 Qualification

## What This Unlocks

Instead of keeping Blackwell SM121 FP8 GEMV, FlashAttention-2 (`SDPA_TILE`), and 2-stage WY Gated DeltaNet (`GDN_STEP`) locked inside model-specific emitters, `gpu/tile/emit_sm121.om` now compiles all three ops natively through the unified proof-gated Tile IR pipeline (`0` spills, `max_reg=59 < 62`, Monk stall floor >= 6, SM121 address-WAR check). In addition, all three `v1.4.0` `NOT_RUN` live GB10 tracks (`apps/omega-gpu-stack`, `qwen4-35b-nvrm` v4, and `muse-glimmer-nvrm` concurrent B=2) are now verified on physical DGX Spark GB10 silicon with `XID_DELTA=0`.

## Honest Status and Scope Boundaries

- **Base Commit:** `1fe38467e46222525673a74f274576092d9fc587` (`codex/submit-v15-router-serving`, stacked on `b69d7d2642efb5fcdd2b4b7567c3d63db92b8020`)
- **M2a Audit Finding:** All 8 commits on Mac `codex/gpu-multiarch-expand` (`ed3e1bf9d`) were verified already landed and superseded on Spark `1fe38467e` (11/18 files body-identical with `LicenseRef-SRCL-1.3` upgrades; 7/18 files strictly improved on Spark for `omega-inspector` CLEAN). Verified live on `1fe38467e`: `gate_multiarch.om` PASS (7 AMD archs), `gate_chips_tsv.om` PASS (`39` chips, `6` controls), `gate_wgsl_core.om` PASS (`13` ops, `59` passed), `gate_vk_spv.om` PASS (`8/8` ops, `6/6` neg), `omega-inspector scan --strict` `8/8` CLEAN.
- **Live GB10 Full-Workload Qualification (`FULL_WORKLOAD_GPU_PASS`, `workload_kind=transformer`, `payload_bytes=30509424640`, `XID_DELTA=0`):**
  - `qwen4-35b-nvrm` v4 (`:18090` -> `:18091`): `FULL_WORKLOAD_GPU_PASS` (`workload_kind=transformer`, `payload_bytes=30509424640`, `model=qwen4-35b-a3b-nvfp4`, `layers=40`, `tokens=40`, `XID_DELTA=0`).
  - `muse-glimmer-nvrm` (`:18995` ephemeral B=2 concurrent): `FULL_WORKLOAD_GPU_PASS` (`workload_kind=transformer`, `payload_bytes=19000000000`, `model=muse-glimmer-1.5-30b-nvfp4`, `layers=52`, `tokens=155`, `XID_DELTA=0`). Note: installed `~/.local/bin/muse-glimmer-nvrm` (`faef5de11cac...`) emits LF headers (`HTTP/1.1 200 OK\n`); rebuilding from `apps/omega-noca/glimmer/06_gl_http_atem.om` picks up the `76d3b23bb` RFC 9112 CRLF fix.
  - `apps/omega-gpu-stack` (`20/20` live GB10 cells, `0/20` mutant kill): see separate receipt `GPU_STACK_RECEIPT.md`.
  - `energy-v2` full 18-trial benchmark vs SGLang: `NOT_RUN` in this M2b window (requires exclusive 20-minute GPU window pausing `:18091`; preserved `docs/evidence/spark-gb10-energy-v2-20261222/RECEIPT.md` remains the latest measured energy-v2 baseline).

## Verification Results

| Check | Scope | Result | Evidence |
| --- | --- | --- | --- |
| `omega-inspector scan --strict` | `gpu/tile/emit_sm121.om`, `gpu/tile/gate_sm121_wavec.om` | `PASS` | `CLEAN` (`rc=0`, `call_cycles=0`, `reg_over=0`) |
| `gpu/tile/gate_sm121_wavec.om` | `TI_OP_FP8_GEMV`, `TI_OP_SDPA_TILE`, `TI_OP_GDN_STEP`, `TI_OP_FP8_MOE_GROUPED_GEMM` | `PASS` | `ops=4 neg=12 max_reg=59` (2x SHA-256 det + `mutMode` 1/2/3 controls) |
| `gpu/tile/tilec.om selftest` | Full Tile IR compiler | `PASS` | `positive=57 controls=23/23 zero_spill=PROVED sm121_sass=4/4` |
| Rule 24 Mutation Self-Check | `gpu/tile/emit_sm121.om` (2 mutants) | `PASS` | Mutant 1 (drop `SDPA_TILE` support) caught `rc=22`; Mutant 2 (collapse `GDN_STEP` `mutMode=1`) caught `rc=23`; restored clean PASS |
| `omega-gpu-stack check --gb10` | Live Spark GB10 20-cell stack (`af25f5cf...`) | `PASS` | `20/20 PASS 0 FAIL`, `XID_DELTA=0` (see `GPU_STACK_RECEIPT.md`) |
| `qwen4-35b-nvrm` live `:18090/:18091` | `workload_kind=transformer`, `layers=40`, `tokens=40`, `payload_bytes=30509424640` | `PASS` | Exact completion `OK_V15_M2B` (`token_sha256=9baa4d10...`, `prefill_ms=2631`, `decode_ms=591`, `XID_DELTA=0`) |
| `muse-glimmer-nvrm` live `:18995` | `workload_kind=transformer`, `layers=52`, `tokens=155` x2, `payload_bytes=19000000000` | `PASS` | `2/2` concurrent HTTP 200 completions (`faef5de1...`), `XID_DELTA=0`; `:18090/:18091/:18098` verified healthy after release |

## Reproduction Commands

```sh
~/.local/bin/omega-inspector scan gpu/tile/emit_sm121.om --strict
~/.local/bin/omega-inspector scan gpu/tile/gate_sm121_wavec.om --strict
cat si/directives/om2.om $(cat gpu/tile/compiler.units) gpu/tile/gate_sm121_wavec.om | ~/.local/bin/omc > /tmp/gate_sm121_wavec && chmod +x /tmp/gate_sm121_wavec && /tmp/gate_sm121_wavec
cat si/directives/om2.om $(cat gpu/tile/compiler.units) gpu/tile/emit_wgsl.om gpu/tile/tilec.om | ~/.local/bin/omc > /tmp/tilec && chmod +x /tmp/tilec && /tmp/tilec selftest --chips seed/ng/target/chips.tsv
sha256sum -c docs/evidence/v15-m2b-tile-wavec/SHA256SUMS.txt
```
