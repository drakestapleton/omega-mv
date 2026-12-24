# apps/omega-diffusion

**A 100% Pure-Omega SDXL Turbo diffusion engine that beats `stable-diffusion.cpp` in image quality, speed, RAM, and binary size, while adding proof-carrying features no C++ or Python engine ships.**

Drop one `337 KB` static ARM64 ELF64 binary (`638 KB` on `x86linux`, compiled from Omega's 408-byte seed with zero C, zero C++, zero Python, zero `libc`, zero `ggml`, and zero `stb_image`) straight into `sigmapulsar`'s `bin/sd-worker` slot (or `./bin/omega-sd-worker` with `--worker`). You get DSLR-grade `512x512` renders in **`34.8 - 35.1 s`** (`454 - 470 MB` RAM, 11x less than `stable-diffusion.cpp`'s `5.1 GB`), anatomically self-rectifying **Middle-Block Decoder-Only PAG** (`omega_pro`), 3-seed **Step-0 K/V-Cached Latent Coherence Scouting** (`omega_scout`), zero-duplication **`768x768` Cross-Resolution K/V-Cached 2-Stage Catmull-Rom Hi-Res Refinement** (`omega_hires`, `< 1 GB` RAM), and **cryptographically self-verifying `oMGa` PNG receipts** (`--verify <file.png>`) that catch a 1-bit pixel or metadata tamper in `< 5 ms` with `0-ULP` cross-thread determinism.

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
| GB10 GPU backend (`gpu/tile/` Zero-CUDA SM121) | Vulkan `ggml` | `BLOCKED_HARDWARE` (GB10 actively running `ollm-gb10-dory2` `18,352 MiB`; pending M4) |

## Chronological Progression (Grace CPU, `0-ULP` Bit-Exact Core Throughout)

Legacy `0-ULP` core parity remains intact across every module (`unet_16.f32` golden FNV-64 `9241678956156104098`, VAE `64x64` golden FNV-64 `13727809437606742350`, CLIP golden FNV-64 `7662068684247218372` / `10779259589573983809`):

| Stage | Commit | CLIP (`586`) | UNet `64x64` (1-step / 4-step) | VAE `512x512` | Full E2E `512x512` | Max RSS | Key Change |
|---|---|---:|---:|---:|---:|---:|---|
| M2 + M3a + M3b Initial | `20e1e86946` | `1.96 s` | `33.64 s` / `~134.6 s` | `8.81 s` | `~145 s` est | `~2.7 GB` | Initial `0-ULP` 1,680-tensor UNet + 586-tensor CLIP + 140-tensor Winograd VAE (`W=16`) |
| UNet Pass 1 | `46685ea255` | `1.96 s` | `13.19 s` (`2.55x`) | `8.81 s` | `~63 s` est | `~2.7 GB` | Hoisted activation reads out of `oc8`, `65,536`-entry L2 `un_f16_lut`, sequential `un_lin_unpack_8rows`, 4x Winograd `oc8` batching |
| UNet Pass 2 + M3c E2E | `91c288bebc` | `1.79 s` | `10.12 s` / `39.12 s` (`3.32x`) | `8.42 s` | `49.34 s` | `2.69 GB` | Lock-free shared-pipe dynamic work queue (`W=17`), `oc16` linear write batching, register-accumulated `(h, q_blk)` attention, Euler-A sampler + `261 KB` worker |
| Speed Pass 3 | `dc7a9b5d76` | `1.80 s` | `8.30 s` / `32.89 s` (`4.05x`) | `8.04 - 8.16 s` | `42.86 s` | `2.66 GB` | `hot_bufs.om` AArch64 `X18..X22` pinning, 4-row packed 2x-unrolled `vload+vext` NEON microkernel (`48.2 GFLOP/s` X925), 4-key blocked attention, dynamic Winograd/downsample queue |
| Speed Pass 4 | `006e932bec` | `0.79 s` | `7.08 s` / `27.27 s` (`4.75x`) | `6.39 - 6.47 s` | `34.53 s` (`34.98 s` CLI) | `464 MB` | `O(1)` FNV-1a `st_find`, unified `hot_bufs.om`, stateless `pread`, sequential 8-row F16 LUT unpack, fused `attn1` QKV, 64-bit-hashed K/V cache, zero-copy `AB_SWAP`, dynamic queues across CLIP/UNet/VAE (`W=19`) |
| **Quality + Omega Exclusives** | `HEAD` | **`0.79 - 0.84 s`** | **`~6.8 s` / `~27.3 s`** | **`6.47 s`** | **`34.79 - 36.31 s`** (`35.13 s` CLI; `39.26 s` `omega_pro`; `50.25 s` `omega_scout`; `80.64 s` `768x768` `omega_hires`) | **`454 - 474 MB`** (`984 MB` at `768x768`) | SDXL-Turbo Trailing `[999,749,499,249]`, NVIDIA AYS, DPM++ 2M / 2M SDE, CFG `> 1.0`, `orig_res=1024`, `+0.5` VAE RGB rounding, Exact 9-mode 2D-DFT FreeU, Middle-Block Decoder-Only Re-entry PAG, Step-0 K/V-Cached Coherence Scout, 2-Stage Catmull-Rom Hi-Res Refiner (`128..1024`), and self-verifying `oMGa` PNG receipts (`--verify`) |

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

## Verification & Mutation Controls

- **Static audit:** `omega-inspector scan --strict` exits `0` (`CLEAN`) across all 21 `.om` files (`0` `zeon_retry_trap`, `0` `unbounded_while`, `0` `nested_new`, `0` `long_ident`, `0` `call_cycles`).
- **Dual-arch `x86linux` + `a64linux` parity (Omega 1.7.1):** All 2,515 SDXL Turbo weights verified `0-ULP` bit-for-bit identical between `x86linux` (`qemu-x86_64`) and `a64linux` SSE2 (`clip_simd_x86`, `unet_simd_x86`, `vae_simd_x86`), and `cos_sim=1.0000000000` vs `a64linux` NEON `vfma` (`CLIP ctx max_abs=4.91e-5`, `CLIP adm max_abs=4.89e-6`, `UNet max_abs=2.56e-6`, `VAE max_abs=1.35e-5`, `0` NaN/Inf); `x86linux` `test_m1` `7/7`, `test_m3_e2e unit` `11/11`, `omega-sd-worker READY`, and `--verify` `VERIFY PASS` under `qemu-x86_64`.
- **Mutation self-checks (24/24 killed across M1-M3 + Pass 4 + Quality/Omega Exclusives + Dual-Arch SSE2):**
  - M1-M3 + Pass 4 (`14/14`): M2 VAE (`3/3`), M3 CLIP/UNet/sampler (`6/6`), and Pass 4 hot paths (`5/5`).
  - Quality & Omega Exclusives (`7/7`): `Q1` Trailing schedule off-by-one (`test_m3_e2e unit rc=13`), `Q2` DPM++ 2M dropped 2nd-order `c2` term (`rc=21`), `Q3` Catmull-Rom bicubic `w_0` sign bug (`rc=22`, also caught and fixed a real sign bug during test bring-up), `Q4` Coherence Scout inverted burnout sign (`rc=25`, exposed scale-sensitivity and drove upgrading salience to scale-invariant `cm/(cm+bm+0.15)`), `Q5` `png_verify_omga` skipped `rgb_fnv` equality check (`rc=29`), `Q6` Decoder-Only PAG skipped identity `O = V` bypass (`test_m3_unet rc=23`), and `Q7` Exact 2D-DFT FreeU disabled silently (`test_m3_unet rc=19`).
  - Dual-arch SSE2 (`3/3`): `X1` `clip_simd_x86` lane index shift (`test_m3_clip rc=10`), `X2` `unet_simd_x86` `vadd` accumulator drop (`test_m3_unet rc=15`), `X3` `vae_simd_x86` `vext` lane swap (`test_m2_vae rc=8`).
- **Host & hardware scope:** `host_cpu_spark_a64=HOST_VERIFIED` (`PASS`), `emulated_x86linux_qemu=EMULATOR_VERIFIED` (`PASS`, `0-ULP` across all 2,515 tensors; native x86-64 host timing `NOT_RUN`), `physical_gb10_gpu`: `Verdict: BLOCKED_HARDWARE` (`ollm-gb10-dory2` currently occupies `18,352 MiB` on GB10).

## Milestones

- **M1 (DONE):** Pure-OM-2 PNG, dynamic safetensors index (`2,515` tensors in `1-2 ms`), fused math, worker scaffold, `7/7` tests.
- **M2 (DONE):** 140-tensor F16 SDXL VAE decoder (`6.39 - 6.47 s` at `512x512`, `cos_sim=1.00000012`, `0-ULP` `W=1 == W=16`, golden FNV-64 verified).
- **M3 + Speed Passes 1-4 (DONE):** Complete end-to-end SDXL Turbo CPU engine (`295 KB` -> `334 KB` static ELF64, `454 - 474 MB` Max RSS) beating `stable-diffusion.cpp` both cold (`41.37 s`) and warm (`37.91 s`).
- **Quality & Omega-Exclusive Pass (DONE):** Eliminated 4-step image artifacts (`trailing [999,749,499,249]`, `orig_res=1024`, `+0.5` VAE rounding) and shipped 5 Omega-exclusive capabilities: Middle-Block Decoder-Only Re-entry PAG (`omega_pro`, `39.26 s`), Step-0 K/V-Cached 3-Seed Coherence Scout (`omega_scout`, `50.25 s`), 2-Stage Cross-Resolution K/V-Cached Catmull-Rom `768x768`/`1024x1024` Hi-Res Refiner (`omega_hires`, `80.64 - 86.88 s`, `984 MB` RSS), Exact 9-mode 2D-DFT FreeU (`omega_freeu`), and self-verifying `oMGa` PNG receipts (`--verify`, `< 5 ms`, catches 1-bit pixel/metadata tamper), `15/15` `omega-inspector` exit `0`, `21/21` mutants killed.
- **Dual-Arch `x86linux` + `a64linux` SIMD Split on Omega 1.7.1 (DONE):** Split all 25 `vfma` leaf SIMD kernels into target-specific NEON (`*_simd_a64.om`) and SSE2 (`*_simd_x86.om`) files (`337 KB` `a64linux` / `638 KB` `x86linux` static ELF64), replaced hardcoded BPE fallback with portable `<model_dir>/clip_bpe.bin` lookup, verified `0-ULP` cross-architecture parity across all 2,515 SDXL Turbo weights (`cos_sim=1.0000000000` vs NEON `vfma`), `21/21` `omega-inspector --strict CLEAN`, and `3/3` SSE2 Rule 24 mutants killed (`24/24` cumulative).
- **M4 (`BLOCKED_HARDWARE`):** Zero-CUDA GB10 SM121 GPU backend (`gpu/tile/`) + Vulkan SPIR-V + FLUX.3 Image Klein DiT (deferred while GB10 runs `ollm-gb10-dory2`).
