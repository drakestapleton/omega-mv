# TSNC v2 WebGPU Studio & General-Resolution Evidence Receipt (2026-12-16)

## Scope & Environment

- **Compiler & Runtime (`omega-mv`):** Pure seeded OM-2 compiled via pinned `~/.local/bin/omc` (`target a64macos`, SHA-256 `31e72871859828e19493d7395b9c70ff52e6f318bf1a8739863536d1897e2a72`) on Apple M2 (`Mac14,2`) and `seed/out/omc` (SHA-256 `df7fc6588cb997b19993179271e9563af0fbc75ca4e87d600138fd0c57a0e26b`) on DGX Spark AArch64.
- **Browser WebGPU Host:** `Google Chrome 159.0.8154.60` (`HeadlessChrome/159.0.0.0`), `apple metal-3`, `adapter.features.has("texture-compression-bc") === true`.
- **Site Builder & Verification (`aienos.com`):** Pure-Omega `om/site/` (`om/site/omc`, SHA-256 `3ad9f10f64309e7a...`) + independent Rust oracle (`crates/site-builder`), verified on DGX Spark Linux `ext4` at base commit `b91763c8` (held unpushed in detached worktree `/tmp/aienos-tsnc-studio`).

## 1. Phase 3 Offline Metal WebGPU Training, `op16` Decode, & BC7 Baseline (`256^2`..`2048^2`)

Measured on Apple M2 Metal WebGPU (`tsnc_mlp_train_step.wgsl` `op20` + `tsnc_mlp_decode.wgsl` `op16`) and pure-Omega `tsnc_bc7.om` / `tsnc_pbr.om` across 9-channel PBR (`Albedo sRGB + Normal Linear + ARM Linear`):

| Resolution | Raw 9ch (B) | BC7 3xTex (B) | TSNC v2 (B) | Compression Ratio (Raw / BC7) | GPU Peak Train (B) | GPU Train Time | GPU `op16` Decode | TSNC Albedo / Nrm / ARM PSNR (dB) | SSIM | Nrm Ang Err (deg) | BC7 Albedo PSNR (dB) | TSNC SHA-256 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | --- | ---: | ---: | ---: | --- |
| `256^2` (96 ep) | 589,824 | 196,608 | 10,537 | 55.98x / 18.66x | 13,426,544 | 18,045.5 ms | 6.54 ms | 24.13 / 24.36 / 21.23 | 0.839 | 15.71 | 47.82 | `f0ef73057ae01743e3bf72ef975f645bdc1d6a78059aa3ca575d3bfdb2756c51` |
| `512^2` (32 ep) | 2,359,296 | 786,432 | 30,937 | 76.26x / 25.42x | 21,180,272 | 23,946.4 ms | 17.25 ms | 23.01 / 23.22 / 20.09 | 0.805 | 15.53 | 51.39 | `5ad4782a365717b67b99ec37ec77b4e9d3aebd9ac0cf91a2dc2dd597a944e987` |
| `1024^2` (12 ep) | 9,437,184 | 3,145,728 | 112,537 | 83.86x / 27.95x | 52,195,184 | 35,761.5 ms | 59.69 ms | 15.47 / 18.12 / 13.60 | 0.624 | 28.70 | 55.04 | `23918ea59644e24b1c90f5d40aa35c4166b3b4be45a42e374fa64b382bba81c0` |
| `2048^2` (4 ep) | 37,748,736 | 12,582,912 | 438,937 | 86.00x / 28.67x | 25,849,712 | 48,044.8 ms | 238.39 ms | 16.45 / 16.29 / 13.50 | 0.838 | 75.15 | 58.89 | `e4c86e315c05981d4deeb5f392bb4ec77cea0a2763a082f93c051fb14ba3b97a` |

- GPU vs CPU numerical parity (`64^2` 1-step): `max_mlp_diff = 4.172e-7`, `max_lat_diff = 1.669e-6`.
- GPU `op16` decode vs CPU `tsnc_decode_pixel_uv` (`256^2`): exact match across all PBR metrics (`24.13 / 24.36 / 21.23 dB`, SSIM `0.839`, Nrm Err `15.71 deg`).
- Memory-budget negative control (`--w 2048 --h 2048 --max-mem 10485760`): `TSNC_TRAIN_GPU FAIL rc=72 reason=MEMORY_BUDGET_EXCEEDED need=115781264`.

## 2. Phase 6 Live WebGPU Studio Render Telemetry (`Chrome 159`, `1224x918` 2x HiDPI Viewport)

Measured via `window.__tsncStudioBench(30)` on `/tsnc/` (`public/js/tsnc-studio.js` using vectorized `vec4<f32>` uniform MLP cache) and `requestAnimationFrame` cadence:

| Resolution | Mode | Render Path | GPU Render Time (ms/frame) | GPU Unthrottled FPS | rAF Frame Time (ms) | rAF FPS | Console / Page Errors |
| --- | --- | --- | ---: | ---: | ---: | ---: | --- |
| `256^2` | `auto` | `NATIVE_BC` | 4.08 ms | 245.30 FPS | 16.67 ms | 60.00 FPS | 0 |
| `512^2` | `auto` | `NATIVE_BC` | 3.95 ms | 253.16 FPS | 16.67 ms | 60.00 FPS | 0 |
| `1024^2` | `auto` | `NATIVE_BC` | 3.98 ms | 251.47 FPS | 16.66 ms | 60.02 FPS | 0 |
| `2048^2` | `auto` | `NATIVE_BC` | 3.74 ms | 267.14 FPS | 16.67 ms | 60.00 FPS | 0 |
| `256^2` | `fallback` | `FALLBACK_DECODE` | 3.96 ms | 252.74 FPS | 16.67 ms | 59.99 FPS | 0 |
| `512^2` | `fallback` | `FALLBACK_DECODE` | 3.89 ms | 256.85 FPS | 16.67 ms | 60.00 FPS | 0 |
| `1024^2` | `fallback` | `FALLBACK_DECODE` | 4.17 ms | 239.62 FPS | 16.66 ms | 60.01 FPS | 0 |
| `2048^2` | `fallback` | `FALLBACK_DECODE` | 4.28 ms | 233.46 FPS | 16.66 ms | 60.01 FPS | 0 |

- Desktop (`1280x900`, `studio_desktop_1280.png`): `scrollWidth = 1272 <= 1280`, zero external requests, zero CSP violations, `tsnc_decode.wasm: PASS (3,095 B, ptr=65536)`, `NATIVE_BC (apple metal-3, feature=bc)`.
- Mobile (`390x1100`, `studio_mobile_390.png`): `scrollWidth = 390 <= 390`, zero horizontal overflow.

## 3. Separated Interop Claims

1. **Claim 1 (Pure-Omega `.tsnc` v2 round-trip): `PASS`** — Verified via `tsnc_gate` (`1,497 B`), `tsnc_train` (`1,593 B`), `tsnc_general_gate` (`18` tests, `6` negative controls), `tsnc_train_gpu`, and live WebAssembly `tsnc_decode.wasm` (`wasmtime 51.0.1` + `Chrome 159` `WebAssembly.validate === true`, zero `/home/` or `/Users/` bytes, `<= 1e-6` diff).
2. **Claim 2 (Intel C++17 `tsnc_shared` SDK interop): `PASS` (load & metadata/layer/latent verification)** — Compiled `tsnc_shared` C++17 harness on `sync-spark` loaded `trained_8x8.tsnc` (`1,593 B`) and all `256^2..2048^2` bundles (`TSNC_SDK_LOAD PASS`); `tsnc_decompress` ISPC kernels remain `NOT_RUN / NO_ISPC`.
3. **Claim 3 (Intel Dino Danger DX12 SM 6.10 sample): `NOT_RUN / REQUIRES_WINDOWS_DX12_SM6_10`**.
