<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# Pure-Omega Intel TSNC v2 Codec, BC1 Decoder, and 3-Layer MLP (`gpu/tsnc/`)

**What this unlocks:** Any Omega program or `omega-game-kit` renderer can load, validate, serialize, and decode standard Intel Texture Set Neural Compression (`.tsnc` v1/v2) PBR material bundles in 100% pure seeded OM-2 (zero C, zero DirectX 12, zero ISPC, zero Python) with bit-exact (`0-ULP`) parity against Intel's reference C++ SDK.

## Units

| Unit | Role |
| --- | --- |
| `gpu/tsnc/tsnc_codec.om` | Byte-packed little-endian `.tsnc` v1/v2 parser & writer over dynamic `enlarge` buffer, exact IEEE-754 `f16 <-> f32` round-to-nearest-even conversion (all 2,046 subnormals + quiet NaN preservation), and fail-closed bounds/enum/overflow validation. |
| `gpu/tsnc/tsnc_bc1.om` | Exact BC1 4x4 block decoder (4-color and 3-color modes, RGB565 bit replication) and bilinear latent mip sampler. |
| `gpu/tsnc/tsnc_mlp.om` | 3-layer column-major MLP evaluator (`12 -> {16,32,64} -> {16,32,64} -> {6,9,12}`, FP16/FP32, `ReLU`/`SiLU`/`GELU` with exact `tsnc_core.hlsl` GELU formula). |
| `gpu/tsnc/tsnc_gate.om` | Self-contained verification gate (exhaustive 65,536-value `f16` check, BC1 check, v2 + reordered EOF layout check, 6/6 fail-closed negative controls, 1-ULP mutant kill, `dump-fixture` / `verify-file` CLI). |
| `gpu/tsnc/tsnc_train.om` | Pure-Omega offline `.tsnc` v2 trainer (differentiable BC1 straight-through estimator + 3-layer MLP backprop + Adam optimizer, exporting Intel-SDK-verified `.tsnc` v2 files + broken-gradient negative control). |

## Tile IR Multi-Backend GPU Decoder (`gpu/tile/`)

Use the CPU decoder or the WGSL path in `gpu/tile/emit_wgsl.om` for recipe 16. The SPIR-V, Xe, SM121 and AArch64 emitters refuse the request with exit 72. Earlier offline artifacts validated instruction structure only and must not be used as nine-channel decoders.

## Honest Hardware Scope

- Host & CPU execution (`a64macos` Apple Silicon, `a64linux` DGX Spark Grace ARMv9): verified live (`tsnc_gate` and `tsnc_train` exit `0`, zero GPU touched)
- Physical Intel GPU execution: `NOT_RUN`
- Physical AMD GPU execution: `NOT_RUN`
- Physical NVIDIA GB10 GPU execution of TSNC recipe 16: `NOT_RUN` (SM121 refuses recipe 16 with exit `72`; note native NVIDIA kernel driver GB10 execution is verified for the five Q36 SM121 Tile kernels in `docs/evidence/q36-fp8-tile-20261217/RECEIPT.md`, whereas `vfio-pci` binding remains `BLOCKED_HARDWARE` due to ACPI IORT RMR).

## Build & Verify

```bash
# Apple Silicon macOS (~/.local/bin/omc)
{ printf 'target a64macos\nom2\n'; cat gpu/tile/sha256_dyn.om gpu/tsnc/tsnc_codec.om gpu/tsnc/tsnc_bc1.om gpu/tsnc/tsnc_mlp.om gpu/tsnc/tsnc_gate.om; } | ~/.local/bin/omc > /tmp/tsnc_gate
chmod +x /tmp/tsnc_gate && codesign -s - -f /tmp/tsnc_gate
/tmp/tsnc_gate

{ printf 'target a64macos\nom2\n'; cat gpu/tile/sha256_dyn.om gpu/tsnc/tsnc_codec.om gpu/tsnc/tsnc_bc1.om gpu/tsnc/tsnc_mlp.om gpu/tsnc/tsnc_train.om; } | ~/.local/bin/omc > /tmp/tsnc_train
chmod +x /tmp/tsnc_train && codesign -s - -f /tmp/tsnc_train
/tmp/tsnc_train

# Linux AArch64 (DGX Spark / ~/omega-mv/seed/out/omc)
cat si/directives/om2.om gpu/tile/sha256_dyn.om gpu/tsnc/tsnc_codec.om gpu/tsnc/tsnc_bc1.om gpu/tsnc/tsnc_mlp.om gpu/tsnc/tsnc_gate.om | ~/omega-mv/seed/out/omc > /tmp/tsnc_gate
chmod +x /tmp/tsnc_gate && /tmp/tsnc_gate
```
