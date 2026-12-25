<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# apps/omega-diffusion

![61.67-second 60 fps 1280x704 10-chapter Christmas Eve film of Santa Claus eating warm chocolate chip cookies and drinking cold milk between a roaring stone fireplace and glowing Christmas tree, rendered natively on NVIDIA Blackwell GB10 by our Pure-Omega omega-av-worker-gb10 binary.](img/av-santa-10ch-montage-1280x704.jpg)

**What this unlocks:** A single, self-contained Pure Seeded Omega **Image, HyperLoRA, 48 kHz Sound, and 60 fps Cinema Video** engine compiled straight from Omega's 408-byte seed into tiny static executables with full control over every pixel bitplane, every low-rank adapter weight, and every 48 kHz audio sample. Run `./apps/omega-diffusion/build-standalone.sh` with `omc` and you build the entire suite in one command:
- **Cinema Video & 48 kHz Sound (`omega-av-worker-gb10`, `~706 KB`, + `omega-omav-tool`, `~205 KB`):** Runs LTX-2.3 22B FP8 + Gemma-3-12B FP8 directly on owned NVIDIA Blackwell GB10 silicon to produce minute-long `60 fps` cinema films with lip-synced speech and crackling foley, `1536x896` tiled-VAE video-only flights, and standalone 48 kHz stereo soundscapes, sealed in our lossless, bit-tunable **`OMAV01` (`.omav`)** container alongside `.mp4`/`.wav` and cryptographic `oMGa` receipts.
- **Ultra-HD Still Photography & HyperLoRA (`omega-sd-worker-gb10`, `~537 KB`, + `omega-sd-worker` CPU, `~482 KB`):** Renders `512x512` SDXL Turbo images in **`1.62 s`** (`768x768` in `4.17 s`, GPU-baked rank-32 LoRA at **`1.67 s`** `1.00x` merged speed, single-pass dual-LoRA split-canvas in `2.14 - 2.45 s`, seamless untiled `1536x1024` / `1024x1536` Ultra-HD via `omega_ultra`) directly on Blackwell GB10, and beats `stable-diffusion.cpp` on Grace CPU (`34.8 s`, `454 MB` RAM).

## Live Blackwell GB10 Audio-Video Cinema & 48 kHz Sound Gallery (`oMGa` + `OMAV01` Verified)

Every video frame, spoken line, and 48 kHz stereo audio sample below was synthesized directly on owned DGX Spark NVIDIA Blackwell GB10 (`SM121`, 48 SMs, 128 GB unified LPDDR5x, Linux open kernel modules `580.173.02` + signed GSP firmware) by our Pure-Omega static binary `omega-av-worker-gb10` executing Gemma-3-12B FP8 (`48` layers + `FeatureExtractorV2` + dual `8`-layer Connectors), LTX-2.3 22B Dual-Stream AV DiT (`48` blocks, `20,391 MiB` resident across dual `12 GiB` GPU weight slabs, accelerated by hand-emitted `k16 v2` `Bq=64, Bkv=32` 4-warp register-resident BF16 `HMMA.16816` FlashAttention-2), single-residence `x2` Spatial `LatentUpsampler` (`950 MB`), Causal Overlap-Blended Tiled 3D Video VAE (`tile_lat=7`), Audio VAE, and Full-FP32-Activation 48 kHz Stereo BigVGAN v2 AMP1 SnakeBeta + BWE Vocoder (`FULL_WORKLOAD_GPU_PASS`, `workload_kind=ltx23-av-22b-cinema-decode`, `layers=10935`, `payload_bytes=21381529600`, `XID_DELTA=0`).

### Hero Spotlight: 61.67-Second @ 60 FPS Cinema Film (`1280x704` HD+, 3,700 Frames, 10 Directed Chapters)

![6-frame highlight strip from our 61.67-second 60 fps 1280x704 Christmas Eve film: Santa Claus lifting a warm cookie, crisp first bite, macro melted dark chocolate break, tall glass of cold milk, straightening a glowing tree bauble, and Grand Finale Ho Ho Ho toast.](img/av-santa-60s-60fps-1280x704.jpg)

Ten consecutive 2-stage Cinema chapters (`640x352 -> 1280x704`, `185` native frames @ `30 fps` = `6.17 s` each via persistent single-load `--manifest`), lifted per chapter to `60 fps` (`370` frames/ch) by Pure-OM-2 C-infinity 3-hypothesis bidirectional optical flow (`omega-omav-tool upfps 60` with flame temporal-envelope overshoot guard) and assembled via `omega-omav-tool concat --xfade-ms 50` into one seamless `61.67 s` (`3,700` frames @ `60/1 fps`, `2,960,000` stereo 48 kHz samples = exact `800` samples/frame / `0.000 ms` drift) lossless `OMAV01` master (`5.9 GiB`, `stream_merkle_root=6e662184e3de5a2e63a891016a605f48bf98f3d2dab19e2636daaa5bf13785bc`, streaming `verify` PASS) and crisp `-crf 17` 60 fps `.mp4` (`30 MiB`, `aac 256k`, `ffmpeg -err_detect +crccheck+explode` 0 errors). Audio spans booming baritone dialogue (`"Ho, ho, ho! Merry Christmas!"` in Ch01 and Ch10, `"Mmm, still warm from the oven!"` in Ch06), crisp cookie crunch, brass pocket-watch click, sleigh bells, and continuous crackling oak fireplace (`rms=0.0526 / -25.58 dBFS`, `peak=0.7421`, `baritone 85-350 Hz 55.39%`, `formants 350-3500 Hz 37.43%`, `foley BWE 4-16 kHz 4.24%`). Receipts (`XID_DELTA=0`): `2026-12-24-omega-av-santa-ch01-1280x704.json` (`1,247.17 s`), `2026-12-24-omega-av-santa-b1-ch02-04-1280x704.json` (`3,799.94 s`), `2026-12-25-omega-av-santa-b2-ch05-07-1280x704.json` (`3,767.26 s`), and `2026-12-25-omega-av-santa-b3-ch08-10-1280x704.json` (`3,882.02 s`).

### Flagship Non-Slop Cinema, Video-Only 1.5K & Slow-Mo SFX Gallery (6-Frame Horizontal Filmstrips)

| Showcase Clip & Mode | 6-Frame Motion Filmstrip | Measured Metrics & Cryptographic Receipts (`XID_DELTA=0`) |
|---|---|---|
| **Clip 1: Golden Retriever Surf**<br>`--mode cinema` (`1024x576`, `97f @ 24fps`, `4.04 s`) | ![6-frame motion strip of a wet golden retriever sprinting full-stride through late-afternoon breaking ocean surf with backlit spray sheets.](img/av-retriever-1024x576.jpg) | Wall `473.41 s`, `motion_mean=3.533`, `cadence=1.012`, `f0->f96=22.75`, 48 kHz `rms=0.0515`, `OMAV01` `7bbd47ce...` PASS, `oMGa` PASS, receipt `2026-12-24-omega-av-clip1-retriever-1024x576.json` |
| **Clip 2: Rainy Tokyo Night Alley**<br>`--mode cinema` (`1024x576`, `97f @ 24fps`, `4.04 s`) | ![6-frame motion strip of a dolly shot down a rain-slicked Tokyo night alley past a steaming ramen stall and umbrella pedestrians as a streetcar crosses.](img/av-tokyo-1024x576.jpg) | Wall `478.24 s`, `motion_mean=8.996`, `cadence=0.999`, `f0->f96=49.50`, 48 kHz `rms=0.0433` (`4-16 kHz 28.2%`), `OMAV01` `81390e9c...` PASS, `oMGa` PASS, receipt `2026-12-24-omega-av-clip2-tokyo-1024x576.json` |
| **Clip 3: Flaming Wok Toss**<br>`--mode cinema` (`1024x576`, `97f @ 24fps`, `4.04 s`) | ![6-frame motion strip of a chef tossing vegetables in a carbon-steel wok over a blue burner with a roaring orange fireball blooming and subsiding.](img/av-wok-1024x576.jpg) | Wall `462.52 s`, `motion_mean=14.242` (`max=32.18`), `cadence=1.033`, `f0->f96=40.07`, 48 kHz `rms=0.0722` (`peak=0.9425`, `4-16 kHz 21.8%`), `OMAV01` `62923376...` PASS, `oMGa` PASS, receipt `2026-12-24-omega-av-clip3-wok-1024x576.json` |
| **Clip 4: Norwegian Fjord Flight (Video-Only 1.5K)**<br>`--mode video-cinema` (`1536x896`, `73f @ 24fps`, `3.04 s`) | ![6-frame motion strip of a 1536x896 aerial drone flight banking around a sunlit pine headland over a Norwegian fjord with snow peaks and boat wake.](img/av-fjord-1536x896.jpg) | Wall `1,012.59 s`, live causal tiled temporal VAE (`tile_lat=7`, seamless), `has_audio_stream=false`, `motion_mean=10.636`, `cadence=0.978`, `OMAV01` `c16f5c89...` PASS, `oMGa` PASS, receipt `2026-12-24-omega-av-clip4-fjord-1536x896-v2.json` |
| **Clip 5: Macro Ruby Strawberry Splash + Live `OMAV01` Bit-Tuning**<br>`--mode cinema` (`1024x576`, `97f @ 24fps`, `k16` HMMA) | ![6-frame motion strip of a ruby strawberry plunging into a crystal glass of sparkling water with rising carbonation trail and erupting splash crown.](img/av-strawberry-1024x576.jpg) | Wall `405.63 s` (`k16`), `motion_mean=7.407`, `cadence=0.990`, 48 kHz `rms=0.0994`, `OMAV01` `fdef0419...` PASS + live `slowmo-ramp 24 72 200` (`f8c49625...`, exact pixel bitplanes preserved), `tune` R-Q12=4300 (`096dde3e...`), LSB zero (`417371ef...`), `diff 47 48` (`2,688,225` bits), receipt `2026-12-24-omega-av-clip5-strawberry-1024x576-k16.json` |
| **Clip 6: Pure 48 kHz Stereo Soundscape**<br>`--mode audio` (`97f = 4.01 s`, `192,480` stereo samples) | Standalone 48 kHz BigVGAN v2 AMP1 + BWE (`demo_sound_bright.wav`) | Wall `93.35 s`, `rms=0.0460` (`-26.75 dBFS`), `peak=0.3095`, `0-1 kHz 72.45%`, `1-4 kHz 26.75%`, `4-8 kHz 0.76%`, `oMGa` PASS, receipt `2026-12-24-omega-av-audio-showcase.json` |

### Omega-Exclusive Audio-Video Capabilities (`omega-av-worker-gb10` & `omega-omav-tool`)

1. **Native Bit-Tunable Lossless `OMAV01` (`.omav`, `docs/OMAV01.md`):** Automatically emitted beside every `.mp4` (override with `--omav <path>` or skip with `--no-omav`; verified by `--verify <file.omav>`). Every pixel channel bitplane, rational PTS curve, and 48 kHz lossless mid-side delta audio chunk is individually addressable, surgically editable, and cryptographically sealed in a binary SHA-256 Merkle tree.
2. **Multi-Chapter `60 fps` Cinema Pipeline (`--manifest <tsv>` + `omega-omav-tool upfps 60` + `concat --xfade-ms 50`):** Renders multi-chapter films with one persistent 22B DiT load, lifts each chapter to `60 fps` via Pure-OM-2 hierarchical bidirectional optical flow (preserving native frames bit-exact), assembles seamless `60+` second masters with zero-drift equal-power 48 kHz crossfades, and streams directly into `ffmpeg` via `export-raw -` with `< 32 MiB` RAM.
3. **Single-Residence 2-Stage Cinema & Video-Only Modes (`--mode cinema`, `--mode video-cinema`, `--mode av`, `--mode video`, `--mode audio`):** Holds the full `20.4 GB` LTX-2.3 22B DiT across dual `12 GiB` GPU weight slabs, loads the `950 MB` `x2` Spatial `LatentUpsampler` into remaining slab headroom (`avSaveTensorTable`/`avRestoreTensorTable` reclaiming the Upsampler tail cleanly across manifest rows), and decodes up to `1536x1024 x 121f` via automatic causal overlap-blended temporal VAE tiling (`tile_lat=7`).
4. **Unified RoPE & Clean Distilled Defaults (`--av-lock`, `--stg-pro`, `--scout`):** Enforces `ditTmidV == ditTmidPlay == tm / fps` so video 3D RoPE and A-V cross-attention share one physical timeline (`cadence=0.978 - 1.033`), keeps clean distilled defaults (`1.0`, off, `1`), and exposes optional FP32 A-V attention gate scaling, Block-28 Snapshot Re-Entry STG, and Step-0 seed scouting.
5. **Studio 48 kHz Mastering + Lossless FLAC MP4 + Cryptographic `oMGa` Provenance (`--verify`):** Native Pure-OM-2 Audio Mastering (DC offset removal, 5 ms C2 quintic edge fades, `-1 dBFS` soft-knee true-peak limiter, deterministic TPDF dither), native ISO BMFF `.mp4` muxing (H.264 Baseline Full-Range BT.709 `avc1` + RFC 9639 lossless 48 kHz stereo FLAC `fLaC`/`dfLa`, or video-only `na=0`), and FIPS 180-4 SHA-256 `oMGa` / `OMAV01` receipts rejecting 1-bit audio or video tampering.

## Omega HyperLoRA & DoRA Ultra-HD Showcase (Live Blackwell GB10, `oMGa --verify PASS`)

![1536x1024 single-pass 3-LoRA split-canvas portrait of a gray wolf transitioning seamlessly from hand-blown amber crystal glass on the left into hyper-real dark studio wildlife photography on the right, rendered live on NVIDIA Blackwell GB10 with 2,694 active SM121 layers in omega mode.](img/hyperlora-wolf-glass-split-1536x1024.jpg)

Drop any community SDXL LoRA, PEFT DoRA, or LyCORIS adapter onto one immutable `6.67 GB` checkpoint to transform photography into museum glass sculpture, fine-art dissolution, theatrical anime cinema, Kodachrome portraiture, or brooding chiaroscuro film stills. Stack up to 8 simultaneous adapters (`add`, Modified Gram-Schmidt `orth`, `ties`, dimension-invariant RMS `spectral`, or `omega`), blend distinct aesthetics spatially across a single `1536x1024` canvas in one GPU pass with C1 Hermite masks (`k16`), or let **`--lora-exec auto`** (with explicit `auto|dynamic|bake` and inline `<lora-exec:...>` overrides) automatically **bake static full-canvas adapters directly into GPU BF16 weights via Tensor Core `k0` + `k18 lora_bake_bf16`** for `1.00x` merged inference speed (`0` runtime LoRA launches) and **0-ULP bit-exact restoration** straight from the immutable `.safetensors` file on swap or unload. Every `1536x1024` and `1024x1536` HyperLoRA image below was rendered live on DGX Spark NVIDIA Blackwell GB10 (`SM121`, `RealVisXL V5.0 Lightning` `omega_ultra` `CFG=2.2`, `FULL_WORKLOAD_GPU_PASS`, `workload_kind=sdxl-hyperlora-sm121-transformer-decode`, `layers=2406`, `payload_bytes=6671227648`, `gpu_util_mean=62.34% - 68.96%`, `gpu_W_mean=38.74 - 42.92 W`, `nvrm_errors_delta=0`, `XID_DELTA=0`, receipts `2026-12-24-omdiff-gb10-hyperlora-hq-v1.json`, `2026-12-24-omdiff-gb10-hyperlora-hq-v2.json`, `2026-12-24-omdiff-gb10-hyperlora-bake-v3.json`, and `2026-12-24-omdiff-gb10-hyperlora-zero-invariance.json`) with `100%` `oMGa --verify PASS`:

### Same-Seed Base vs HyperLoRA Proof (`1536x1024`, Identical Seed & Base Model, GPU-Baked `k18` at `1.00x` Merged Speed)

| **0-LoRA Base** (`seed=2026`, `RealVisXL V5.0 Lightning`, `omega_ultra`) | **+ `Glass Sculptures XL`** (`seed=2026`, 722 rank-32 layers, **GPU-Baked `k18` `1.51 s`**) |
| :---: | :---: |
| ![1536x1024 0-LoRA base render of a majestic royal stag on wet black volcanic rock under misty golden studio rim light.](img/hyperlora-ab-stag-base-1536x1024.jpg) | ![1536x1024 exact same seed transformed by Glass Sculptures XL into a hand-blown obsidian and molten-amber crystal stag sculpture with gold antlers on a gallery plinth.](img/hyperlora-ab-stag-glass-1536x1024.jpg) |

| **0-LoRA Base** (`seed=777`, `RealVisXL V5.0 Lightning`, `omega_ultra`) | **+ `Detail Tweaker XL` + `Zavy's Dark Atmospheric`** (`seed=777`, **1,972 stacked layers**, **GPU-Baked `k18` `1.93 s`**) |
| :---: | :---: |
| ![1536x1024 0-LoRA base render of a ruined Scottish Gothic abbey perched on sea cliffs above North Sea surf.](img/hyperlora-ab-abbey-base-1536x1024.jpg) | ![1536x1024 exact same seed elevated by Detail Tweaker XL and Zavy's Dark Atmospheric Contrast into a brooding storm-lit Caravaggio cinema vista.](img/hyperlora-ab-abbey-dark-detail-1536x1024.jpg) |

### Community SDXL 1.0 LoRAs (`1536x1024` Cinema & `1024x1536` Editorial, Live Blackwell GB10)

| **`Dissolve Style XL`** (`1536x1024`, 986 rank-32 layers, **GPU-Baked `k18` `1.24 s`**) | **`GlowNeon XL`** (`1536x1024`, 722 rank-64 layers, **GPU-Baked `k18` `1.68 s`**) |
| :---: | :---: |
| ![1536x1024 fine-art profile of a roaring lion dissolving into swirling molten gold embers, volcanic ash, and dark ink smoke.](img/hyperlora-dissolve-lion-1536x1024.jpg) | ![1536x1024 rain-drenched neo-Tokyo armored ronin wielding glowing cyan plasma blades amid golden sparks and neon reflections.](img/hyperlora-glowneon-ronin-1536x1024.jpg) |

| **`SDXL FaeTastic Details` + `Detail Tweaker XL`** (`1536x1024`, **1,972 rank-64/16 layers**, **GPU-Baked `k18` `2.94 s`**) | **`Aesthetic Anime XL`** (`1536x1024`, 722 rank-64 layers, **GPU-Baked `k18` `1.69 s`**) |
| :---: | :---: |
| ![1536x1024 ancient gilded cliffside sanctuary carved behind silver waterfalls and an emerald canyon lagoon at golden hour.](img/hyperlora-faetastic-sanctuary-1536x1024.jpg) | ![1536x1024 theatrical anime film still of a traveler on a sunlit wooden temple terrace overlooking an emerald sea spire and towering cumulus cloud.](img/hyperlora-anime-terrace-1536x1024.jpg) |

| **3-LoRA Orthogonalized Scheduled Fusion** (`1536x1024`, **2,694 dynamic SM121 layers**) | **`Syd Mead Concept Art XL`** (`1536x1024`, 986 rank-32 layers, **GPU-Baked `k18` `1.23 s`**) |
| :---: | :---: |
| ![1536x1024 anamorphic sci-fi film still of an orange-suited explorer on wet black Icelandic volcanic sand facing a colossal basalt monolith.](img/hyperlora-3lora-monolith-1536x1024.jpg) | ![1536x1024 sunlit 1982 retro-futuristic Syd Mead orbital megacity plaza with brushed-ochre monolith towers and aerodynamic hover-cruisers.](img/hyperlora-sydmead-megacity-1536x1024.jpg) |

| **`Steve McCurry Photography XL` + `Detail Tweaker XL`** (`1024x1536`, **1,708 stacked layers**, **GPU-Baked `k18` `1.61 s`**) | **`Glass Sculptures XL`** (`1024x1536`, 722 rank-32 layers, **GPU-Baked `k18` `0.91 s`**) |
| :---: | :---: |
| ![1024x1536 Kodachrome medium-format editorial portrait of a weathered Himalayan eagle hunter in a crimson wool cloak with piercing amber eyes.](img/hyperlora-mccurry-portrait-1024x1536.jpg) | ![1024x1536 hand-blown Murano cobalt and clear crystal snowy owl sculpture in mid-flight casting sapphire caustics onto a black obsidian plinth.](img/hyperlora-glass-owl-1024x1536.jpg) |

### HyperLoRA Execution Modes & Format Coverage (`--lora-exec auto|dynamic|bake`)

| Mode | How It Works on Blackwell GB10 | Best For | Measured GB10 `512x512` (`pixel_art_xl` rank-32, 722 layers) |
|---|---|---|---:|
| **`bake`** | Tensor Core `k0 HMMA` + fused `k18 lora_bake_bf16` merges `W_bf16 = (W + s * B @ A) * (DoRA? m : 1)` directly into touched `dfWtVa` tensors once (`139 - 920 ms`), leaving `lgVaHt` empty (`0` runtime LoRA launches); unbakes via **0-ULP bit-exact** re-stream of only touched tensors from immutable `.safetensors` (`rgb_fnv=13358640758113547469` exact, zero extra VRAM) | Batch rendering or high-rank static `flat` + `full`-canvas LoRAs & DoRAs | **`1.67 s` warm** (`0` LoRA launches, `cos_sim=0.999997` vs dynamic; `920 ms` one-time bake) |
| **`dynamic`** | Keeps `dfWtVa` immutable; runs `(X @ A^T) @ B^T` + fused `k16 lora_spatial_add` / `k17 lora_dora_scale` live per step from lazy `1.5 GiB` LoRA arena | Timestep schedules (`early`/`late`/`bell`/`window`), spatial split-canvas (`left`/`right`/`center`), TIES, rapid single-shot hot-swap | **`1.92 - 2.70 s`** (`7,280 - 9,872` LoRA launches; `124 - 768 ms` sync) |
| **`auto`** (default) | Picks **`bake`** automatically when every active LoRA is `flat` + `full`-canvas + non-TIES, and falls back to **`dynamic`** automatically whenever any schedule, spatial mask, or `ties` is active | Automatic optimal mode selection | `1.67 s` static / `2.14 s` split-canvas |

- **Universal multi-format loader (`src/lora.om`):** Kohya-LDM, Kohya-Diffusers, HF Diffusers/PEFT (including `.lora_magnitude_vector` DoRA and `I64`/`I32` `.alpha` scalars), LyCORIS (DoRA, LoHa, matrix-free LoKr), Tucker 3x3 Conv, Dual CLIP TE1/TE2 (including OpenCLIP-G `in_proj_weight` Q/K/V row slices), and direct modality-agnostic keys (`F16`, `BF16`, `F32`, `F64`). Verified **16,024 / 16,024 matched layers (`0` unmatched)** across **23 real community SDXL LoRAs, PEFT DoRAs, and LyCORIS LoHa checkpoints**.
- **Built-in SVD LoRA extractor (`src/lora_extract.om`):** Pure-OM-2 Randomized Subspace-Iteration SVD (`--extract-lora base tuned out [rank] [alpha] [max_layers]`), `--lora-inspect`, inline `<lora:...>` / `<lora-mode:...>` / `<lora-exec:...>` hot-swap (`0.0 ms` cache hit), and `lora_n`/`lora_mode`/`lora_hash` sealed in `oMGa` PNG receipts.

## Live Blackwell GB10 Ultra-HD Photography Gallery (`oMGa --verify PASS`)

Every photograph below was generated directly on DGX Spark NVIDIA Blackwell GB10 (`SM121`, all `2,406` tensors on GPU via hand-emitted `HMMA.16816.F32.BF16` SASS, `FULL_WORKLOAD_GPU_PASS`, `workload_kind=sdxl-ultra-hd-transformer-decode`, `layers=2406`, `payload_bytes=6671227648`, `gpu_util_mean=87.81%`, `gpu_W_mean=49.24 W`, `XID_DELTA=0`, receipt `2026-12-24-omdiff-gb10-awe-gallery.json`) with embedded cryptographic `oMGa` receipts (`6/6 VERIFY PASS`):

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

## One-Command Standalone Build & Host Verification (`omega-mv` & MIT `omega-compiler`)

Every binary in `apps/omega-diffusion/` compiles standalone using only `omc` plus the shared MIT `omega-compiler` units (`gpu/tile/{sha256_dyn,sm121_addresses}.om`, `om/encoder/bw_enc_sm121.om`, `gpu/nvidia/native/nvrm/context.om`, `gpu/nvidia/native/blackwell/{vector,launch,batch}.om`).

```sh
# Build all 6 core Image + HyperLoRA + Video/OMAV01 + 48 kHz Sound + GB10 parity binaries in one command:
./apps/omega-diffusion/build-standalone.sh

# Build all 21 binaries (core + all host tests + GB10 qualification tools):
./apps/omega-diffusion/build-standalone.sh --tests

# Build and run all offline/host audits & unit tests (no GPU open; passes --offline-only on machines without local weights):
./apps/omega-diffusion/build-standalone.sh --check
./apps/omega-diffusion/build-standalone.sh --check --offline-only

# Override compiler path (defaults to seed/out/omc on ARM64, seed/out/omc-x86_64 on x86-64, falling back to omc on PATH):
OMC=/path/to/omc ./apps/omega-diffusion/build-standalone.sh --out build/omega-diffusion
```

### Quick Run Commands

```sh
# 1. Static SM121 SASS audits (host-only, no GPU open)
./build/omega-diffusion/test_gb10_parity --audit        # 19/19 SDXL + HyperLoRA SM121 kernels
./build/omega-diffusion/test_av_gb10_parity --audit     # 17/17 Audio-Video + k16 v2 HMMA FA2 kernels
./build/omega-diffusion/omega-av-worker-gb10 --audit    # 17/17 AV audit + 10/10 host self-test
./build/omega-diffusion/omega-av-worker-gb10 --self-test

# 2. Image & HyperLoRA rendering (9-column TSV protocol; CPU omega-sd-worker or GB10 omega-sd-worker-gb10)
printf 'out.png\t512\t512\t4\t1.0\t42\tomega\t\ta red fox in snow\n' | ./build/omega-diffusion/omega-sd-worker-gb10 /path/to/sd_xl_turbo_1.0_fp16.safetensors
printf 'out_uhd.png\t1536\t1024\t8\t2.2\t2026\tomega_ultra\t\ta glass sculpture of a royal stag <lora:/path/to/glass_sculptures_xl.safetensors:1.15:flat:all:full> <lora-exec:bake>\n' | ./build/omega-diffusion/omega-sd-worker-gb10 /path/to/RealVisXL_V5.0_Lightning_fp16.safetensors
./build/omega-diffusion/omega-sd-worker-gb10 --verify out.png

# 3. Cinema Video (OMAV01 + MP4-FLAC) & 48 kHz Stereo Sound rendering on GB10
./build/omega-diffusion/omega-av-worker-gb10 --mode cinema --width 1024 --height 576 --frames 97 --fps 24 --seed 101 --out build/omega-diffusion/clip --prompt "..."
./build/omega-diffusion/omega-av-worker-gb10 --mode video-cinema --width 1536 --height 896 --frames 73 --fps 24 --seed 404 --out build/omega-diffusion/fjord --prompt "..."
./build/omega-diffusion/omega-av-worker-gb10 --mode audio --frames 97 --fps 24 --seed 101 --out build/omega-diffusion/sound --prompt "..."
./build/omega-diffusion/omega-av-worker-gb10 --verify build/omega-diffusion/clip.mp4
./build/omega-diffusion/omega-av-worker-gb10 --verify build/omega-diffusion/clip.omav

# 4. Lossless OMAV01 60 fps optical flow, chapter assembly, surgical bit editing, and Merkle verification
./build/omega-diffusion/omega-omav-tool upfps ch01.omav ch01_60.omav 60
./build/omega-diffusion/omega-omav-tool concat --xfade-ms 50 film_60s_60fps.omav ch01_60.omav ch02_60.omav
./build/omega-diffusion/omega-omav-tool verify film_60s_60fps.omav
```

## Head-to-Head CPU Comparison & Chronological Progression (Grace CPU & Blackwell GB10)

Measured on DGX Spark (`sd_xl_turbo_1.0_fp16.safetensors`, `6.94 GB`, 10x Cortex-X925 + 10x Cortex-A725) and owned Blackwell GB10 (`SM121`, 48 SMs, 128 GB unified LPDDR5x, Linux open kernel modules `580.173.02` + signed GSP firmware):

| Metric | `stable-diffusion.cpp` (`d47b15f`) | `apps/omega-diffusion` (Pure Seeded OM-2) |
|---|---:|---|
| Full SDXL CPU worker binary (`a64linux` / `x86linux`) | `52 MB` (dynamic C++ + `ggml`) | **`482 KB` / `918 KB`** static ELF64 (with HyperLoRA + SVD extractor; `337 KB` base) |
| Cold safetensors header index (`2,515` tensors) | `~2,450 ms` | **`1-2 ms`** (`O(1)` FNV-1a hash table) |
| Dual CLIP + ADM (`586` tensors, Grace CPU / GB10) | `1.43 s` (CPU) | **`0.75 - 0.84 s`** CPU / **`22 - 27 ms`** GB10 (**50x faster**) |
| SDXL UNet (`1,680` tensors, 4 steps `512x512`, CPU / GB10) | `24.74 s` (CPU) | **`27.27 s`** CPU / **`791 - 822 ms`** GB10 (**34.3x faster**) |
| SDXL VAE decode (`140` tensors `512x512`, CPU / GB10) | `15.21 s` cold / `13.15 s` warm | **`6.39 - 6.47 s`** CPU / **`793 - 803 ms`** GB10 (**8.1x faster**) |
| Full `512x512` 4-step render (CPU / GB10) | `41.37 s` cold / `37.91 s` warm | **`34.79 - 36.31 s`** CPU (`454 - 474 MB` RAM, 11x less) / **`1.62 - 1.66 s`** GB10 |
| HyperLoRA `512x512` GB10 (722-layer rank-32 / Split-Canvas) | Not available | **`1.67 s`** GPU-baked `k18` (`1.00x` merged speed, 0-ULP unbake) / **`2.14 s`** dynamic split-canvas `k16` |
| `768x768` `omega_hires` 2-stage Catmull-Rom Refiner | Naive `768x768` duplicates limbs (`> 8 GB` RAM) | **`80.64 s`** CPU (`984 MB` RAM) / **`4.17 s`** GB10 (`19.3x` faster) |
| Cinema AV (`1024x576x97f`), 1.5K Video (`1536x896x73f`), 48 kHz Sound (`4.01 s`) | Not available | **`405.6 s`** Cinema AV (`k16 v2`) / **`1,012.6 s`** 1.5K tiled-VAE / **`93.35 s`** 48 kHz Sound / **`61.67 s @ 60 fps`** 10-ch film |

| Stage | Commit / Series | Key Deliverable & Verified Silicon Evidence |
|---|---|---|
| M1 - M3 + Speed Pass 4 | `20e1e86946` .. `006e932bec` | Complete `0-ULP` CPU SDXL engine (`34.53 s` `512x512`, `464 MB` RSS, `O(1)` `st_find`, unified `hot_bufs.om`, stateless `pread`, in-place `AB_SWAP`) |
| Quality + Dual-Arch SSE2 | `132b3e712d` | Trailing `[999,749,499,249]`, `orig_res=1024`, Decoder-Only PAG, 3-seed Scout, Catmull-Rom `omega_hires`, 2D-DFT FreeU, `oMGa --verify`, `a64linux` NEON + `x86linux` SSE2 `0-ULP` parity |
| M4 Blackwell GB10 SDXL + Ultra-HD | `8951a3b7e2` | All `2,406` SDXL tensors on GB10 (`1.62 s` `512x512`, `4.17 s` `768x768`, seamless untiled `1536x1024` `omega_ultra`, `FULL_WORKLOAD_GPU_PASS`, `workload_kind=sdxl-ultra-hd-transformer-decode`, `layers=2406`, `payload_bytes=6671227648`, `XID_DELTA=0`) |
| M5 HyperLoRA + Reversible GPU Bake | `e33a437657` | Universal multi-format LoRA/DoRA/LoHa/LoKr/Tucker Conv3x3 (`16,024/16,024` matched across 23 community checkpoints), `19/19` SM121 SASS (`k16`/`k17`/`k18`), `--lora-exec auto\|dynamic\|bake`, Pure-OM-2 SVD `--extract-lora`, `FULL_WORKLOAD_GPU_PASS`, `workload_kind=sdxl-hyperlora-sm121-transformer-decode`, `layers=2406`, `payload_bytes=6671227648`, `XID_DELTA=0` |
| M5b Cinema AV, `k16 v2` HMMA FA2 & `OMAV01` 60 FPS | `cc1d380666` | Full LTX-2.3 22B FP8 + Gemma-3-12B FP8 Cinema Video & 48 kHz Sound (`17/17` AV SM121 SASS, `34/34` live parity, `k16 v2` HMMA FA2, causal tiled 3D Video VAE, unified RoPE, lossless bit-tunable `OMAV01` + `upfps 60` + `concat --xfade-ms 50`, `61.67 s @ 60 fps` 10-ch film, `FULL_WORKLOAD_GPU_PASS`, `workload_kind=ltx23-av-22b-cinema-decode`, `layers=10935`, `payload_bytes=21381529600`, `XID_DELTA=0`) |
| **Omega 2.0 Unified Standalone Kit** | **`v2.0.0`** | Unified Image + HyperLoRA + Video (`OMAV01` 60 fps / LTX-2.3) + 48 kHz Sound suite with one-command `build-standalone.sh` compiling all 21 binaries strictly from MIT `omega-compiler` units (`57/57` `omega-inspector --strict CLEAN`) |

## Layout

| File | Role |
|---|---|
| `build-standalone.sh` | POSIX standalone one-command builder & offline host verifier (`--core`, `--tests`, `--check`, `--offline-only`, `OMC=${OMC:-seed/out/omc}` with `PATH` fallback) |
| `src/hot_bufs.om` | Top-5 multiple-of-65536 compute arrays (`un_x`, `un_w`, `un_f16_lut`, `un_io`, `un_y`) pinned into AArch64 `X18..X22` and shared across CLIP, UNet, and VAE |
| `src/png.om` | Stored-DEFLATE RGB PNG writer + `oMGa` ancillary provenance chunk emitter (IEEE CRC-32, RFC 1950 Adler-32) + streaming verifier `png_verify_omga` |
| `src/safetensors.om` | Dynamic safetensors header parser, `32,768`-slot `O(1)` FNV-1a tensor index, and `st_pread_tensor` direct positional reads |
| `src/vae_math.om` | Exact IEEE-754 `vm_f16_to_f32`, `vm_exp_f32`, `vm_silu`, fused `vm_group_norm_silu`, `vm_conv2d_3x3_s1_p1`, `vm_upsample_nearest_2x` |
| `src/bpe.om` | Pure-OM-2 OpenAI CLIP byte-level BPE tokenizer (`clip_bpe.bin` binary merge table) |
| `src/clip.om` + `src/clip_simd_{a64,x86}.om` | 586-tensor CLIP-L + OpenCLIP-G + SDXL `adm[2816]` with high-res micro-conditioning, dynamic HyperLoRA dispatch, NEON/SSE2 `dot4x8`, and dynamic pipe queue |
| `src/unet.om` + `src/unet_simd_{a64,x86}.om` | 1,680-tensor F16 SDXL UNet (`128..1024` ready): stateless `pread`, shared-pipe dynamic queue (`W=19`), packed-4 2x NEON/SSE2 `dot4x8`, fused `attn1` QKV, 64-bit-hashed cross-resolution K/V cache, in-place `AB_SWAP`, dynamic HyperLoRA dispatch, Exact 9-mode 2D-DFT FreeU, and Middle-Block Decoder-Only PAG |
| `src/vae.om` + `src/vae_simd_{a64,x86}.om` | 140-tensor F16 SDXL VAE decoder (`128..1024` ready): persistent `MAP_SHARED` pool + dynamic queue (`W=19`), packed-4 Winograd `F(2x2, 3x3)`, 4-key `mid_attn`, exact `+0.5` RGB rounding |
| `src/sampler.om` | Discrete, SDXL-Turbo Trailing `[999,749,499,249]`, and AYS schedules; Euler, Euler-A, DPM++ 2M, DPM++ 2M SDE; True Neg-Prompt CFG; Coherence Scout; Catmull-Rom `omega_hires`/`omega_ultra`; `oMGa` receipt builder |
| `src/lora.om` + `src/lora_extract.om` | Universal multi-format HyperLoRA/DoRA/LoHa/LoKr/Tucker Conv3x3 engine (8 stacked adapters, `add`/`orth`/`ties`/`spectral`/`omega`, schedules/blocks/C1 Hermite spatial regions, `<lora:...>` parser) + Pure-OM-2 Randomized SVD `--extract-lora` |
| `src/worker.om` | Drop-in `sigmapulsar` 9-column TSV worker (`128..1536`, portable `clip_bpe.bin` lookup, CLI/inline HyperLoRA + `--lora-exec`, `--lora-inspect`, `--extract-lora`, `--verify <file.png>`) |
| `src/wav.om` + `src/mp4_av.om` | Pure-OM-2 48 kHz stereo WAV writer + Omega Acoustic Mastering + ISO BMFF `.mp4` muxer (H.264 BT.709 `avc1` + RFC 9639 lossless 48 kHz FLAC `fLaC`/`dfLa` or video-only `na=0`) + `oMGa` provenance verifiers |
| `src/omav.om` + `src/omav_flow.om` + `src/omav_tool.om` + `docs/OMAV01.md` | Native bit-tunable lossless `OMAV01` (`.omav`) container (`8/10/12/16`-bit RGB or YCoCg-R MSB-to-LSB bitplanes, XOR delta + PackBits RLE, `16,384` frames / `16 GiB`, O(1)-RAM SHA-256 Merkle verify), surgical bit/region/PTS/audio editors, `concat --xfade-ms 50`, C-infinity optical-flow `upfps 60`, and `omega-omav-tool` CLI |
| `src/spiece.om` | Pure-OM-2 Gemma-3 262,144-token SentencePiece protobuf parser and BPE encoder (`4/4` bit-exact vs HuggingFace `tokenizer.json`) |
| `gpu/emit_diff_sm121.om` + `gpu/runtime_gb10.om` + `gpu/lora_gb10.om` + `gpu/{clip,unet,vae,adapter}_gb10.om` | 19 hand-emitted SM121 SDXL + HyperLoRA SASS kernels (`k0..k18`, `19/19 taCheck=0`), direct NVRM runtime (`9 GiB` work + `7.5 GiB` weight + lazy `1.5 GiB` LoRA arena), fail-closed `dfVaOk` host VA guard, reversible Tensor Core baker (`k18`) + 0-ULP unbaker, and `omega-sd-worker-gb10` |
| `gpu/emit_av_sm121.om` + `gpu/runtime_av_gb10.om` + `gpu/weights_av_gb10.om` + `gpu/{gemma3,ltx23_dit_weights,ltx23_dit,ltx23_video_vae,ltx23_audio,omega_av_worker}_gb10.om` | 17 hand-emitted SM121 Audio-Video SASS kernels (`k0..k16` incl. `k16 v2` `Bq=64, Bkv=32` BF16 `HMMA.16816` FlashAttention-2, `17/17 taCheck=0`), direct NVRM AV runtime (`12 GiB` work + `24 GiB` dual-slab weight arena), fail-closed `avVaOk` guard, Gemma-3-12B FP8 + LTX-2.3 22B DiT + `x2` Spatial Upsampler + Causal Tiled 3D Video VAE + Audio VAE + 48 kHz BigVGAN v2 + BWE Vocoder (`omega-av-worker-gb10`) |
| `tests/test_{m1,m2_vae,m3_clip,m3_unet,m3_e2e,lora,lora_unet_parity,av_media,omav,spiece}.om` | Complete host unit & parity suite covering PNG/safetensors/math (`7/7`), VAE (`0-ULP`), Dual CLIP (`0-ULP`), UNet (`0-ULP` + FreeU + PAG), sampler/`oMGa` (`11/11`), HyperLoRA/DoRA/LoHa/LoKr/Tucker/SVD (`14/14`), 1,680-tensor CPU-vs-GB10 UNet LoRA parity, WAV/MP4-FLAC/video-only (`7/7`), `OMAV01` bit-tuning/`upfps 60`/`concat` (`12/12`), and Gemma-3 SentencePiece (`4/4`) |
| `gpu/test_gb10_{parity,vae,e2e,lora}.om` + `gpu/test_{av_gb10_parity,gemma3_parity,dit_smoke}.om` | Static `--audit` (19/19 SDXL+LoRA + 17/17 AV SM121 kernels, host-only) and live GB10 qualification suites |

## Verification & Mutation Controls

- **Static audit:** `omega-inspector scan --strict` exits `0` (`CLEAN`) across all **57 `.om` files** in `apps/omega-diffusion/` (`0` `zeon_retry_trap`, `0` `unbounded_while`, `0` `nested_new`, `0` `long_ident`, `0` `call_cycles`).
- **Standalone MIT `omega-compiler` build audit:** `./apps/omega-diffusion/build-standalone.sh --check` compiles all **21 binaries** cleanly using only `omc` + MIT `omega-compiler` units (`gpu/tile/{sha256_dyn,sm121_addresses}.om`, `om/encoder/bw_enc_sm121.om`, `gpu/nvidia/native/nvrm/context.om`, `gpu/nvidia/native/blackwell/{vector,launch,batch}.om`) and passes `test_gb10_parity --audit` (`19/19`), `test_av_gb10_parity --audit` (`17/17`), `omega-av-worker-gb10 --audit` + `--self-test` (`10/10`), `test_m3_e2e unit` (`11/11`), `test_av_media` (`7/7`), `test_omav` (`12/12`), `test_m1` (`7/7`), `test_m2_vae`, `test_m3_clip`, `test_m3_unet`, `test_lora` (`14/14`), and `test_spiece` (`4/4`).
- **Cumulative mutation self-checks (`83/83` killed across M1-M5b + HyperLoRA + `OMAV01`):** M1-M3 + Pass 4 (`14/14`), Quality & Omega Exclusives (`7/7`), Dual-Arch SSE2 (`3/3`), Blackwell GB10 M4 + Ultra-HD (`6/6`), HyperLoRA + Reversible GPU Bake M5 (`11/11`), Audio-Video M5 (`9/9`), M5b Cinema Overhaul + `k16 v2` HMMA FA2 (`18/18`), and Native `OMAV01` + Optical-Flow `upfps 60` (`15/15`).
- **Host & hardware scope:**
  - `host_cpu_spark_a64=HOST_VERIFIED` (`PASS`)
  - `emulated_x86linux_qemu=EMULATOR_VERIFIED` (`PASS`, `0-ULP` across all 2,515 SDXL tensors + `test_lora` + `--verify PASS`; native x86-64 host timing `NOT_RUN`)
  - `physical_gb10_sdxl=FULL_WORKLOAD_GPU_PASS` (`workload_kind=sdxl-ultra-hd-transformer-decode`, `layers=2406`, `payload_bytes=6671227648`, `XID_DELTA=0`)
  - `physical_gb10_hyperlora=FULL_WORKLOAD_GPU_PASS` (`workload_kind=sdxl-hyperlora-sm121-transformer-decode`, `layers=2406`, `payload_bytes=6671227648`, `XID_DELTA=0`)
  - `physical_gb10_av=FULL_WORKLOAD_GPU_PASS` (`workload_kind=ltx23-av-22b-cinema-decode`, `layers=10935`, `payload_bytes=21381529600`, `XID_DELTA=0`, NVIDIA open kernel modules `580.173.02` + signed GSP firmware)
