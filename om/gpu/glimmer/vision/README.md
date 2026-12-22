<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# Meta Muse Glimmer 1.5 Pure Seeded-Omega SM121 Vision Encoder (ViT-G/14)

This module encodes RGB images (PPM P6/P3 or 24-bit BMP) into `[N_vis, 6656]` FP32 visual embeddings for **Meta Muse Glimmer 1.5 (30B NVFP4)** directly on NVIDIA GB10 (Blackwell SM121) using 100% pure seeded Omega (`.om` compiled by `seed/out/omc`). There is zero C, zero CUDA toolkit, zero `libcuda.so.1`, and zero Python scaffolding in this pipeline. The compiled `glimmer-vision` binary is a single static AArch64 ELF executable (`ldd: not a dynamic executable`) that streams all 1,159 vision tensors from Shard 5 (`model-00005-of-00005.safetensors`), executes all 50 ViT-G/14 layers plus adapter, projection, and weightless RMSNorm natively through `/dev/nvidia*`, and writes `[N_vis, 6656]` FP32 embeddings ready to splice at `image_token_id=200092` in the text decoder.

## Architecture & Exact Forward Math

All 1,159 vision tensors live in Shard 5 (`model-00005-of-00005.safetensors`, `payload_bytes=1730770120`, `8+hdr_len=139808`).

| Stage | Spec & Exact Math | SM121 Kernel |
|---|---|---|
| Preprocess & Patchify | `smart_resize` to multiples of 28 (`patch_size=14, merge_size=2`), `pixel * (2.0/255.0) - 1.0`, `(temporal=2, channel=3, 14, 14)` -> `[N_patch, 1176]` | Host pure OM-2 (`image_io.om`) |
| Patch Embed + Pos Table | `BF16 [1536, 1176]` linear + 4-tap bilinear `align_corners=False, padding="zeros"` interpolation of `32x32` `position_embedding_table` (`grid_thw[:, [0,2,1]]`) | `bf16_linear`, `pos_embed_add` |
| `ln_pre` + Window Permute | Standard `LayerNorm(1536, eps=1e-5)` (`weight`, `bias`) + `window_index` gather (`32x32` patch windows) | `layernorm_f32`, `gather_rows_f32` |
| 50 ViT-G/14 Layers | `[window, window, window, full] x 12 + [window, full]` (`D=1536, H=16, hd=96, I=8960`) | |
| - Attention Projections | `q_proj, k_proj, v_proj, proj`: MXFP8 (`F8_E4M3` + `U8` UE8M0 group-32 `weight_scale_inv`, multiply directly) + F32 bias | `mxfp8_linear_bias` |
| - 2D Axial RoPE | `position_ids = position_ids.flip(-1) + 1`, `theta=10000.0`, `rotate_half` (`hd=96`) | `rope_2d_vis` |
| - Bidirectional Attention | Online softmax (`scale = 1/sqrt(96)`), per-token window `[win_start, win_end)` or full `[0, N_patch)` bounds | `vit_attn_bidir` |
| - MLP | `fc1`: W4A16 NVFP4 (`U8` E2M1 + `F8_E4M3` block-16 `weight_scale` + `F32` `weight_scale_2` multiply directly) + bias -> exact `erf` GELU -> `fc2` MXFP8 + bias | `nvfp4_linear_bias`, `gelu_f32`, `mxfp8_linear_bias` |
| Post-Encoder & Projection | `reverse_indices` restore -> `ln_post` -> `2x2` channel-major `pixel_shuffle` (`1536 -> 6144`) -> `vision_adapter` (`6144->4096` GELU `4096->4096` GELU, BF16) -> `vision_projection` (`4096->6656`, BF16) -> weightless `perception_emb_norm` (`RMSNorm(with_scale=False, eps=1e-5)`) | `gather_rows_f32`, `layernorm_f32`, `pixel_shuffle_2x2`, `bf16_linear`, `gelu_f32`, `rms_norm_noweight` |

## Files

- `lookup_vis.om`: Standalone 1088-byte little-endian FP32 LUT generator (`256` E4M3FN + `16` E2M1 entries).
- `emit_vis.om`: Pure OM-2 SM121 SASS emitter for all 12 vision kernels (`<= R59`, 6-cycle ALU floor, 0 `sm121_addresses.om` hazards).
- `safetensors_vis.om`: Pure OM-2 Shard-5 safetensors parser and 2 GiB UVM arena loader verifying all 1,159 tensors (`payload_bytes=1730770120`) fail-closed.
- `image_io.om`: Pure OM-2 PPM (P6/P3) and 24-bit BMP image loader, `smart_resize` bilinear resampler, normalizer, patchifier, and deterministic geometric PPM generator.
- `encode.om`: Static SASS audit (`taCheck` + register ceiling), 13-test CPU-vs-GPU live parity suite, real-weight Layer 0 CPU cross-check, and 50-layer GB10 encoder.
- `vision_run.om`: Static CLI (`--audit`, `--parity`, `--gen-test`, `--encode`).
- `build.sh`: Pure seeded-Omega build and host audit script using `seed/out/omc`.

## Build & Usage (DGX Spark AArch64 Linux)

```sh
sh om/gpu/glimmer/vision/build.sh /tmp/glimmer-vision-out
/tmp/glimmer-vision-out/glimmer-vision --audit
/tmp/glimmer-vision-out/glimmer-vision --gen-test /tmp/test224.ppm 224
/tmp/glimmer-vision-out/glimmer-vision --parity
/tmp/glimmer-vision-out/glimmer-vision --encode --image /tmp/test224.ppm --out /tmp/emb224.f32 --verify-l0
```

## Static SM121 SASS Audit (Host-Only)

- Binary: `glimmer-vision` (260,128 bytes static AArch64 ELF, `ldd: not a dynamic executable`), `lookup_vis` (`1088`-byte LUT, SHA-256 `3f1f2591d06b17b189fab9a105b4a9e22ebd2f9445fd81a089769d7446c8ed8f`).
- Static verifier (`glimmer-vision --audit` running `gpu/tile/sm121_addresses.om` `taCheck`): **12/12 PASS**, `taCheck=0` on every kernel, peak GPR `R59 <= R61`, 6-cycle ALU floor:
  - `kernel[0]` (`bf16_linear`): 176 insns, `max_gpr=R59`, `taCheck=0`
  - `kernel[1]` (`pos_embed_add`): 88 insns, `max_gpr=R30`, `taCheck=0`
  - `kernel[2]` (`layernorm_f32`): 216 insns, `max_gpr=R35`, `taCheck=0`
  - `kernel[3]` (`gather_rows_f32`): 32 insns, `max_gpr=R26`, `taCheck=0`
  - `kernel[4]` (`mxfp8_linear_bias`): 232 insns, `max_gpr=R59`, `taCheck=0`
  - `kernel[5]` (`nvfp4_linear_bias`): 312 insns, `max_gpr=R59`, `taCheck=0`
  - `kernel[6]` (`rope_2d_vis`): 72 insns, `max_gpr=R35`, `taCheck=0`
  - `kernel[7]` (`vit_attn_bidir`): 104 insns, `max_gpr=R46`, `taCheck=0`
  - `kernel[8]` (`gelu_f32`): 56 insns, `max_gpr=R35`, `taCheck=0`
  - `kernel[9]` (`res_add_f32`): 32 insns, `max_gpr=R23`, `taCheck=0`
  - `kernel[10]` (`pixel_shuffle_2x2`): 80 insns, `max_gpr=R31`, `taCheck=0`
  - `kernel[11]` (`rms_norm_noweight`): 120 insns, `max_gpr=R33`, `taCheck=0`

## Live GB10 Verification Receipts

- Window & lease: exclusive `spark-window` `20261222T141257Z-ec41c4` + `omega-realizer` exclusive lease (`HTTP=201`, `boardEmitted=true`), fail-closed `sudo -n dmesg` (`DMESG_BASE=1866`, `XID0=0`, `XID1=0`, `XID_DELTA=0`).
- Scope: `FULL_WORKLOAD_GPU_PASS`, `workload_kind=transformer` (`vision_encoder`), `model=muse-glimmer-1.5-30b-nvfp4`, `payload_bytes=1730770120`, `layers=50`, `XID_DELTA=0`.
- Per-kernel CPU-vs-GPU numerical parity (`glimmer-vision --parity`): **13/13 PASS** (`max_abs_err <= 3.1e-5`):
  - `parity[0]` `bf16_linear` (`K=136`): `max_abs_err=0.000002`
  - `parity[1]` `pos_embed_add`: `max_abs_err=0.000000`
  - `parity[2]` `layernorm_f32` (`D=1536`): `max_abs_err=0.000000`
  - `parity[3]` `gather_rows_f32`: `max_abs_err=0.000000`
  - `parity[4]` `mxfp8_linear_bias`: `max_abs_err=0.000031`
  - `parity[5]` `nvfp4_linear_bias`: `max_abs_err=0.000001`
  - `parity[6]` `rope_2d_vis` (`H=16, hd=96`): `max_abs_err=0.000000`
  - `parity[7]` `vit_attn_bidir` (multi-window, `H=16, hd=96`): `max_abs_err=0.000000`
  - `parity[8]` `gelu_f32` (`[-6, +6]`): `max_abs_err=0.000000`
  - `parity[9]` `res_add_f32`: `max_abs_err=0.000000`
  - `parity[10]` `pixel_shuffle_2x2` (channel-major): `max_abs_err=0.000000`
  - `parity[11]` `rms_norm_noweight` (`D=6656`): `max_abs_err=0.000000`
  - `parity[12]` multi-window `36x36` `window_index` + `reverse_indices` roundtrip: `max_abs_err=0.000000`
- Real-weight Shard-5 50-layer runs (`tensors=1159`, `payload_bytes=1730770120`, load `1,319-1,433 ms` warm / `3,345 ms` cold):
  - Real-weight CPU cross-check (`patch_embedder` + 32x32 pos interp + `ln_pre` + L0 `norm1` + L0 MXFP8 `q_proj` + L0 NVFP4 `mlp.fc1`): `max_err=0.000023` PASS.
  - `224x224` PPM (`grid=16x16`, `256` patches -> `64` vis tokens x `6656`, `1,703,936`-byte output): `encode_ms=686` warm (`1,276 ms` cold), `finite=OK`, `tok0_rms=0.999999`, `all_rms=0.999913`, `tok0_l2=81.584267`, `fnv32=0xbd8f1a0c`, `tok0[0..3]=-1.057000, 1.808792, -0.811732, 1.368418`.
  - `448x448` (`grid=32x32`, `1024` patches -> `256` vis tokens x `6656`, `6,815,744`-byte output): `encode_ms=4885`, `finite=OK`, `tok0_rms=0.999999`, `all_rms=0.999752`, `tok0_l2=81.584290`, `fnv32=0x06486ad3`.
  - `504x504` multi-window (`grid=36x36`, `1296` patches across 4 windows -> `324` vis tokens x `6656`, `8,626,176`-byte output): `encode_ms=6011`, `finite=OK`, `tok0_rms=0.999999`, `all_rms=0.999866`, `tok0_l2=81.584282`, `fnv32=0xcf46d096`.

## Mutation Self-Checks (4/4 Caught on Live GB10, `XID_DELTA=0`)

Window `20261222T141517Z-e12bf4`, `XID_DELTA=0`, `FULL_WORKLOAD_GPU_PASS`, `workload_kind=transformer` (`vision_encoder`), `payload_bytes=1730770120`, `layers=50`:

| Mutant | Injected Fault | Outcome | Observed Failure |
|---|---|---|---|
| `mut1_ue8m0` | Wrong MXFP8 UE8M0 shift (`22` vs `23` in `visDecodeE8`) | CAUGHT (`rc=5`) | `parity[4] max_abs_err=44.997471 FAIL` |
| `mut2_drop_bias` | Dropped bias add in `visEmitMxfp8LinearBias` | CAUGHT (`rc=5`) | `parity[4] max_abs_err=0.770027 FAIL` |
| `mut3_shuffle` | Patch-major `k*D+c` vs channel-major `c*4+k` in `visEmitPixelShuffle` | CAUGHT (`rc=11`) | `parity[10] max_abs_err=497.000000 FAIL` |
| `mut4_no_perc_norm` | Dropped weightless `perception_emb_norm` in `visRunEncode` | CAUGHT (`rc=19`) | `FAIL: vision encode failed code=531` (RMS invariant) |
| Restored clean | Unmodified sources re-verified live on GB10 | PASS | 13/13 parity PASS + real-weight `224x224` `fnv32=0xbd8f1a0c` (`max_err=0.000023`), `XID_DELTA=0` |
