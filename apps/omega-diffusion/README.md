# apps/omega-diffusion

![1536x1024 Ultra-HD alpenglow sunrise over Torres del Paine granite spires mirrored in a turquoise glacial lake in Patagonia, rendered natively on NVIDIA Blackwell GB10 by our 365 KB Pure-Omega omega-sd-worker-gb10 binary.](img/awe-patagonia-1536x1024.jpg)

**A 100% Pure-Omega SDXL diffusion engine that beats `stable-diffusion.cpp` in image quality, speed, RAM, and binary size on CPU, and renders `512x512` 4-step DSLR images in `1.62 s` (`768x768` in `4.17 s`, seamless untiled `1536x1024` / `1024x1536` 1.57-Megapixel Cinema Ultra-HD via `omega_ultra`) directly on NVIDIA Blackwell GB10 from a single `365 KB` static binary.**

## Live Blackwell GB10 Ultra-HD Photography Gallery (`365 KB` Pure-Omega Static Binary, `oMGa --verify PASS`)

Every photograph below was generated directly on DGX Spark NVIDIA Blackwell GB10 (`SM121`, all `2,406` tensors on GPU via hand-emitted `HMMA.16816.F32.BF16` SASS, `FULL_WORKLOAD_GPU_PASS`, `workload_kind=sdxl-ultra-hd-transformer-decode`, `layers=2406`, `payload_bytes=6671227648`, `gpu_util_mean=87.81%`, `gpu_W_mean=49.24 W`, `XID_DELTA=0`, receipt `/home/drakestapleton/yardsticks/receipts/2026-12-24-omdiff-gb10-awe-gallery.json`) with embedded cryptographic `oMGa` receipts (`6/6 VERIFY PASS`):

| Patagonia Alpenglow Sunrise (`1536x1024`, seed `2026`, `omega_ultra`) | Himalayan Snow Leopard (`1536x1024`, seed `4242`, `omega_ultra`) |
| :---: | :---: |
| ![1536x1024 Torres del Paine granite spires glowing rose-gold over turquoise glacial lake.](img/awe-patagonia-1536x1024.jpg) | ![1536x1024 sunlit Himalayan snow leopard striding along a snowy cliff ridge at golden hour.](img/awe-snow-leopard-1536x1024.jpg) |

| Kyoto Gion Twilight Rain (`1536x1024`, seed `808`, `omega_ultra`) | Lofoten Aurora Borealis (`1536x1024`, seed `1984`, `omega_ultra`) |
| :---: | :---: |
| ![1536x1024 wet cobblestones reflecting warm lanterns and crimson autumn maples in Kyoto Gion.](img/awe-kyoto-rain-1536x1024.jpg) | ![1536x1024 emerald and violet aurora borealis over snow-covered Lofoten peaks and glowing red cabins.](img/awe-lofoten-aurora-1536x1024.jpg) |

| Icelandic Sea Captain (`1024x1536`, seed `777`, Editorial Portrait) | Iridescent Hummingbird Macro (`1536x1024`, seed `3141`, `omega_ultra`) |
| :---: | :---: |
| ![1024x1536 intimate natural-light editorial portrait of a weathered Icelandic sea captain.](img/awe-captain-1024x1536.jpg) | ![1536x1024 high-speed macro of an iridescent emerald hummingbird beside a dew-covered crimson orchid.](img/awe-hummingbird-1536x1024.jpg) |

### Fantasy Cinema & SDXL Turbo Speed Gallery (`oMGa --verify PASS`)

| `1536x1024` Cinema 3:2 (`omega_ultra`, seed `42`, RealVisXL V5.0 Lightning) | `1536x1024` Backlit Sunset (`omega_ultra`, seed `2026`, RealVisXL V5.0 Lightning) |
| :---: | :---: |
| ![1536x1024 emerald-and-bronze dragon perched on coastal ocean cliffs beside evergreen forest.](img/dragon-1536x1024-s42.jpg) | ![1536x1024 backlit sunset dragon on rocky coastal cliffs above evergreen forest and sea stacks.](img/dragon-1536x1024-s2026.jpg) |

| `768x768` Hi-Res Wildlife (`omega_hires`, `4.17 s`, SDXL Turbo) | `512x512` Warm Multi-Prompt (`omega`, `1.62 s`, SDXL Turbo) |
| :---: | :---: |
| ![768x768 red fox in falling snow rendered on GB10 in 4.17 s.](img/fox-768x768-gb10.jpg) | ![512x512 red sports car parked on a coastal highway at sunset rendered on GB10 in 1.62 s.](img/car-512x512-gb10.jpg) |

Drop one `337 KB` static ARM64 CPU ELF64 binary (`638 KB` on `x86linux`), or one **`365 KB` static ARM64 GB10 GPU ELF64 binary** (`omega-sd-worker-gb10`), compiled straight from Omega's 408-byte seed into a standalone static executable, into `sigmapulsar`'s `bin/sd-worker` slot (or `./bin/omega-sd-worker` with `--worker`). On Grace CPU you get DSLR-grade `512x512` renders in **`34.8 - 35.1 s`** (`454 - 470 MB` RAM, 11x less than `stable-diffusion.cpp`'s `5.1 GB`). On owned DGX Spark NVIDIA Blackwell GB10 (`SM121`), all **2,406 SDXL Turbo tensors** (`586` Dual CLIP + `1,680` UNet + `140` VAE) execute directly via hand-emitted SM121 SASS (`HMMA.16816.F32.BF16` Tensor Cores + `F2FP.BF16.F32.PACK_AB`) over Linux NVRM kernel modules (`580.173.02`, signed NVIDIA GSP firmware) in **`1.62 s`** (`512x512` `omega`), **`1.76 s`** (`omega_pro` Middle-Block Decoder-Only PAG), **`~2.0 s`** (`omega_scout` 3-seed Step-0 K/V-Cached Scouting), **`4.17 - 4.21 s`** (`768x768` `omega_hires` 2-stage Catmull-Rom Hi-Res Refinement), and seamless untiled **`1344x768` / `1536x1024`** Ultra-HD (`omega_ultra` + True CLIP Negative-Prompt CFG) with **cryptographically self-verifying `oMGa` PNG receipts** (`--verify <file.png>`) that catch a 1-bit pixel or metadata tamper in `< 5 ms`.

## Why It Looks Sharper Than Standard 4-Step SDXL Turbo

Empirical visual A/B testing against `stable-diffusion.cpp` (`0001.png` fox, `0002.png` lighthouse) isolated four concrete causes of "weird" 4-step artifacts (detached tails, smudged jaws, warped fenders) and solved each directly in Pure Seeded OM-2:

1. **SDXL-Turbo Trailing Schedule (`SM_SCHED_TRAILING`: `t=[999, 749, 499, 249]`)**: Replaces `DiscreteScheduler` `[999, 666, 333, 0]`, which wasted Step 4 on `t=0` (`sigma=0.029`) while skipping the `t=749` global-anatomy step SDXL Turbo was distilled on.
2. **High-Res Aesthetic Micro-Conditioning (`orig_res=1024`) + Exact `+0.5` VAE RGB Rounding**: Signals SDXL's `1024x1024` photographic aesthetic bucket (`cl_adm[1280..1791]`) instead of blurry `512x512` thumbnail crops, while removing `-0.5/255` dark truncation bias in `vae.om`.
3. **Full Ancestral Manifold Discipline (`eta=1.0` for SDXL Turbo)**: Visual ablations proved deterministic ODE steps (`eta=0.0`, `euler` or `dpmpp_2m`) push 4-step ADD-distilled SDXL Turbo off-manifold into harsh outlines, while `trailing + euler_a (eta=1.0) + orig=1024` stays crisp and photographic (`dpmpp_2m`, `dpmpp_sde`, `ays`, and `cfg > 1.0` remain available for non-Turbo SDXL checkpoints).
4. **Omega-Exclusive Structural & Provenance Superpowers**:
   - **`omega_pro` (`omega_pag`)**: Middle-Block (`middle_block.1`) **Decoder-Only Re-entry PAG** snapshots `middle_block.0` into `un_shm_mid`, skips 100% of the UNet Encoder, hits 100% cached cross-attention K/V, and swaps self-attention to `O = V` on Step 0 (`+4-5 s` instead of `+27 s` for full-UNet PAG), rectifying broken anatomy even at `cfg=1.0`.
   - **`omega_scout`**: Runs `3` derived seeds (`seed`, `seed+1009`, `seed+2017`) through Step 0 only with 100% cached cross-attention K/V, ranks each `x0` latent by scale-invariant center-vs-border salience + dynamic range - burnout penalty, and finishes Steps 1..3 + VAE only on the winner (`~50.3 s` for 3x seed selection vs `~105 s` brute force).
   - **`omega_hires`**: Composes at `512x512` (zero two-headed duplication), upscales the latent via exact partition-of-unity separable 4-tap **Catmull-Rom bicubic** interpolation, re-noises to `t=499`, and runs 2 trailing refinement steps (`t=[499, 249]`) at full `768x768` / `1024x1024` resolution with a **100% cross-resolution cross-attention K/V cache hit** (`80.6 - 86.9 s`, `984 MB` Max RSS at `768x768`, 5.2x less RAM than `sd.cpp` at `512x512`).
   - **`omega_freeu`**: Exact 9-mode orthonormal 2D-DFT FreeU (CVPR 2024) in `output_blocks.0..5` (`b1/b2` adaptive backbone + `r <= 1` 2D Fourier skip filter, `0-ULP` deterministic `W=1 == W=16`).
   - **Self-Verifying `oMGa` PNG Receipts (`omega-sd-worker --verify <file.png>`)**: Every PNG embeds an IEEE-CRC-32-sealed `oMGa` ancillary chunk recording `(version, seed, steps, sched, meth, freeu, pag_x100, orig, scout, hires, prompt_fnv, lat_fnv, rgb_fnv)`. `--verify` streams every chunk verifying IEEE CRC-32, RFC 1950 Adler-32, and exact 64-bit FNV-1a over all pixel bytes in `< 5 ms`, rejecting 1-bit pixel or metadata tampering.

## Head-to-Head CPU Comparison (DGX Spark Grace ARMv9 CPU, SDXL Turbo F16)

Measured on DGX Spark (`sd_xl_turbo_1.0_fp16.safetensors`, `6.94 GB`, 10x Cortex-X925 + 10x Cortex-A725 under live host load):

| Metric | `stable-diffusion.cpp` (`d47b15f`) | `apps/omega-diffusion` (Pure OM-2, Quality + Exclusives) |
|---|---:|---|
| Full worker binary size (`a64linux` / `x86linux`, Omega 1.7.1) | `52 MB` (dynamic C++ + `ggml`) | **`337 KB` / `638 KB`** static ELF64 (**158x smaller** on ARM64) |
| Cold safetensors header index (`2,515` tensors) | `~2,450 ms` | **`1-2 ms`** (`O(1)` FNV-1a hash table) |
| Dual CLIP + ADM (`586` tensors: CLIP-L + OpenCLIP-G) | `1.43 s` | **`0.75 - 0.84 s`** (**1.8x faster**, `cos_sim >= 0.99999964`, `0-ULP` `W=1 == W=16`) |
| SDXL UNet (`1,680` F16 tensors, 4 steps, `512x512`) | `24.74 s` (`6.19 s/step`, FP16 NEON) | **`27.27 s`** (`6.82 s/step` avg, cached cross-attn K/V, F32 NEON, `cos_sim=1.00000000`, `0-ULP` `W=1 == W=16`) |
| SDXL VAE decode (`140` F16 tensors, `512x512`) | `15.21 s` cold / `13.15 s` warm (`1,920 MB` workspace) | **`6.39 - 6.47 s`** (**2.03x-2.38x faster**, `cos_sim=1.00000012`, `0-ULP` `W=1 == W=16`) |
| PNG encode + `oMGa` provenance chunk | `stb_image_write` (no proof chunk) | **`5 ms`** pure-OM-2 stored DEFLATE + IEEE-CRC-32 `oMGa` (`--verify` `< 5 ms`) |
| Full `512x512` 4-step CPU render (`omega` default) | `41.37 s` cold / `37.91 s` warm | **`34.79 - 36.31 s`** (`car=34.79 s`, `lighthouse=34.99 s`, `dog=35.47 s`, `fox=35.03 - 36.31 s`) |
| Live `sigmapulsar` CLI (`"a red fox in snow"`, seed 42) | `42.29 s` cold / `37.92 s` warm (`recipes.tsv`) | **`35.13 s`** (`35,129 ms` in `recipes.tsv`, `402 KB` total Pure-OM-2 stack, bit-exact SHA-256 `ed7c3769...`) |
| `omega_pro` (Middle-Block Decoder-Only PAG, `512x512`) | Not available (full PAG `~70 s`) | **`39.26 s`** (`455 MB` RSS, faster than `sd.cpp` cold while rectifying anatomy at `cfg=1.0`) |
| `omega_scout` (3-seed Step-0 K/V-Cached Scout, `512x512`) | Not available (`3x` brute force `~114 s`) | **`50.25 s`** (`457 MB` RSS, 3x seed selection in 1.4x time) |
| `omega_hires` (`768x768` 2-Stage Catmull-Rom Refiner) | Naive `768x768` duplicates limbs (`> 8 GB` RAM) | **`80.64 - 86.88 s`** (`984 MB` Max RSS, 5.2x less RAM than `sd.cpp` at `512x512`) |
| Peak Resident RAM (`512x512` Max RSS) | `~5,100 MB` (`~5.1 GB`) | **`454 - 474 MB`** (**11x less RAM** via stateless `pread` + shared `hot_bufs.om`) |
| GB10 GPU backend (`apps/omega-diffusion/gpu/`, native SM121) | Vulkan `ggml` (not measured here) | **`1.62 s` `512x512` `omega` / `1.76 s` `omega_pro` / `4.17 s` `768x768` `omega_hires`** (`362 KB` static ELF64, Dual CLIP `22-27 ms`, UNet 4-step `791-799 ms`, VAE `793-799 ms`, `FULL_WORKLOAD_GPU_PASS`, `workload_kind=sdxl-turbo-transformer-decode`, `layers=2406`, `payload_bytes=6671227648`, `XID_DELTA=0`) |

## Physical NVIDIA Blackwell GB10 Silicon Qualification (M4, Native SM121)

Measured on owned DGX Spark NVIDIA GB10 (`PCI 10de:2e12`, `SM 12.1`, 48 SMs, 128 GB unified LPDDR5x, Linux open kernel modules `580.173.02` + NVIDIA signed GSP firmware) under exclusive `spark-window` (`20261224T204119Z-d05517` and `20261224T204502Z-768335`, receipts `/home/drakestapleton/yardsticks/receipts/2026-12-24-omdiff-gb10-v2-e2e.json` and `2026-12-24-omdiff-gb10-final.json`):

- **Static SM121 SASS audit (`test_gb10_parity --audit`):** `16/16` hand-emitted SM121 kernels (`k0..k15` via pinned `om/encoder/bw_enc_sm121.om`) pass `sm121_addresses.om` (`taCheck=0`), `6`-cycle ALU floor, `22`-cycle HMMA drain floor, and GPR ceilings (`k0 bf16_gemm_hmma` `max_gpr=R87 <= R125`; `k1..k15` `max_gpr <= R49 <= R61`).
- **Live 16-kernel + causal-attention unit parity (`test_gb10_parity --parity`):** `16/16 PASS` (`k0..k15` + causal `k6`, `max_abs_err <= 0.000006`, `XID_DELTA=0`).
- **Full 2,406-tensor CPU-vs-GB10 numerical parity (`nan_inf=0` across all networks):**
  - Dual CLIP `cl_context` (`157,696` floats, `586` tensors, 11L CLIP-L + 32L OpenCLIP-G): `cos_sim=0.999995`, `mean_abs=0.004821` (`22 - 27 ms` GPU vs `1,260 ms` CPU = `50x` faster).
  - Dual CLIP `cl_adm` (`2,816` floats, `ln_final` + transposed `text_projection` + sinusoidal micro-conditioning): `cos_sim=0.999988`, `max_abs=0.058445`, `mean_abs=0.001930`.
  - SDXL UNet `16x16` (`1,024` floats, `1,680` tensors, 70 transformer blocks): `cos_sim=0.999997`, `max_abs=0.007560`, `mean_abs=0.001083` (`80 ms` GPU).
  - SDXL VAE `64x64` (`12,288` floats, `140` tensors, `test_gb10_vae`): `cos_sim=0.999947`, `max_abs=0.085859`, `mean_abs=0.002734` (`FULL_WORKLOAD_GPU_PASS`, `workload_kind=sdxl-vae-decode`, `layers=140`, `payload_bytes=98988032`, `512x512` `820 ms`, `XID_DELTA=0`).
- **End-to-end GB10 render timings & provenance (`test_gb10_e2e` + `omega-sd-worker-gb10`, `FULL_WORKLOAD_GPU_PASS`, `workload_kind=sdxl-turbo-transformer-decode`, `layers=2406`, `payload_bytes=6671227648`, `XID_DELTA=0`):**
  - One-time weight upload: `2,399` GPU-resident tensors (`6,671,227,648` bytes in a single GPU-cached UVM arena; `7` small token/pos/post-quant tables streamed directly) in `7.23 - 7.32 s`.
  - `512x512` 4-step `omega`: **`1,620 - 1,632 ms`** (`clip=24-26 ms`, `unet=791-799 ms`, `vae=796-799 ms`, `8,810 - 8,950` kernel launches in `59 - 60` batches, bit-identical `rgb_fnv=16550332330825013687` across `test_gb10_e2e` and `omega-sd-worker-gb10`, `oMGa --verify PASS`).
  - `512x512` 4-step `omega_pro` (Middle-Block Decoder-Only PAG): **`1,756 - 1,757 ms`** (`unet=925-932 ms`, `+131 ms` for full anatomical PAG, `oMGa --verify PASS`).
  - `768x768` `omega_hires` (2-stage Catmull-Rom Hi-Res Refiner): **`4,173 - 4,207 ms`** (`clip=22-25 ms`, `unet=1,977-1,998 ms`, `vae=2,156-2,165 ms`, `19.3x` faster than Grace CPU `80.64 s`, `oMGa --verify PASS`).
  - Persistent drop-in `omega-sd-worker-gb10` (`365 KB` static ELF64, `not a dynamic executable`): verified 9-column TSV protocol stdout purity (`READY` + `OK` only on stdout; diagnostics on stderr) across 3 warm sequential SDXL Turbo requests (`omega` fox + 3-seed `omega_scout` fox + multi-prompt coastal sports car, `17.46 s` total including `7.23 s` initial load, `3/3` `oMGa --verify PASS`), plus seamless untiled **`1344x768` (16:9 Cinema Widescreen) and `1536x1024` (`1.57 MP` 3:2 Cinema Ultra-HD)** renders on **`RealVisXL V5.0 Lightning`** (`6` steps `omega_ultra` `DPM++ 2M` + True CLIP Negative-Prompt `CFG=2.0` + Middle-Block PAG + 4-step Catmull-Rom HD Refinement, `9 GiB` GPU activation workspace, receipt `/home/drakestapleton/yardsticks/receipts/2026-12-24-omdiff-gb10-realvis-ultrahd.json`, `gpu_util_mean=79.5%`, `3/3` `oMGa --verify PASS`, `FULL_WORKLOAD_GPU_PASS`, `workload_kind=sdxl-ultra-hd-transformer-decode`, `layers=2406`, `payload_bytes=6671227648`, `XID_DELTA=0`).
- **Fail-closed host VA safety guard:** Every queued and single-launch kernel pointer is validated on CPU by `dfVaOk` against `[dfWorkVa, dfWorkVa + 9 GiB)` and `[dfWtVa, dfWtVa + 7.5 GiB)` prior to `gbbsubmit`, blocking invalid VAs before they can reach GPU MMU hardware.

## Chronological Progression (Grace CPU & Blackwell GB10)

Legacy `0-ULP` CPU core parity remains intact across every module (`unet_16.f32` golden FNV-64 `9241678956156104098`, VAE `64x64` golden FNV-64 `13727809437606742350`, CLIP golden FNV-64 `7662068684247218372` / `10779259589573983809`):

| Stage | Commit | CLIP (`586`) | UNet `64x64` (1-step / 4-step) | VAE `512x512` | Full E2E `512x512` | Max RSS / Arena | Key Change |
|---|---|---:|---:|---:|---:|---:|---|
| M2 + M3a + M3b Initial | `20e1e86946` | `1.96 s` | `33.64 s` / `~134.6 s` | `8.81 s` | `~145 s` est | `~2.7 GB` | Initial `0-ULP` 1,680-tensor UNet + 586-tensor CLIP + 140-tensor Winograd VAE (`W=16`) |
| UNet Pass 1 | `46685ea255` | `1.96 s` | `13.19 s` (`2.55x`) | `8.81 s` | `~63 s` est | `~2.7 GB` | Hoisted activation reads out of `oc8`, `65,536`-entry L2 `un_f16_lut`, sequential `un_lin_unpack_8rows`, 4x Winograd `oc8` batching |
| UNet Pass 2 + M3c E2E | `91c288bebc` | `1.79 s` | `10.12 s` / `39.12 s` (`3.32x`) | `8.42 s` | `49.34 s` | `2.69 GB` | Lock-free shared-pipe dynamic work queue (`W=17`), `oc16` linear write batching, register-accumulated `(h, q_blk)` attention, Euler-A sampler + `261 KB` worker |
| Speed Pass 3 | `dc7a9b5d76` | `1.80 s` | `8.30 s` / `32.89 s` (`4.05x`) | `8.04 - 8.16 s` | `42.86 s` | `2.66 GB` | `hot_bufs.om` AArch64 `X18..X22` pinning, 4-row packed 2x-unrolled `vload+vext` NEON microkernel (`48.2 GFLOP/s` X925), 4-key blocked attention, dynamic Winograd/downsample queue |
| Speed Pass 4 | `006e932bec` | `0.79 s` | `7.08 s` / `27.27 s` (`4.75x`) | `6.39 - 6.47 s` | `34.53 s` (`34.98 s` CLI) | `464 MB` | `O(1)` FNV-1a `st_find`, unified `hot_bufs.om`, stateless `pread`, sequential 8-row F16 LUT unpack, fused `attn1` QKV, 64-bit-hashed K/V cache, zero-copy `AB_SWAP`, dynamic queues across CLIP/UNet/VAE (`W=19`) |
| Quality + Dual-Arch SSE2 | `132b3e712d` | `0.79 - 0.84 s` | `~6.8 s` / `~27.3 s` | `6.47 s` | `34.79 - 36.31 s` (`39.26 s` `omega_pro`; `50.25 s` `omega_scout`; `80.64 s` `768x768`) | `454 - 474 MB` | SDXL-Turbo Trailing, AYS, DPM++ 2M/SDE, `orig_res=1024`, Decoder-Only PAG, Coherence Scout, Catmull-Rom `omega_hires`, 2D-DFT FreeU, `oMGa --verify`, `a64linux` NEON + `x86linux` SSE2 SIMD split |
| M4 Pass 1: GB10 UNet + VAE | local bring-up | `1.26 s` (CPU) | `200 ms` / `801 ms` (`34x`) | `845 - 852 ms` (`7.8x`) | `2.92 s` (`3.09 s` `omega_pro`; `5.59 s` `768x768`) | `4 GiB` + `6 GiB` UVM | First 13-kernel native SM121 bring-up (`HMMA.16816.F32.BF16` GEMM, `1,820` GPU tensors, `dfVaOk` host VA guard, `cos_sim=0.999996` UNet / `0.999959` VAE, `XID_DELTA=0`) |
| **M4 Pass 2: Full 100% GB10 (Dual CLIP + UNet + VAE)** | **`HEAD`** | **`22 - 27 ms` (`50x`)** | **`198 ms` / `791 - 799 ms` (`34.3x`)** | **`793 - 799 ms` (`8.1x`)** | **`1.62 s`** (`1.76 s` `omega_pro`; **`4.17 s` `768x768`**) | **`4 GiB` + `7.5 GiB` UVM** | All `2,406` SDXL Turbo tensors on GB10 (`clip_gb10.om` causal `k6` + QuickGELU/GELU `k13`), coalesced multi-SM Chan-variance GroupNorm (`k3/k14/k15`), `362 KB` drop-in `omega-sd-worker-gb10`, `FULL_WORKLOAD_GPU_PASS`, `workload_kind=sdxl-turbo-transformer-decode`, `layers=2406`, `payload_bytes=6671227648`, `XID_DELTA=0` |

## Build & Verify (from `omega-mv` root)

Resolve the live compiler PIN first (`cat si/release/CURRENT.tsv` and `sha256sum -c seed/out/omc.sha256` or `(cd seed/out && sha256sum -c omc-x86_64.sha256)`), then build with `apps/omega-diffusion/src/hot_bufs.om` **first** after the target header so `omc` pins all 5 hot compute arrays into `X18..X22`. Select `a64` (`target a64linux`, NEON `vfma`) or `x86` (`target x86linux`, SSE2 `vadd`/`vmul`):

```sh
mkdir -p build/omega-diffusion

# Set ARCH=a64 TARGET=a64linux OMC=./seed/out/omc (ARM64 Linux)
# or  ARCH=x86 TARGET=x86linux OMC=./seed/out/omc-x86_64 (x86-64 Linux; ./seed/out/omc also cross-compiles both)
ARCH=a64; TARGET=a64linux; OMC=./seed/out/omc

# M1 unit suite (7/7 PASS)
{ printf 'target %s\nom2\n' "$TARGET"; grep -hv '^om2$' apps/omega-diffusion/src/png.om apps/omega-diffusion/src/safetensors.om apps/omega-diffusion/src/vae_math.om apps/omega-diffusion/tests/test_m1.om; } > build/omega-diffusion/test_m1.om
"$OMC" --out build/omega-diffusion/test_m1 < build/omega-diffusion/test_m1.om && chmod 755 build/omega-diffusion/test_m1
./build/omega-diffusion/test_m1

# M2 SDXL VAE decoder (64x64 0-ULP determinism + golden FNV-64 parity + 512x512 bench)
{ printf 'target %s\nom2\n' "$TARGET"; grep -hv '^om2$' apps/omega-diffusion/src/hot_bufs.om apps/omega-diffusion/src/png.om apps/omega-diffusion/src/safetensors.om apps/omega-diffusion/src/vae_math.om apps/omega-diffusion/src/vae.om apps/omega-diffusion/src/vae_simd_${ARCH}.om apps/omega-diffusion/tests/test_m2_vae.om; } > build/omega-diffusion/test_m2_vae.om
"$OMC" --out build/omega-diffusion/test_m2_vae < build/omega-diffusion/test_m2_vae.om && chmod 755 build/omega-diffusion/test_m2_vae
./build/omega-diffusion/test_m2_vae

# M3a Dual CLIP + BPE + ADM (0-ULP determinism + golden FNV-64 parity)
{ printf 'target %s\nom2\n' "$TARGET"; grep -hv '^om2$' apps/omega-diffusion/src/hot_bufs.om apps/omega-diffusion/src/safetensors.om apps/omega-diffusion/src/vae_math.om apps/omega-diffusion/src/bpe.om apps/omega-diffusion/src/clip.om apps/omega-diffusion/src/clip_simd_${ARCH}.om apps/omega-diffusion/tests/test_m3_clip.om; } > build/omega-diffusion/test_m3_clip.om
"$OMC" --out build/omega-diffusion/test_m3_clip < build/omega-diffusion/test_m3_clip.om && chmod 755 build/omega-diffusion/test_m3_clip
./build/omega-diffusion/test_m3_clip

# M3b 1,680-tensor SDXL UNet (0-ULP determinism + golden FNV-64 + K/V cache + Exact 2D-DFT FreeU + Middle-Block Decoder-Only PAG)
{ printf 'target %s\nom2\n' "$TARGET"; grep -hv '^om2$' apps/omega-diffusion/src/hot_bufs.om apps/omega-diffusion/src/safetensors.om apps/omega-diffusion/src/vae_math.om apps/omega-diffusion/src/bpe.om apps/omega-diffusion/src/clip.om apps/omega-diffusion/src/clip_simd_${ARCH}.om apps/omega-diffusion/src/unet.om apps/omega-diffusion/src/unet_simd_${ARCH}.om apps/omega-diffusion/tests/test_m3_unet.om; } > build/omega-diffusion/test_m3_unet.om
"$OMC" --out build/omega-diffusion/test_m3_unet < build/omega-diffusion/test_m3_unet.om && chmod 755 build/omega-diffusion/test_m3_unet
./build/omega-diffusion/test_m3_unet

# M3c Unit gate (11 checks: Discrete, Trailing, AYS, DPM++ 2M, Catmull-Rom Bicubic, Coherence Scout, oMGa CRC/Adler/FNV + tamper) + full E2E
{ printf 'target %s\nom2\n' "$TARGET"; grep -hv '^om2$' apps/omega-diffusion/src/hot_bufs.om apps/omega-diffusion/src/png.om apps/omega-diffusion/src/safetensors.om apps/omega-diffusion/src/vae_math.om apps/omega-diffusion/src/bpe.om apps/omega-diffusion/src/clip.om apps/omega-diffusion/src/clip_simd_${ARCH}.om apps/omega-diffusion/src/unet.om apps/omega-diffusion/src/unet_simd_${ARCH}.om apps/omega-diffusion/src/vae.om apps/omega-diffusion/src/vae_simd_${ARCH}.om apps/omega-diffusion/src/sampler.om apps/omega-diffusion/tests/test_m3_e2e.om; } > build/omega-diffusion/test_m3_e2e.om
"$OMC" --out build/omega-diffusion/test_m3_e2e < build/omega-diffusion/test_m3_e2e.om && chmod 755 build/omega-diffusion/test_m3_e2e
./build/omega-diffusion/test_m3_e2e unit

# Drop-in sigmapulsar worker + standalone cryptographic PNG verifier (337 KB a64linux / 638 KB x86linux static ELF64 on Omega 1.7.1)
{ printf 'target %s\nom2\n' "$TARGET"; grep -hv '^om2$' apps/omega-diffusion/src/hot_bufs.om apps/omega-diffusion/src/png.om apps/omega-diffusion/src/safetensors.om apps/omega-diffusion/src/vae_math.om apps/omega-diffusion/src/bpe.om apps/omega-diffusion/src/clip.om apps/omega-diffusion/src/clip_simd_${ARCH}.om apps/omega-diffusion/src/unet.om apps/omega-diffusion/src/unet_simd_${ARCH}.om apps/omega-diffusion/src/vae.om apps/omega-diffusion/src/vae_simd_${ARCH}.om apps/omega-diffusion/src/sampler.om apps/omega-diffusion/src/worker.om; } > build/omega-diffusion/omega-sd-worker.om
"$OMC" --out build/omega-diffusion/omega-sd-worker < build/omega-diffusion/omega-sd-worker.om && chmod 755 build/omega-diffusion/omega-sd-worker

# Render (modes: omega, omega_pro, omega_scout, omega_hires, omega_freeu, trailing, ays, dpmpp_2m, dpmpp_sde, euler, legacy)
printf 'out.png\t512\t512\t4\t1.0\t42\tomega\t\ta red fox in snow\n' | ./build/omega-diffusion/omega-sd-worker /path/to/sd_xl_turbo_1.0_fp16.safetensors
printf 'out_768.png\t768\t768\t4\t1.0\t42\tomega_hires\t\ta red fox in snow\n' | ./build/omega-diffusion/omega-sd-worker /path/to/sd_xl_turbo_1.0_fp16.safetensors

# Verify cryptographic oMGa PNG provenance receipt (< 5 ms, catches 1-bit pixel or metadata tamper)
./build/omega-diffusion/omega-sd-worker --verify out.png

# M4 native Blackwell GB10 GPU builds (a64linux on DGX Spark, Pure Omega)
COMMON_GPU="gpu/tile/sha256_dyn.om gpu/tile/sm121_addresses.om gpu/nvidia/native/nvrm/context.om gpu/nvidia/native/blackwell/vector.om gpu/nvidia/native/blackwell/launch.om gpu/nvidia/native/blackwell/batch.om om/encoder/bw_enc_sm121.om apps/omega-diffusion/src/safetensors.om apps/omega-diffusion/src/vae_math.om apps/omega-diffusion/gpu/emit_diff_sm121.om apps/omega-diffusion/gpu/runtime_gb10.om"

# Static SM121 SASS audit (host-only, zero GPU touch) & live 16-kernel parity (inside spark-window)
{ printf 'target a64linux\nom2\n'; grep -hv '^om2$' $COMMON_GPU apps/omega-diffusion/gpu/test_gb10_parity.om; } > build/omega-diffusion/test_gb10_parity.om
./seed/out/omc --out build/omega-diffusion/test_gb10_parity < build/omega-diffusion/test_gb10_parity.om && chmod 755 build/omega-diffusion/test_gb10_parity
./build/omega-diffusion/test_gb10_parity --audit

# Drop-in native GB10 worker (365 KB static ELF64; same 9-column TSV protocol & --verify CLI)
{ printf 'target a64linux\nom2\n'; grep -hv '^om2$' $COMMON_GPU apps/omega-diffusion/src/bpe.om apps/omega-diffusion/src/png.om apps/omega-diffusion/gpu/vae_gb10.om apps/omega-diffusion/gpu/clip_gb10.om apps/omega-diffusion/gpu/adapter_gb10.om apps/omega-diffusion/gpu/unet_gb10.om apps/omega-diffusion/src/sampler.om apps/omega-diffusion/src/worker.om; } > build/omega-diffusion/omega-sd-worker-gb10.om
./seed/out/omc --out build/omega-diffusion/omega-sd-worker-gb10 < build/omega-diffusion/omega-sd-worker-gb10.om && chmod 755 build/omega-diffusion/omega-sd-worker-gb10
```

## Layout

| File | Role |
|---|---|
| `src/hot_bufs.om` | Top-5 multiple-of-65536 compute arrays (`un_x`, `un_w`, `un_f16_lut`, `un_io`, `un_y`) declared first so `omc` pins all 5 base addresses into AArch64 `X18..X22` (`a_rmax = 20`) and shares lazy BSS sequentially across CLIP, UNet, and VAE (up to `1024x1024` with zero extra RSS at `512x512`) |
| `src/png.om` | Zero-allocation RGB PNG writer + `oMGa` ancillary provenance chunk emitter (IEEE CRC-32, RFC 1950 Adler-32, stored DEFLATE) + standalone streaming cryptographic verifier `png_verify_omga` |
| `src/safetensors.om` | Dynamic safetensors header parser, `32,768`-slot `O(1)` FNV-1a tensor index, and `st_pread_tensor` direct positional reads |
| `src/vae_math.om` | Exact IEEE-754 `vm_f16_to_f32`, `vm_exp_f32`, `vm_silu`, fused `vm_group_norm_silu`, `vm_conv2d_3x3_s1_p1`, `vm_upsample_nearest_2x` |
| `src/bpe.om` | Pure-OM-2 OpenAI CLIP byte-level BPE tokenizer (`clip_bpe.bin` binary merge table) |
| `src/clip.om` + `src/clip_simd_{a64,x86}.om` | 586-tensor CLIP-L + OpenCLIP-G + SDXL `adm[2816]` with optional high-res `cl_orig_h`/`cl_orig_w` micro-conditioning, stateless `pread`, sequential F16 LUT unpack, packed-4 2x NEON `vfma` / SSE2 `vadd+vmul` `dot4x8`, and dynamic pipe queue |
| `src/unet.om` + `src/unet_simd_{a64,x86}.om` | 1,680-tensor F16 SDXL UNet (`128..1024` ready): stateless `pread`, shared-pipe dynamic queue (`W=19`), packed-4 2x NEON/SSE2 `dot4x8`, fused `attn1` QKV, 64-bit-hashed cross-resolution K/V cache, zero-copy `AB_SWAP`, 3-row streaming `UN_OP_DOWNSAMPLE`, Exact 9-mode 2D-DFT FreeU (`output_blocks.0..5`), and Middle-Block Decoder-Only Re-entry PAG (`un_shm_mid`) |
| `src/vae.om` + `src/vae_simd_{a64,x86}.om` | 140-tensor F16 SDXL VAE decoder (`128..1024` ready): persistent `MAP_SHARED` pool + dynamic queue (`W=19`), packed-4 Winograd `F(2x2, 3x3)` + 2x NEON/SSE2 `dot4x8`, 4-key `mid_attn`, bulk `f64` GroupNorm+SiLU, row-by-row RGB pull with exact `+0.5` rounding |
| `src/sampler.om` | Discrete, SDXL-Turbo Trailing `[999,749,499,249]`, and NVIDIA AYS schedules; Euler, Euler-A, 2nd-order DPM++ 2M, and DPM++ 2M SDE; CFG `> 1.0`; Step-0 K/V-Cached Latent Coherence Scout; separable 4-tap Catmull-Rom bicubic latent upscaler + 2-stage hi-res refiner; `oMGa` receipt builder |
| `src/worker.om` | Drop-in `sigmapulsar` 9-column TSV worker (`337 KB` `a64linux` / `638 KB` `x86linux` static ELF64 on Omega 1.7.1, `128..1024`, portable `clip_bpe.bin` lookup, preset router, and `--verify <file.png>` cryptographic audit CLI) |
| `tests/test_m1.om` | 7-group M1 unit suite (CRC-32, Adler-32, FP16 bits, GroupNorm+SiLU, Conv2d+Upsample, PNG, SDXL Turbo index) |
| `tests/test_m2_vae.om` | M2 SDXL VAE `64x64` `0-ULP` determinism + dual golden FNV-64 digests (`a64` NEON `vfma`: `13727809437606742350`, `x86` SSE2: `11889213589955149152`) + `512x512` bench |
| `tests/test_m3_clip.om` | M3a BPE + CLIP-L + OpenCLIP-G + ADM `0-ULP` determinism + dual golden FNV-64 digests (`a64`: `7662068684247218372`/`10779259589573983809`, `x86`: `13253439374490348146`/`7352485223369140994`) |
| `tests/test_m3_unet.om` | M3b 1,680-tensor SDXL UNet `16x16` `0-ULP` determinism + dual golden FNV-64 (`a64`: `9241678956156104098`, `x86`: `7031783440588855149`) + K/V cache hit/invalidation + Exact 2D-DFT FreeU `0-ULP` + Middle-Block Decoder-Only PAG `0-ULP` |
| `tests/test_m3_e2e.om` | M3c 11-check unit gate (Discrete, Trailing, AYS, DPM++ 2M, Catmull-Rom Bicubic, Scale-Invariant Coherence Scout, `oMGa` CRC/Adler/FNV + tamper rejection) + full `512x512` `omega` E2E render & verify |
| `gpu/emit_diff_sm121.om` | 16 hand-emitted Blackwell SM121 SASS kernels via `om/encoder/bw_enc_sm121.om` (`bf16_gemm_hmma` `HMMA.16816.F32.BF16`, `cast_f32_to_bf16`, `im2col_3x3_bf16`, coalesced multi-SM Chan-variance GroupNorm `gn_part`/`gn_merge`/`gn_apply`, `layernorm_f32`, `geglu_f32`, causal/cross `attn_hd64_f32`, VAE `attn_hd512_f32`, `clip_act_f32` QuickGELU/GELU, `emb_add`, `res_add`, `concat`, `upsample2x`, `silu`) |
| `gpu/runtime_gb10.om` | Direct NVRM runtime (`4 GiB` workspace + `7.5 GiB` weight arena), static `sm121_addresses.om` auditor (`dfAuditKernels`), fail-closed host VA bounds guard (`dfVaOk`), auto-flushing `160`-kernel `gbbsubmit` batcher, single-arena SDXL weight loader (`2,399` GPU tensors), and live `16/16` parity suite |
| `gpu/clip_gb10.om` | 586-tensor GB10 Dual CLIP (`11L` CLIP-L + `32L` OpenCLIP-G + `ln_final` + transposed `text_projection` + `cl_adm[2816]`, `22 - 27 ms`, drop-in `cl_*` contract) |
| `gpu/unet_gb10.om` | 1,680-tensor GB10 SDXL UNet (`70` transformer blocks, cached cross-attn K/V, Middle-Block Decoder-Only PAG, `791 - 799 ms` for 4 steps at `512x512`) |
| `gpu/vae_gb10.om` | 140-tensor GB10 SDXL VAE decoder (`793 - 820 ms` at `512x512`, auto-striped `im2col` + `HMMA` 3x3 conv + `hd=512` `mid_attn`) |
| `gpu/adapter_gb10.om` | Drop-in `un_*`/`vae_*` backend adapter allowing `src/sampler.om` and `src/worker.om` to compile unchanged into `omega-sd-worker-gb10` (`362 KB` static ELF64, stderr diagnostic routing) |
| `gpu/test_gb10_{parity,vae,e2e}.om` | Static `--audit` + live `--parity`, `140`-tensor VAE qualification, and `2,406`-tensor full E2E qualification CLIs |

## Verification & Mutation Controls

- **Static audit:** `omega-inspector scan --strict` exits `0` (`CLEAN`) across all **30 `.om` files** (`21` CPU/shared + `9` GB10 GPU; `0` `zeon_retry_trap`, `0` `unbounded_while`, `0` `nested_new`, `0` `long_ident`, `0` `call_cycles`).
- **Dual-arch `x86linux` + `a64linux` parity (Omega 1.7.1):** All 2,515 SDXL Turbo weights verified `0-ULP` bit-for-bit identical between `x86linux` (`qemu-x86_64`) and `a64linux` SSE2 (`clip_simd_x86`, `unet_simd_x86`, `vae_simd_x86`), and `cos_sim=1.0000000000` vs `a64linux` NEON `vfma` (`CLIP ctx max_abs=4.91e-5`, `CLIP adm max_abs=4.89e-6`, `UNet max_abs=2.56e-6`, `VAE max_abs=1.35e-5`, `0` NaN/Inf); `x86linux` `test_m1` `7/7`, `test_m3_e2e unit` `11/11`, `omega-sd-worker READY`, and `--verify` `VERIFY PASS` under `qemu-x86_64`.
- **Mutation self-checks (30/30 killed across M1-M4 + Pass 4 + Quality/Omega Exclusives + Dual-Arch SSE2 + Blackwell GB10 + Ultra-HD `omega_ultra`):**
  - M1-M3 + Pass 4 (`14/14`): M2 VAE (`3/3`), M3 CLIP/UNet/sampler (`6/6`), and Pass 4 hot paths (`5/5`).
  - Quality & Omega Exclusives (`7/7`): `Q1` Trailing schedule off-by-one (`test_m3_e2e unit rc=13`), `Q2` DPM++ 2M dropped 2nd-order `c2` term (`rc=21`), `Q3` Catmull-Rom bicubic `w_0` sign bug (`rc=22`, also caught and fixed a real sign bug during test bring-up), `Q4` Coherence Scout inverted burnout sign (`rc=25`, exposed scale-sensitivity and drove upgrading salience to scale-invariant `cm/(cm+bm+0.15)`), `Q5` `png_verify_omga` skipped `rgb_fnv` equality check (`rc=29`), `Q6` Decoder-Only PAG skipped identity `O = V` bypass (`test_m3_unet rc=23`), and `Q7` Exact 2D-DFT FreeU disabled silently (`test_m3_unet rc=19`).
  - Dual-arch SSE2 (`3/3`): `X1` `clip_simd_x86` lane index shift (`test_m3_clip rc=10`), `X2` `unet_simd_x86` `vadd` accumulator drop (`test_m3_unet rc=15`), `X3` `vae_simd_x86` `vext` lane swap (`test_m2_vae rc=8`).
  - Blackwell GB10 M4 + Ultra-HD (`6/6`): `G1` dropped `dW0` wait before address-register `R16` reuse in `k15` (`test_gb10_parity --audit` `kernel[15] taCheck=1`, `rc=1`, zero GPU touch), `G2` injected out-of-bounds VA `0x0000deadbeef0000` into `dfParityK0Gemm` (`FAIL_HOST_VA_GUARD kid=0`, `rc=11`, zero GPU launch, `XID_DELTA=0`), `G3` dropped bias add in `k0` `bf16_gemm_hmma` (`parity[0] max_abs_err=0.500000 FAIL`, `rc=11`, `XID_DELTA=0`), `G4` broke causal mask in `k6` `attn_hd64_f32` (`parity[14] max_abs_err=1.586106 FAIL`, `rc=11`, `XID_DELTA=0`), `U1` skipped `sm_neg_ready` restore branch in `sm_cfg_zero_uncond` (`test_m3_e2e unit rc=34`), and `U2` broke `omega_ultra` `DPM++ 2M` switch for `cfg > 1.0` (`test_m3_e2e unit rc=33`).
- **Host & hardware scope:** `host_cpu_spark_a64=HOST_VERIFIED` (`PASS`), `emulated_x86linux_qemu=EMULATOR_VERIFIED` (`PASS`, `0-ULP` across all 2,515 tensors; native x86-64 host timing `NOT_RUN`), `physical_gb10_gpu=FULL_WORKLOAD_GPU_PASS` (`workload_kind=sdxl-turbo-transformer-decode`, `layers=2406`, `payload_bytes=6671227648`, `XID_DELTA=0`, NVIDIA open kernel modules `580.173.02` + signed GSP firmware).

## Milestones

- **M1 (DONE):** Pure-OM-2 PNG, dynamic safetensors index (`2,515` tensors in `1-2 ms`), fused math, worker scaffold, `7/7` tests.
- **M2 (DONE):** 140-tensor F16 SDXL VAE decoder (`6.39 - 6.47 s` at `512x512`, `cos_sim=1.00000012`, `0-ULP` `W=1 == W=16`, golden FNV-64 verified).
- **M3 + Speed Passes 1-4 (DONE):** Complete end-to-end SDXL Turbo CPU engine (`295 KB` -> `334 KB` static ELF64, `454 - 474 MB` Max RSS) beating `stable-diffusion.cpp` both cold (`41.37 s`) and warm (`37.91 s`).
- **Quality & Omega-Exclusive Pass (DONE):** Eliminated 4-step image artifacts (`trailing [999,749,499,249]`, `orig_res=1024`, `+0.5` VAE rounding) and shipped 5 Omega-exclusive capabilities: Middle-Block Decoder-Only Re-entry PAG (`omega_pro`, `39.26 s`), Step-0 K/V-Cached 3-Seed Coherence Scout (`omega_scout`, `50.25 s`), 2-Stage Cross-Resolution K/V-Cached Catmull-Rom `768x768`/`1024x1024` Hi-Res Refiner (`omega_hires`, `80.64 - 86.88 s`, `984 MB` RSS), Exact 9-mode 2D-DFT FreeU (`omega_freeu`), and self-verifying `oMGa` PNG receipts (`--verify`, `< 5 ms`, catches 1-bit pixel/metadata tamper), `15/15` `omega-inspector` exit `0`, `21/21` mutants killed.
- **Dual-Arch `x86linux` + `a64linux` SIMD Split on Omega 1.7.1 (DONE):** Split all 25 `vfma` leaf SIMD kernels into target-specific NEON (`*_simd_a64.om`) and SSE2 (`*_simd_x86.om`) files (`337 KB` `a64linux` / `638 KB` `x86linux` static ELF64), replaced hardcoded BPE fallback with portable `<model_dir>/clip_bpe.bin` lookup, verified `0-ULP` cross-architecture parity across all 2,515 SDXL Turbo weights (`cos_sim=1.0000000000` vs NEON `vfma`), `21/21` `omega-inspector --strict CLEAN`, and `3/3` SSE2 Rule 24 mutants killed (`24/24` cumulative).
- **M4 Native Blackwell GB10 GPU Engine (DONE):** Hand-emitted 16 SM121 SASS kernels (`HMMA.16816.F32.BF16` Tensor Cores, `F2FP.BF16.F32.PACK_AB`, coalesced multi-SM Chan-variance GroupNorm, causal/cross `hd=64` & `hd=512` online-softmax attention, QuickGELU/GELU) executing all **2,406 SDXL Turbo tensors** (`586` Dual CLIP + `1,680` UNet + `140` VAE) directly over NVRM (`580.173.02`) in a `365 KB` static ELF64 drop-in worker (`1.62 s` `512x512` `omega`, `1.76 s` `omega_pro`, `4.17 s` `768x768` `omega_hires`, seamless untiled `1536x1024` `omega_ultra`, `cos_sim >= 0.999947` across all 3 networks, `30/30` `omega-inspector --strict CLEAN`, `6/6` GB10 + Ultra-HD Rule 24 mutants killed = `30/30` cumulative, `FULL_WORKLOAD_GPU_PASS`, `workload_kind=sdxl-ultra-hd-transformer-decode`, `layers=2406`, `payload_bytes=6671227648`, `XID_DELTA=0`). Next: Vulkan SPIR-V portability + FLUX.3 Image Klein DiT.
