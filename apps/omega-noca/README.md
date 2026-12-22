<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# Omega-NOCA + Meta Muse Glimmer 1.5 (100% Pure Seeded OM-2)

Omega-NOCA replaces the legacy macOS NOCA computer-use stack (Colima Linux VM, Docker, OpenShell gateway, Go router, and three PyInstaller Python controllers) and serves Meta Muse Glimmer 1.5 (`muse-glimmer-1.5-30b-nvfp4`, 52 text layers + 50 vision layers + ATEM tool calling) natively on DGX Spark Blackwell GB10 using 100% Pure Seeded OM-2 (`.om`) binaries built by `seed/out/omc`.

What this unlocks: you get direct native CoreGraphics screenshots on Apple Silicon (`56` to `130 ms` instead of `963` to `2,935 ms`), `2` to `4 ms` native terminal execution, zero background Linux VMs (`2,058 MiB` physical VM RAM and `408 MiB` RSS reclaimed), and local end-to-end multimodal desktop automation driven by Meta Muse Glimmer 1.5 with clean Qwen4-35B fallback on Spark.

## Chronological Progression & Benchmarks

| Stage | Date | Stack | Disk Footprint | Idle MacBook RAM / Procs | Screenshot + Base64 | Live GB10 & MacBook Status |
|---|---|---|---|---|---|---|
| 1. Stock NOCA baseline | 2026-12-22 | Colima VM + Docker + OpenShell + Go `noca` + 3 PyInstaller Python controllers + Spark Qwen4 | `3.62 GB` (`~/.colima` 3.2G + `~/.noca` 392M + `noca` 26M) | `408.9 MB` RSS + `2,058 MB` VM footprint, `14` procs | `963` to `2,935 ms` | Baseline measured on Apple Silicon MacBook |
| 2. Pure-OM-2 Omega-NOCA + Qwen4-35B | 2026-12-22 | Native arm64 Mach-O `omega-noca` (`130 KiB`) + `omega-noca-router` (`66 KiB`) + Spark Pure-OM-2 `qwen4-35b-nvrm` | `200 KiB` MacBook binaries | `1.41 MB` RSS (`0 MB` VM), `1` proc | `59` to `114 ms` | Verified `7/7` mutants; superseded as default by Stage 3 |
| 3. Pure-OM-2 Omega-NOCA + Meta Muse Glimmer 1.5 | 2026-12-22 | Native arm64 Mach-O `omega-noca` (`130 KiB`) + `omega-noca-router` (`66 KiB`) + Spark `gpu_router` (`68 KiB`) + unified `muse-glimmer-nvrm` (`400 KiB`, 52L text + 50L vision, ModelOpt NVFP4 + MXFP8 + BF16 HMMA) | `200 KiB` MacBook + `468 KiB` Spark binaries (`0` Python/Go/C/Docker/CUDA) | `0.62` to `0.70 MB` RSS (`0 MB` VM), `1` proc (`0` direct) | `56` to `130 ms` (`288` to `359 KiB` PNG); `2` to `4 ms` terminal | `FULL_WORKLOAD_GPU_PASS`, `XID_DELTA=0`, `payload_bytes=18715320320`, `workload_kind=transformer`, `gemm_shape=6656x19968`, `layers=102`, `model=muse-glimmer-1.5-30b-nvfp4` (`31/31` mutants caught) |

## Repository Layout (`apps/omega-noca/`)

- `src/`: MacBook Apple Silicon (`target a64macos`) computer-use agent (`darwin_ffi.om`, `json_b64.om`, `computer_mac.om`, `terminal_browser.om`, `http_spark.om`, `agent_main.om`) and drop-in `:8090` router (`router_main.om`).
- `router/`: Spark AArch64 Linux non-blocking `B=8+` concurrent GPU/CPU model router (`gpu_router.om`, 16 MiB multimodal request buffers, `BOARD.md` + VRAM flock guard, clean Glimmer/Qwen4 model switching).
- `glimmer/`: Spark Blackwell GB10 NVRM engine for Meta Muse Glimmer 1.5-30B-NVFP4 (`01_nvrm_sass.om`, `02_gl_kernels.om`, `03_tok_safetensors.om`, `04_gl_engine.om`, `05_gl_vision_stub.om`, `06_gl_http_atem.om`, `glimmer_vision.om`).
- `tests/`: Pure Seeded-OM-2 mock servers and unit/vision test drivers (`test_multiturn_mock.om`, `mock_gpu_backend.om`, `test_text_unit.om`, `test_glimmer_vision.om`, `test_harness_prelude.om`).

## Build & Verify

All 8 standalone Pure-OM-2 units (`omega_noca_agent`, `omega_noca_router`, `omega_noca_mock_server`, `omega_noca_spark_router`, `omega_noca_mock_gpu_backend`, `muse_glimmer_nvrm`, `muse_glimmer_nvrm_text_only`, `muse_glimmer_vision_test`) are registered in `apps/units.tsv` and compiled deterministically (2x identical bytes, exit 0, empty stderr) by `apps/units-gate.om`:

```sh
# 1. Verify all apps/ units (including all 8 Omega-NOCA + Muse Glimmer 1.5 units)
{ printf 'om2\n'; cat seed/ng/sha256.om apps/units-gate.om; } | seed/out/omc > /tmp/apps-units-gate
chmod +x /tmp/apps-units-gate && /tmp/apps-units-gate

# 2. Build MacBook Apple Silicon Mach-O binaries
cat apps/omega-noca/src/darwin_ffi.om apps/omega-noca/src/json_b64.om \
    apps/omega-noca/src/computer_mac.om apps/omega-noca/src/terminal_browser.om \
    apps/omega-noca/src/http_spark.om apps/omega-noca/src/agent_main.om \
  | seed/out/omc-macos > omega-noca
codesign --force --sign - omega-noca
seed/out/omc-macos < apps/omega-noca/src/router_main.om > omega-noca-router
codesign --force --sign - omega-noca-router

# 3. Build Spark AArch64 Linux router & unified Muse Glimmer 1.5 NVRM server
seed/out/omc < apps/omega-noca/router/gpu_router.om > omega-router
cat apps/omega-noca/glimmer/01_nvrm_sass.om apps/omega-noca/glimmer/02_gl_kernels.om \
    apps/omega-noca/glimmer/03_tok_safetensors.om apps/omega-noca/glimmer/04_gl_engine.om \
    apps/omega-noca/glimmer/glimmer_vision.om apps/omega-noca/glimmer/06_gl_http_atem.om \
  | seed/out/omc > muse-glimmer-nvrm
```

## Usage

```sh
omega-noca health [--port P]
omega-noca bench
omega-noca selftest
omega-noca run "<task>" [--model NAME] [--reasoning-effort low|medium|high|xhigh] \
  [--auto-approve] [--max-steps N] [--save-shot PATH] [--port P]
```

Default model is `muse-glimmer-1.5-30b-nvfp4` (overridable via `--model` or `OMEGA_NOCA_MODEL`, e.g. `qwen4-35b-a3b-nvfp4`) with default `reasoning_effort="low"` (overridable via `--reasoning-effort` or `OMEGA_NOCA_REASONING_EFFORT`).

## License

Licensed under `Apache-2.0 WITH LLVM-exception` (see repository root `LICENSE` and `NOTICE`).
