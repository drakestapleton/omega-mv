<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# OMAV01: Native Bit-Tunable Omega Video & Audio Format (`.omav`, `v1`)

**What this unlocks:** `OMAV01` gives Omega its own sovereign, lossless, cryptographically sealed audio-video container where every single bit of every pixel channel, bitplane, timestamp, audio sample, and diffusion provenance record is directly inspectable and surgically tunable. Unlike legacy MP4/H.264 containers that throw away 75% of chroma resolution in 4:2:0 subsampling, lock frame timing into rigid constant-rate tables, and hide pixels behind opaque bitstreams, `.omav` preserves exact 8/10/12/16-bit RGB or reversible integer YCoCg-R bitplanes with per-frame SHA-256 Merkle proofs and O(1) bitplane addressing.

## 1. Registry Identity (Cross-Repo Audited)

| Field | Value |
|---|---|
| Registry Magic | `OMAV01` (follow-up entry for `aien-architecture-mv/registry/MAGIC_REGISTRY.tsv`) |
| Domain Tag | `OMAV01-VIDEO-V1` |
| File Header Magic (8 B) | `"OMAV01\0\0"` (`4f 4d 41 56 30 31 00 00`) |
| File Extension | `.omav` |
| Byte Order | Little-endian for all multi-byte integers and IEEE 754 `f32` fields |
| Owning Repo / Path | `omega-mv` / `apps/omega-diffusion/src/omav.om` |
| Cross-Repo Audit | Checked `MAGIC_REGISTRY.tsv` (92 entries, `OMAU01` is audio-only in `zinga:omega-audio`), `MAGIC_COLLISIONS_PENDING.tsv`, `omega-mv` (`protocol/`, `core/`, `apps/`, `om/`, `spec/`, `docs/`). No collisions. |

## 2. Core Design Capabilities

1. **Bit-Exact Lossless Color & Depth (`8`, `10`, `12`, `16` bits per channel):**
   - `OMAV_CS_RGB (0)`: Direct planar RGB (exact RGB24 at 8-bit, exact RGB48 at 10/12/16-bit).
   - `OMAV_CS_YCOCG_R (1)`: Reversible integer YCoCg-R lifting (`Co = R - B`, `t = B + (Co >> 1)`, `Cg = G - t`, `Y = t + (Cg >> 1)`, inverse `t = Y - (Cg >> 1)`, `G = Cg + t`, `B = t - (Co >> 1)`, `R = B + Co`). `Y` occupies `B` bitplanes (`0..2^B-1`); biased `Co + 2^B` and `Cg + 2^B` occupy `B + 1` bitplanes each. Round-trip is 100% bit-exact across all `(R, G, B)` values.
2. **MSB-to-LSB Bitplane-Decomposed Storage & Locality-Preserving XOR Temporal Delta:**
   - `OMAV_CODEC_RAW (0)`: Every bitplane stored as exact `ceil(W*H / 8)` bytes (`BP_RAW`), MSB-first pixel bit packing within each byte. Gives O(1) byte and bit addressing for any `(frame, channel, bitplane, x, y)`.
   - `OMAV_CODEC_RLE (1)`: Per-bitplane lossless compression automatically selecting the smallest of `BP_ALL_ZERO` (0 B), `BP_ALL_ONE` (0 B), `BP_RLE` (PackBits byte RLE), or `BP_RAW`.
   - `OMAV_CODEC_DELTA_RLE (2)`: Frame 0 is a `KEY` frame; subsequent frames XOR each bitplane against the previous reconstructed frame (`stored[f] = recon[f] ^ recon[f-1]`) before per-bitplane `BP_ALL_ZERO`/`BP_ALL_ONE`/`BP_RLE`/`BP_RAW` coding. Because XOR is carry-free across bitplanes and self-inverse, editing any bit in frame `f` propagates to at most frame `f+1`'s delta (XORing the same edit mask into `f+1` keeps frame `f+1` and all later frames bit-exact).
3. **Surgical Per-Frame, Per-Channel, Per-Bitplane, Region, Timing & Audio Tuning:**
   - Every Frame Directory entry carries non-destructive per-channel tuning controls (`bit_mask[3]`, `gain_q12[3]`, `bias[3]`, `gamma_q12`) that can be applied on decode/export (`apply_tune=1`) or permanently baked into pixel bitplanes (`omav_bake_frame_tune`).
   - Every Frame Directory entry carries exact rational timing (`pts_num/pts_den`, `dur_num/dur_den`), enabling smooth variable-FPS slow-motion speed ramps (`omav_apply_slowmo_ramp`) without modifying pixel bitplanes.
   - Direct bit-level editing primitives: single pixel bit get/set/flip, whole bitplane zero/set/invert, rectangular region `(x0, y0, x1, y1)` bitplane zero/set/invert, and single audio sample editing / Q12 gain scaling.
4. **Sample-Exact Frame-Locked Lossless Audio:**
   - Supports video-only (`n_audio_chunks = 0`) or frame-locked 48 kHz (or arbitrary rate) multi-channel 16-bit lossless PCM chunks:
     - `OMAV_ACODEC_RAW_S16 (0)`: Interleaved signed 16-bit little-endian PCM.
     - `OMAV_ACODEC_MS_DELTA (1)`: Reversible integer mid-side lifting (`side = L - R`, `mid = R + (side >> 1)`) + 1st-order delta + ZigZag + LEB128 varint (auto-falls back to `RAW_S16` if incompressible).
5. **Cryptographic SHA-256 Merkle Integrity Chain & Append-Only Edit Audit Log:**
   - Per-frame FIPS 180-4 SHA-256 (`frame_sha256`), per-audio-chunk SHA-256 (`chunk_sha256`), Provenance SHA-256 (`prov_sha256`), binary SHA-256 Merkle trees (`video_merkle_root`, `audio_merkle_root`), and master `stream_merkle_root`.
   - Every surgical edit appends a 32-byte `EditRec` to the Provenance section and re-seals all affected digests and Merkle roots.

## 3. Binary Layout

### 3.1 File Header (`256` bytes, offset `0..255`)

| Offset | Size | Type | Field | Description |
|---:|---:|---|---|---|
| `0` | `8` | `u8[8]` | `magic` | `"OMAV01\0\0"` (`4f 4d 41 56 30 31 00 00`) |
| `8` | `4` | `u32` | `version` | `1` |
| `12` | `4` | `u32` | `flags` | Bit 0: `HAS_VIDEO`, Bit 1: `HAS_AUDIO`, Bit 2: `HAS_PROV`, Bit 3: `HAS_BITPLANE_DIR`, Bit 4: `EDITED` |
| `16` | `4` | `u32` | `width` | Frame width in pixels (`0` if audio-only, else `1..8192`) |
| `20` | `4` | `u32` | `height` | Frame height in pixels (`0` if audio-only, else `1..8192`) |
| `24` | `2` | `u16` | `bit_depth` | Channel bit depth (`8`, `10`, `12`, or `16`) |
| `26` | `2` | `u16` | `color_space` | `0 = RGB`, `1 = YCoCg-R` |
| `28` | `2` | `u16` | `codec_mode` | `0 = RAW`, `1 = RLE`, `2 = DELTA_RLE` |
| `30` | `2` | `u16` | `channels` | Video channel count (`3` when `n_frames > 0`) |
| `32` | `4` | `u32` | `tile_w` | Tile width (`width` for full-frame tile) |
| `36` | `4` | `u32` | `tile_h` | Tile height (`height` for full-frame tile) |
| `40` | `4` | `u32` | `fps_num` | Nominal FPS numerator (e.g. `24`) |
| `44` | `4` | `u32` | `fps_den` | Nominal FPS denominator (`>= 1`, e.g. `1`) |
| `48` | `4` | `u32` | `n_frames` | Video frame count (`0..16384`, supports `> 4.5 min @ 60 fps`) |
| `52` | `4` | `u32` | `n_audio_chunks` | Audio chunk count (`0..16384`) |
| `56` | `4` | `u32` | `audio_sr` | Audio sample rate in Hz (`48000`, or `0` if video-only) |
| `60` | `2` | `u16` | `audio_ch` | Audio channels (`2`, or `0` if video-only) |
| `62` | `2` | `u16` | `audio_bps` | Audio bits per sample (`16`, or `0` if video-only) |
| `64` | `8` | `u64` | `total_audio_samples` | Total sample frames across all audio chunks |
| `72` | `8` | `u64` | `frame_dir_off` | Byte offset of Frame Directory (`256`) |
| `80` | `8` | `u64` | `audio_dir_off` | Byte offset of Audio Directory (`256 + n_frames * 128`) |
| `88` | `8` | `u64` | `prov_off` | Byte offset of Provenance section |
| `96` | `8` | `u64` | `prov_len` | Byte length of Provenance section (`>= 96`) |
| `104` | `8` | `u64` | `payload_off` | Byte offset where Frame and Audio payloads start |
| `112` | `8` | `u64` | `total_file_bytes` | Exact total byte length of the `.omav` file |
| `120` | `8` | `u64` | `reserved` | Must be `0` |
| `128` | `32` | `u8[32]` | `video_merkle_root` | Binary SHA-256 Merkle root over `frame_sha256[0..n_frames-1]` |
| `160` | `32` | `u8[32]` | `audio_merkle_root` | Binary SHA-256 Merkle root over `chunk_sha256[0..n_audio_chunks-1]` |
| `192` | `32` | `u8[32]` | `prov_sha256` | `SHA256("OMAV01-PROV" || prov_bytes[0..prov_len])` |
| `224` | `32` | `u8[32]` | `stream_merkle_root` | `SHA256("OMAV01-ROOT" || hdr[0..128] || video_merkle_root || audio_merkle_root || prov_sha256)` |

### 3.2 Frame Directory Entry (`128` bytes per frame)

| Offset | Size | Type | Field | Description |
|---:|---:|---|---|---|
| `0` | `8` | `u64` | `payload_off` | Absolute byte offset of frame payload in file |
| `8` | `8` | `u64` | `payload_bytes` | Exact byte length of frame payload |
| `16` | `8` | `u64` | `pts_num` | Rational presentation timestamp numerator |
| `24` | `8` | `u64` | `pts_den` | Rational PTS denominator (`>= 1`) |
| `32` | `8` | `u64` | `dur_num` | Rational frame duration numerator |
| `40` | `8` | `u64` | `dur_den` | Rational duration denominator (`>= 1`) |
| `48` | `8` | `u64` | `audio_sample_start` | Frame-locked audio sample index |
| `56` | `4` | `u32` | `frame_flags` | Bit 0: `IS_KEY`, Bit 1: `TUNE_ACTIVE`, Bit 2: `BIT_EDITED` |
| `60` | `4` | `u32` | `audio_chunk_idx` | Linked audio chunk index (`0xFFFFFFFF` if none) |
| `64` | `2` | `u16` | `bit_mask_c0` | Active bitplane mask for Channel 0 (default `(1 << bit_depth) - 1`) |
| `66` | `2` | `u16` | `bit_mask_c1` | Active bitplane mask for Channel 1 |
| `68` | `2` | `u16` | `bit_mask_c2` | Active bitplane mask for Channel 2 |
| `70` | `2` | `u16` | `gamma_q12` | Fixed-point Q12 gamma (`4096 = 1.0`) |
| `72` | `2` | `i16` | `gain_q12_c0` | Fixed-point Q12 gain for Channel 0 (`4096 = 1.0`) |
| `74` | `2` | `i16` | `gain_q12_c1` | Fixed-point Q12 gain for Channel 1 (`4096 = 1.0`) |
| `76` | `2` | `i16` | `gain_q12_c2` | Fixed-point Q12 gain for Channel 2 (`4096 = 1.0`) |
| `78` | `2` | `i16` | `bias_c0` | Signed additive bias for Channel 0 (`0`) |
| `80` | `2` | `i16` | `bias_c1` | Signed additive bias for Channel 1 (`0`) |
| `82` | `2` | `i16` | `bias_c2` | Signed additive bias for Channel 2 (`0`) |
| `84` | `4` | `u32` | `sigma_x1e6` | Diffusion sigma telemetry (`sigma * 1e6`) |
| `88` | `4` | `u32` | `motion_l1_x100` | Mean `|frame[f] - frame[f-1]| * 100` normalized to `[0..25500]` |
| `92` | `4` | `u32` | `n_bitplanes` | Number of bitplane descriptors (`3*B` for RGB, `3*B + 2` for YCoCg-R) |
| `96` | `32` | `u8[32]` | `frame_sha256` | `SHA256("OMAV01-VFRAME" || entry[0..96] || payload[0..payload_bytes])` |

### 3.3 Frame Payload & Bitplane Sub-Directory

Each frame payload begins with `n_bitplanes` 16-byte descriptors ordered by channel `c = 0, 1, 2` and bitplane `b = plane_bits[c] - 1` (MSB) down to `0` (LSB):

| Offset | Size | Type | Field | Description |
|---:|---:|---|---|---|
| `0` | `1` | `u8` | `channel` | `0`, `1`, or `2` |
| `1` | `1` | `u8` | `bit_idx` | Bit index (`0` = LSB, `plane_bits[c] - 1` = MSB) |
| `2` | `1` | `u8` | `bp_codec` | `0 = BP_RAW`, `1 = BP_ALL_ZERO`, `2 = BP_ALL_ONE`, `3 = BP_RLE` (PackBits) |
| `3` | `1` | `u8` | `bp_flags` | Bit 0: `BP_EDITED` |
| `4` | `4` | `u32` | `data_off` | Byte offset relative to frame payload start (`>= n_bitplanes * 16`) |
| `8` | `4` | `u32` | `data_len` | Stored byte length (`0` for `ALL_ZERO`/`ALL_ONE`, `ceil(W*H/8)` for `RAW`) |
| `12` | `4` | `u32` | `ones_count` | Exact popcount of `1` bits in this bitplane (`0..W*H`) |

PackBits `BP_RLE` byte stream:
- Control byte `h in 0..127`: emit the next `h + 1` literal bytes.
- Control byte `h in 128..255`: emit the next 1 byte repeated `257 - h` times (`2..129` times).

### 3.4 Audio Directory Entry (`96` bytes per chunk)

| Offset | Size | Type | Field | Description |
|---:|---:|---|---|---|
| `0` | `8` | `u64` | `payload_off` | Absolute byte offset of audio chunk payload in file |
| `8` | `8` | `u64` | `payload_bytes` | Exact byte length of audio chunk payload |
| `16` | `8` | `u64` | `sample_start` | Starting sample frame index in stream |
| `24` | `8` | `u64` | `pts_num` | Rational PTS numerator |
| `32` | `8` | `u64` | `pts_den` | Rational PTS denominator (`>= 1`) |
| `40` | `4` | `u32` | `sample_count` | Number of sample frames in chunk |
| `44` | `2` | `u16` | `channels` | Channel count (`1` or `2`) |
| `46` | `2` | `u16` | `bits_per_sample` | `16` |
| `48` | `4` | `u32` | `audio_codec` | `0 = PCM_S16LE_RAW`, `1 = REV_MS_DELTA16` |
| `52` | `4` | `u32` | `peak_abs_s16` | Maximum `|sample|` in `[0..32768]` |
| `56` | `4` | `u32` | `rms_x1000` | Chunk RMS scaled by `1000` relative to `32768` |
| `60` | `4` | `u32` | `reserved` | `0` |
| `64` | `32` | `u8[32]` | `chunk_sha256` | `SHA256("OMAV01-ACHUNK" || entry[0..64] || payload[0..payload_bytes])` |

### 3.5 Provenance & Edit-Log Section (`96` bytes fixed + variable tails)

| Offset | Size | Type | Field | Description |
|---:|---:|---|---|---|
| `0` | `8` | `u64` | `seed` | Generation RNG seed |
| `8` | `4` | `u32` | `gen_mode` | `0=av, 1=cinema, 2=audio, 3=video, 4=video-cinema` |
| `12` | `4` | `u32` | `scout_n` | Seed scouting count |
| `16` | `4` | `u32` | `stg_pro` | STG-pro flag |
| `20` | `4` | `u32` | `slowmo_q16` | Slow-motion factor (`Q16`, `65536 = 1.0x`) |
| `24` | `4` | `u32` | `av_lock_q16` | A-V lock boost (`Q16`) |
| `28` | `4` | `u32` | `prompt_len` | UTF-8 prompt byte length (`<= 4096`) |
| `32` | `4` | `u32` | `tag_len` | Engine/model tag byte length (`<= 256`) |
| `36` | `4` | `u32` | `n_sigmas` | Count of `f32` sigma values (`<= 128`) |
| `40` | `4` | `u32` | `n_edits` | Count of 32-byte `EditRec` entries (`<= 256`) |
| `44` | `4` | `u32` | `reserved` | `0` |
| `48` | `32` | `u8[32]` | `latent_sha256` | Optional latent tensor SHA-256 commitment |
| `80` | `16` | `u8[16]` | `reserved2` | `0` |
| `96` | `prompt_len` | `u8[]` | `prompt` | UTF-8 generation prompt |
| `...` | `tag_len` | `u8[]` | `tag` | Model/engine identifier |
| `...` | `n_sigmas * 4` | `f32[]` | `sigmas` | Little-endian IEEE 754 `f32` sigma schedule |
| `...` | `n_edits * 32` | `EditRec[]` | `edits` | Append-only surgical edit records (`op:u32, frame:u32, ch:u16, bit:u16, x0:u16, y0:u16, x1:u16, y1:u16, arg0:i32, arg1:i32, arg2:u32`) |

### 3.6 Merkle Tree Rules & Fail-Closed Verifier Return Codes

- Empty video root (`n_frames == 0`): `SHA256("OMAV01-EMPTY-V")`.
- Empty audio root (`n_audio_chunks == 0`): `SHA256("OMAV01-EMPTY-A")`.
- Non-empty Merkle tree over leaves `L[0..N-1]`: iteratively combine pairs `SHA256(0x01 || left || right)`; if a level has an odd count, duplicate the final node `SHA256(0x01 || last || last)` until 1 root remains. (For `N == 1`, root equals `L[0]`.)

| `rc` | Meaning |
|---:|---|
| `0` | `PASS` (exact magic, geometry, bounds, file size, all frame SHA-256s, all audio SHA-256s, provenance SHA-256, both Merkle roots, and master stream root verified) |
| `1` | Cannot open file / I/O read failure |
| `2` | Header invalid (truncated `< 256 B`, wrong magic, bad version, reserved non-zero, or `total_file_bytes` mismatch) |
| `3` | Directory / section offset or bounds invalid |
| `4` | Provenance header invalid or `prov_sha256` mismatch |
| `5` | Frame directory bounds invalid or `frame_sha256` tamper detected (offending frame stored in `omav_err_idx[0]`) |
| `6` | Audio directory bounds invalid or `chunk_sha256` tamper detected (offending chunk stored in `omav_err_idx[0]`) |
| `7` | `video_merkle_root` mismatch |
| `8` | `audio_merkle_root` mismatch |
| `9` | Master `stream_merkle_root` mismatch |

## 4. Pure-OM-2 Library API (`apps/omega-diffusion/src/omav.om`)

Composes cleanly after `gpu/tile/sha256_dyn.om` with zero symbol collisions against `wav.om` or `mp4_av.om`.

### Worker Integration Hooks (for `omega_av_worker_gb10.om`)

- `omav_reset`: resets all encoder/decoder state.
- `omav_cfg_video w h bit_depth color_space codec_mode`: configures video geometry and lossless codec (`bit_depth` in `{8,10,12,16}`, `color_space` in `{0=RGB, 1=YCoCg-R}`, `codec_mode` in `{0=RAW, 1=RLE, 2=DELTA_RLE}`).
- `omav_cfg_timing fps_num fps_den`: sets nominal rational FPS.
- `omav_cfg_audio sr ch bps acodec`: configures audio stream (`48000, 2, 16, 1` for reversible mid-side delta or `0` for raw S16LE).
- `omav_cfg_prov seed gen_mode scout_n stg_pro slowmo_q16 av_lock_q16`: sets generation metadata.
- `omav_set_prompt_buf buf plen` / `omav_set_tag_buf buf tlen` / `omav_push_sigma s`: attaches exact prompt, model tag, and sigma schedule.
- `omav_ensure_rgb8_in w h` -> write RGB24 bytes into `global omav_rgb_in uchar *` -> `omav_push_frame_rgb8 sigma_x1e6`: encodes one lossless frame from `omav_rgb_in` (returns `0` on success).
- `omav_ensure_pcm_in nsamp ch` -> write S16LE bytes into `global omav_pcm_in uchar *` -> `omav_push_audio_chunk nsamp`: encodes one lossless audio chunk (returns `0` on success).
- `omav_write_file path plen`: computes all SHA-256 digests + Merkle roots and writes the sealed `.omav` file (returns `0` on success).
- `omav_verify_file path plen` / `omav_load_file path plen`: fail-closed Merkle verification and load.

### Surgical Bit-Level Tuner & Inspector API

- `omav_decode_frame_rgb8 fidx apply_tune` / `omav_decode_frame_rgb16 fidx apply_tune` -> decodes frame into `omav_rgb_out` / `omav_rgb16_out`.
- `omav_bit_get fidx px py ch bit_idx` -> returns exact `0` or `1` bit value.
- `omav_bit_set fidx px py ch bit_idx val` / `omav_bit_flip fidx px py ch bit_idx` -> edits 1 exact bit (preserving `fidx+1` in `DELTA_RLE` mode!) and appends an `EditRec`.
- `omav_bitplane_op fidx ch bit_idx op` (`0=ZERO, 1=SET_ONE, 2=INVERT`).
- `omav_set_region x0 y0 x1 y1` + `omav_region_bitplane_op fidx ch bit_idx op`.
- `omav_set_frame_ch_tune fidx ch bit_mask gain_q12 bias` / `omav_set_frame_gamma fidx gamma_q12` / `omav_bake_frame_tune fidx`.
- `omav_set_frame_pts fidx pts_num pts_den dur_num dur_den` / `omav_apply_slowmo_ramp f_start f_end peak_x100`.
- `omav_audio_edit_sample sample_idx ch new_val` / `omav_audio_scale_range s_start s_end gain_q12`.
- `omav_diff_frames fa fb` -> populates `omav_diff_bits[0]`, `omav_diff_pixels[0]`, `omav_diff_l1_x100[0]`, and `omav_diff_bp[0..63]`.
- `omav_export_frame_ppm fidx path plen apply_tune` / `omav_export_audio_wav path plen`.

## 5. Standalone CLI Tool (`build/omega-diffusion/omega-omav-tool`)

Build:
```sh
{ printf 'target a64linux\nom2\n'; grep -hv '^om2$' gpu/tile/sha256_dyn.om apps/omega-diffusion/src/omav.om apps/omega-diffusion/src/omav_flow.om apps/omega-diffusion/src/omav_tool.om; } > build/omega-diffusion/omega-omav-tool.om
./seed/out/omc --out build/omega-diffusion/omega-omav-tool < build/omega-diffusion/omega-omav-tool.om
chmod 755 build/omega-diffusion/omega-omav-tool
```

Commands (multi-GiB streaming `< 48 MiB` RAM for `verify`, `inspect`, `concat`/`assemble`, `upfps`, `export-raw`, `export-wav`):
- `omega-omav-tool inspect <file.omav>`: streaming inspection of geometry, Merkle roots, provenance, per-frame PTS/motion/bitplane bit-densities, audio stats, and edit log.
- `omega-omav-tool inspect-json <file.omav>`: streaming JSON summary for Showcase Theater and tooling.
- `omega-omav-tool verify <file.omav>`: streaming O(1)-RAM verification of every SHA-256 leaf and Merkle root (`exit 0` on PASS, non-zero on tamper).
- `omega-omav-tool concat [--xfade-ms <ms>] <out.omav> <in1.omav> <in2.omav> [...]` (alias `assemble`): streams `1..256` verified chapters into one unified `.omav` master (`<= 16,384` frames) with exact cumulative rational PTS, zero-drift equal-power cosine/sine 48 kHz audio crossfade at chapter seams, and a unified SHA-256 Merkle root.
- `omega-omav-tool upfps <in.omav> <out.omav> <target_fps>`: Pure-OM-2 3-level hierarchical bidirectional block-matching + half-pixel refinement + 5-tap vector median + forward-backward occlusion-aware optical-flow synthesizer (`30->60`, `24->60`, scene-cut guarded, preserving native keyframes bit-exact and locking 48 kHz audio samples with zero drift).
- `omega-omav-tool bit-flip <in.omav> <out.omav> <frame> <x> <y> <ch> <bit>`
- `omega-omav-tool bitplane <in.omav> <out.omav> <frame> <ch> <bit> <zero|one|invert>`
- `omega-omav-tool region <in.omav> <out.omav> <frame> <ch> <bit> <x0> <y0> <x1> <y1> <zero|one|invert>`
- `omega-omav-tool tune <in.omav> <out.omav> <frame> <ch> <mask> <gain_q12> <bias> <bake01>`
- `omega-omav-tool slowmo-ramp <in.omav> <out.omav> <f_start> <f_end> <peak_x100>`
- `omega-omav-tool audio-edit <in.omav> <out.omav> <sample_idx> <ch> <val_s16>`
- `omega-omav-tool diff <file.omav> <frame_a> <frame_b>`
- `omega-omav-tool export-ppm <file.omav> <frame> <out.ppm> [apply_tune_01]`
- `omega-omav-tool export-raw <file.omav> <out.rgb|->`: single-pass streaming lossless RGB24/RGB48 export (`-` streams directly to stdout for `ffmpeg -f rawvideo -pix_fmt rgb24 -s WxH -r FPS -i -`).
- `omega-omav-tool export-wav <file.omav> <out.wav>`: streaming lossless WAV export.
