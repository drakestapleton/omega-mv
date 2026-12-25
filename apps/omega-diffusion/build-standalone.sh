#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# Standalone Pure Seeded Omega build & host-verification script for apps/omega-diffusion.
# Compiles the full Image + HyperLoRA + Video (OMAV01 60fps / LTX-2.3) + 48 kHz Sound
# + Blackwell GB10 (SM121) parity suite using only omc and MIT omega-compiler units.
set -eu

SCRIPT_DIR="$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)"
ROOT="$(CDPATH= cd -- "$SCRIPT_DIR/../.." && pwd)"
DIFF="$ROOT/apps/omega-diffusion"

HOST_M="$(uname -m 2>/dev/null || echo aarch64)"
case "$HOST_M" in
  x86_64|amd64)
    DEFAULT_OMC="seed/out/omc-x86_64"
    ARCH="${ARCH:-x86}"
    TARGET="${TARGET:-x86linux}"
    ;;
  *)
    DEFAULT_OMC="seed/out/omc"
    ARCH="${ARCH:-a64}"
    TARGET="${TARGET:-a64linux}"
    ;;
esac

OMC="${OMC:-$DEFAULT_OMC}"
if [ -x "$OMC" ]; then
  :
elif [ -x "$ROOT/$OMC" ]; then
  OMC="$ROOT/$OMC"
elif command -v "$OMC" >/dev/null 2>&1; then
  OMC="$(command -v "$OMC")"
elif [ -x "$ROOT/seed/out/omc" ]; then
  OMC="$ROOT/seed/out/omc"
elif command -v omc >/dev/null 2>&1; then
  OMC="$(command -v omc)"
else
  printf 'error: omc compiler not found (tried %s, %s/seed/out/omc, and omc on PATH)\n' "$OMC" "$ROOT" >&2
  exit 1
fi

OUT_DIR="${OUT_DIR:-$ROOT/build/omega-diffusion}"
MODE="core"
OFFLINE_ONLY=0
KEEP_OM=0

usage() {
  cat <<EOF
Usage: $0 [--core | --tests | --check] [--offline-only] [--keep-om] [--out DIR]

Builds Pure Seeded Omega diffusion binaries (Image + HyperLoRA + Video/OMAV01 + 48 kHz Sound + GB10 parity)
using only omc and standalone omega-compiler units.

Modes:
  --core          Build core binaries (default):
                    omega-sd-worker, omega-omav-tool,
                    omega-sd-worker-gb10, omega-av-worker-gb10,
                    test_gb10_parity, test_av_gb10_parity
  --tests         Build core binaries plus all host test and GB10 qualification binaries
  --check         Build core + test binaries and run host-only audits & tests (no GPU open)

Options:
  --offline-only  With --check, skip tests that need local model weights on disk
  --keep-om       Keep concatenated intermediate .om files in OUT_DIR
  --out DIR       Output directory (default: \$ROOT/build/omega-diffusion)

Environment overrides:
  OMC     Path to omc compiler (default: seed/out/omc, or omc on PATH)
  ARCH    CPU SIMD flavor: a64 or x86 (default: auto from uname -m)
  TARGET  Host target: a64linux or x86linux (default: auto from uname -m)
  OUT_DIR Output directory (default: \$ROOT/build/omega-diffusion)
EOF
}

while [ "$#" -gt 0 ]; do
  case "$1" in
    --core|core|all) MODE="core" ;;
    --tests|tests) MODE="tests" ;;
    --check|check|--audit|audit) MODE="check" ;;
    --offline-only) OFFLINE_ONLY=1 ;;
    --keep-om) KEEP_OM=1 ;;
    --out)
      shift
      [ "$#" -gt 0 ] || { printf 'error: --out requires a directory\n' >&2; exit 2; }
      OUT_DIR="$1"
      ;;
    -h|--help|help)
      usage
      exit 0
      ;;
    *)
      printf 'error: unknown option: %s\n' "$1" >&2
      usage >&2
      exit 2
      ;;
  esac
  shift
done

# Verify standalone MIT omega-compiler dependencies are present.
REQ_DEPS="
gpu/tile/sha256_dyn.om
gpu/tile/sm121_addresses.om
om/encoder/bw_enc_sm121.om
gpu/nvidia/native/nvrm/context.om
gpu/nvidia/native/blackwell/vector.om
gpu/nvidia/native/blackwell/launch.om
gpu/nvidia/native/blackwell/batch.om
"
for rel in $REQ_DEPS; do
  if [ ! -r "$ROOT/$rel" ]; then
    printf 'error: missing required standalone unit: %s\n' "$ROOT/$rel" >&2
    exit 1
  fi
done

mkdir -p "$OUT_DIR"
TMP_DIR="$(mktemp -d "${TMPDIR:-/tmp}/omdiff-build.XXXXXX")"
trap 'rm -rf "$TMP_DIR"' EXIT INT TERM

compile_om() {
  tgt="$1"
  name="$2"
  shift 2
  if [ "$KEEP_OM" -eq 1 ]; then
    src_om="$OUT_DIR/${name}.om"
  else
    src_om="$TMP_DIR/${name}.om"
  fi
  bin="$OUT_DIR/$name"
  {
    printf 'target %s\nom2\n' "$tgt"
    grep -hv '^om2$' "$@"
  } > "$src_om"
  "$OMC" --out "$bin" < "$src_om"
  chmod 755 "$bin"
  sz="$(wc -c < "$bin" | tr -d ' ')"
  printf '  [BUILT] %-26s target=%-8s bytes=%s\n' "$name" "$tgt" "$sz"
}

COMMON_GPU_FILES="
$ROOT/gpu/tile/sha256_dyn.om
$ROOT/gpu/tile/sm121_addresses.om
$ROOT/gpu/nvidia/native/nvrm/context.om
$ROOT/gpu/nvidia/native/blackwell/vector.om
$ROOT/gpu/nvidia/native/blackwell/launch.om
$ROOT/gpu/nvidia/native/blackwell/batch.om
$ROOT/om/encoder/bw_enc_sm121.om
$DIFF/src/safetensors.om
$DIFF/src/vae_math.om
$DIFF/gpu/emit_diff_sm121.om
$DIFF/gpu/runtime_gb10.om
"

COMMON_AV_FILES="
$ROOT/gpu/tile/sha256_dyn.om
$ROOT/gpu/tile/sm121_addresses.om
$ROOT/gpu/nvidia/native/nvrm/context.om
$ROOT/gpu/nvidia/native/blackwell/vector.om
$ROOT/gpu/nvidia/native/blackwell/launch.om
$ROOT/gpu/nvidia/native/blackwell/batch.om
$ROOT/om/encoder/bw_enc_sm121.om
$DIFF/gpu/emit_av_sm121.om
$DIFF/gpu/runtime_av_gb10.om
"

printf '=== Omega Diffusion Standalone Build ===\n'
printf '  OMC:     %s\n' "$OMC"
printf '  HOST:    %s (ARCH=%s TARGET=%s)\n' "$HOST_M" "$ARCH" "$TARGET"
printf '  OUT_DIR: %s\n' "$OUT_DIR"

# 1. Core portable CPU + OMAV01 binaries
compile_om "$TARGET" omega-sd-worker \
  "$DIFF/src/hot_bufs.om" \
  "$DIFF/src/png.om" \
  "$DIFF/src/safetensors.om" \
  "$DIFF/src/vae_math.om" \
  "$DIFF/src/lora.om" \
  "$DIFF/src/lora_extract.om" \
  "$DIFF/src/bpe.om" \
  "$DIFF/src/clip.om" \
  "$DIFF/src/clip_simd_${ARCH}.om" \
  "$DIFF/src/unet.om" \
  "$DIFF/src/unet_simd_${ARCH}.om" \
  "$DIFF/src/vae.om" \
  "$DIFF/src/vae_simd_${ARCH}.om" \
  "$DIFF/src/sampler.om" \
  "$DIFF/src/worker.om"

compile_om "$TARGET" omega-omav-tool \
  "$ROOT/gpu/tile/sha256_dyn.om" \
  "$DIFF/src/omav.om" \
  "$DIFF/src/omav_flow.om" \
  "$DIFF/src/omav_tool.om"

# 2. Core Blackwell GB10 (SM121, a64linux) Image + HyperLoRA + Video + 48 kHz Sound + Parity binaries
# shellcheck disable=SC2086
compile_om a64linux test_gb10_parity \
  $COMMON_GPU_FILES \
  "$DIFF/gpu/test_gb10_parity.om"

# shellcheck disable=SC2086
compile_om a64linux omega-sd-worker-gb10 \
  $COMMON_GPU_FILES \
  "$DIFF/src/lora.om" \
  "$DIFF/src/lora_extract.om" \
  "$DIFF/src/bpe.om" \
  "$DIFF/src/png.om" \
  "$DIFF/gpu/lora_gb10.om" \
  "$DIFF/gpu/vae_gb10.om" \
  "$DIFF/gpu/clip_gb10.om" \
  "$DIFF/gpu/adapter_gb10.om" \
  "$DIFF/gpu/unet_gb10.om" \
  "$DIFF/src/sampler.om" \
  "$DIFF/src/worker.om"

# shellcheck disable=SC2086
compile_om a64linux test_av_gb10_parity \
  $COMMON_AV_FILES \
  "$DIFF/gpu/test_av_gb10_parity.om"

# shellcheck disable=SC2086
compile_om a64linux omega-av-worker-gb10 \
  $COMMON_AV_FILES \
  "$DIFF/src/wav.om" \
  "$DIFF/src/mp4_av.om" \
  "$DIFF/src/omav.om" \
  "$DIFF/src/spiece.om" \
  "$DIFF/gpu/weights_av_gb10.om" \
  "$DIFF/gpu/gemma3_gb10.om" \
  "$DIFF/gpu/ltx23_dit_weights.om" \
  "$DIFF/gpu/ltx23_dit_gb10.om" \
  "$DIFF/gpu/ltx23_video_vae_gb10.om" \
  "$DIFF/gpu/ltx23_audio_gb10.om" \
  "$DIFF/gpu/omega_av_worker_gb10.om"

if [ "$MODE" = "tests" ] || [ "$MODE" = "check" ]; then
  printf '=== Building Host Test & GB10 Qualification Suites ===\n'

  compile_om "$TARGET" test_m1 \
    "$DIFF/src/png.om" \
    "$DIFF/src/safetensors.om" \
    "$DIFF/src/vae_math.om" \
    "$DIFF/tests/test_m1.om"

  compile_om "$TARGET" test_m2_vae \
    "$DIFF/src/hot_bufs.om" \
    "$DIFF/src/png.om" \
    "$DIFF/src/safetensors.om" \
    "$DIFF/src/vae_math.om" \
    "$DIFF/src/vae.om" \
    "$DIFF/src/vae_simd_${ARCH}.om" \
    "$DIFF/tests/test_m2_vae.om"

  compile_om "$TARGET" test_m3_clip \
    "$DIFF/src/hot_bufs.om" \
    "$DIFF/src/safetensors.om" \
    "$DIFF/src/vae_math.om" \
    "$DIFF/src/lora.om" \
    "$DIFF/src/bpe.om" \
    "$DIFF/src/clip.om" \
    "$DIFF/src/clip_simd_${ARCH}.om" \
    "$DIFF/tests/test_m3_clip.om"

  compile_om "$TARGET" test_m3_unet \
    "$DIFF/src/hot_bufs.om" \
    "$DIFF/src/safetensors.om" \
    "$DIFF/src/vae_math.om" \
    "$DIFF/src/lora.om" \
    "$DIFF/src/bpe.om" \
    "$DIFF/src/clip.om" \
    "$DIFF/src/clip_simd_${ARCH}.om" \
    "$DIFF/src/unet.om" \
    "$DIFF/src/unet_simd_${ARCH}.om" \
    "$DIFF/tests/test_m3_unet.om"

  compile_om "$TARGET" test_m3_e2e \
    "$DIFF/src/hot_bufs.om" \
    "$DIFF/src/png.om" \
    "$DIFF/src/safetensors.om" \
    "$DIFF/src/vae_math.om" \
    "$DIFF/src/lora.om" \
    "$DIFF/src/bpe.om" \
    "$DIFF/src/clip.om" \
    "$DIFF/src/clip_simd_${ARCH}.om" \
    "$DIFF/src/unet.om" \
    "$DIFF/src/unet_simd_${ARCH}.om" \
    "$DIFF/src/vae.om" \
    "$DIFF/src/vae_simd_${ARCH}.om" \
    "$DIFF/src/sampler.om" \
    "$DIFF/tests/test_m3_e2e.om"

  compile_om "$TARGET" test_lora \
    "$DIFF/src/png.om" \
    "$DIFF/src/safetensors.om" \
    "$DIFF/src/vae_math.om" \
    "$DIFF/src/lora.om" \
    "$DIFF/src/lora_extract.om" \
    "$DIFF/tests/test_lora.om"

  compile_om "$TARGET" test_lora_unet_parity \
    "$DIFF/src/hot_bufs.om" \
    "$DIFF/src/safetensors.om" \
    "$DIFF/src/vae_math.om" \
    "$DIFF/src/lora.om" \
    "$DIFF/src/bpe.om" \
    "$DIFF/src/clip.om" \
    "$DIFF/src/clip_simd_${ARCH}.om" \
    "$DIFF/src/unet.om" \
    "$DIFF/src/unet_simd_${ARCH}.om" \
    "$DIFF/tests/test_lora_unet_parity.om"

  compile_om "$TARGET" test_av_media \
    "$ROOT/gpu/tile/sha256_dyn.om" \
    "$DIFF/src/wav.om" \
    "$DIFF/src/mp4_av.om" \
    "$DIFF/tests/test_av_media.om"

  compile_om "$TARGET" test_omav \
    "$ROOT/gpu/tile/sha256_dyn.om" \
    "$DIFF/src/omav.om" \
    "$DIFF/src/omav_flow.om" \
    "$DIFF/tests/test_omav.om"

  compile_om "$TARGET" test_spiece \
    "$DIFF/src/spiece.om" \
    "$DIFF/tests/test_spiece.om"

  # shellcheck disable=SC2086
  compile_om a64linux test_gb10_vae \
    $COMMON_GPU_FILES \
    "$DIFF/gpu/vae_gb10.om" \
    "$DIFF/gpu/test_gb10_vae.om"

  # shellcheck disable=SC2086
  compile_om a64linux test_gb10_e2e \
    $COMMON_GPU_FILES \
    "$DIFF/src/lora.om" \
    "$DIFF/src/bpe.om" \
    "$DIFF/src/png.om" \
    "$DIFF/gpu/lora_gb10.om" \
    "$DIFF/gpu/vae_gb10.om" \
    "$DIFF/gpu/clip_gb10.om" \
    "$DIFF/gpu/adapter_gb10.om" \
    "$DIFF/gpu/unet_gb10.om" \
    "$DIFF/src/sampler.om" \
    "$DIFF/gpu/test_gb10_e2e.om"

  # shellcheck disable=SC2086
  compile_om a64linux test_gb10_lora \
    $COMMON_GPU_FILES \
    "$DIFF/src/lora.om" \
    "$DIFF/src/bpe.om" \
    "$DIFF/src/png.om" \
    "$DIFF/gpu/lora_gb10.om" \
    "$DIFF/gpu/vae_gb10.om" \
    "$DIFF/gpu/clip_gb10.om" \
    "$DIFF/gpu/adapter_gb10.om" \
    "$DIFF/gpu/unet_gb10.om" \
    "$DIFF/src/sampler.om" \
    "$DIFF/gpu/test_gb10_lora.om"

  # shellcheck disable=SC2086
  compile_om a64linux test_gemma3_parity \
    $COMMON_AV_FILES \
    "$DIFF/src/spiece.om" \
    "$DIFF/gpu/weights_av_gb10.om" \
    "$DIFF/gpu/gemma3_gb10.om" \
    "$DIFF/gpu/test_gemma3_parity.om"

  # shellcheck disable=SC2086
  compile_om a64linux test_dit_smoke \
    $COMMON_AV_FILES \
    "$DIFF/src/spiece.om" \
    "$DIFF/gpu/weights_av_gb10.om" \
    "$DIFF/gpu/gemma3_gb10.om" \
    "$DIFF/gpu/ltx23_dit_weights.om" \
    "$DIFF/gpu/ltx23_dit_gb10.om" \
    "$DIFF/gpu/test_dit_smoke.om"
fi

if [ "$MODE" = "check" ]; then
  printf '=== Running Host-Only Audits & Tests (No GPU Open) ===\n'
  # Run tests with an isolated scratch build/omega-diffusion directory so the repo stays clean.
  mkdir -p "$TMP_DIR/build/omega-diffusion"
  OUT_ABS="$(CDPATH= cd -- "$OUT_DIR" && pwd)"

  (
    cd "$TMP_DIR"

    if [ "$TARGET" = "a64linux" ]; then
      printf -- '--- test_gb10_parity --audit (19 SM121 SDXL+LoRA kernels) ---\n'
      "$OUT_ABS/test_gb10_parity" --audit
      printf -- '--- test_av_gb10_parity --audit (17 SM121 Audio-Video kernels) ---\n'
      "$OUT_ABS/test_av_gb10_parity" --audit
      printf -- '--- omega-av-worker-gb10 --audit, --self-test & CLI/preflight negative controls ---\n'
      "$OUT_ABS/omega-av-worker-gb10" --audit
      "$OUT_ABS/omega-av-worker-gb10" --self-test
      for bad_args in \
        "--verify" \
        "--bogus-flag" \
        "--mode invalid" \
        "--prompt" \
        "--prompt --audit" \
        "--verify --audit" \
        "--width 1024px" \
        "--frames abc" \
        "--seed 0" \
        "--slowmo 1.2.3" \
        "--av-lock 0.0" \
        "--av-lock 1.0bad"; do
        rc=0
        # shellcheck disable=SC2086
        "$OUT_ABS/omega-av-worker-gb10" $bad_args >/dev/null 2>&1 || rc=$?
        if [ "$rc" -ne 2 ]; then
          printf 'FAIL: omega-av-worker-gb10 %s expected rc=2, got rc=%s\n' "$bad_args" "$rc" >&2
          exit 1
        fi
      done
      rc_pre=0
      "$OUT_ABS/omega-av-worker-gb10" --model-dir "$TMP_DIR/missing_models" --mode cinema >/dev/null 2>&1 || rc_pre=$?
      if [ "$rc_pre" -ne 19 ]; then
        printf 'FAIL: omega-av-worker-gb10 missing-asset preflight expected rc=19, got rc=%s\n' "$rc_pre" >&2
        exit 1
      fi
      rc_dit=0
      "$OUT_ABS/test_dit_smoke" "$TMP_DIR/missing_models" >/dev/null 2>&1 || rc_dit=$?
      if [ "$rc_dit" -ne 2 ]; then
        printf 'FAIL: test_dit_smoke missing-asset preflight expected rc=2, got rc=%s\n' "$rc_dit" >&2
        exit 1
      fi
      rc_g3=0
      "$OUT_ABS/test_gemma3_parity" "$TMP_DIR/missing_models" >/dev/null 2>&1 || rc_g3=$?
      if [ "$rc_g3" -ne 2 ]; then
        printf 'FAIL: test_gemma3_parity missing-asset preflight expected rc=2, got rc=%s\n' "$rc_g3" >&2
        exit 1
      fi
      # Directory negative fixtures: S_ISREG pre-GPU preflight MUST reject directories substituted for files!
      mkdir -p \
        "$TMP_DIR/dir_av/gemma_3_12B_it_fp8_scaled.safetensors" \
        "$TMP_DIR/dir_av/ltx-2.3-22b-distilled-fp8.safetensors" \
        "$TMP_DIR/dir_av/ltx-2.3-spatial-upscaler-x2-1.1.safetensors" \
        "$TMP_DIR/dir_av/tokenizer.model" \
        "$TMP_DIR/dir_lora/sdxl-turbo/sd_xl_turbo_1.0_fp16.safetensors" \
        "$TMP_DIR/dir_lora/sdxl-turbo/clip_bpe.bin" \
        "$TMP_DIR/dir_lora/sdxl-loras/watercolor_v1_sdxl.safetensors" \
        "$TMP_DIR/dir_lora/sdxl-loras/cinematic_lighting_slider.safetensors" \
        "$TMP_DIR/dir_lora/sdxl-loras/pixel_art_xl.safetensors" \
        "$TMP_DIR/dir_lora/sdxl-loras/extremely_detailed_slider.safetensors"
      rc_dav=0
      "$OUT_ABS/omega-av-worker-gb10" --model-dir "$TMP_DIR/dir_av" --mode cinema >/dev/null 2>&1 || rc_dav=$?
      if [ "$rc_dav" -ne 19 ]; then
        printf 'FAIL: omega-av-worker-gb10 directory-as-asset expected rc=19, got rc=%s\n' "$rc_dav" >&2
        exit 1
      fi
      rc_ddit=0
      "$OUT_ABS/test_dit_smoke" "$TMP_DIR/dir_av" >/dev/null 2>&1 || rc_ddit=$?
      if [ "$rc_ddit" -ne 2 ]; then
        printf 'FAIL: test_dit_smoke directory-as-asset expected rc=2, got rc=%s\n' "$rc_ddit" >&2
        exit 1
      fi
      rc_dg3=0
      "$OUT_ABS/test_gemma3_parity" "$TMP_DIR/dir_av" >/dev/null 2>&1 || rc_dg3=$?
      if [ "$rc_dg3" -ne 2 ]; then
        printf 'FAIL: test_gemma3_parity directory-as-asset expected rc=2, got rc=%s\n' "$rc_dg3" >&2
        exit 1
      fi
      rc_dlora=0
      "$OUT_ABS/test_gb10_lora" "$TMP_DIR/dir_lora" >/dev/null 2>&1 || rc_dlora=$?
      if [ "$rc_dlora" -ne 3 ]; then
        printf 'FAIL: test_gb10_lora directory-as-asset expected rc=3, got rc=%s\n' "$rc_dlora" >&2
        exit 1
      fi
      # FIFO-without-writer negative fixtures: O_NONBLOCK + fstat S_ISREG MUST reject immediately without blocking!
      mkdir -p "$TMP_DIR/fifo_av" "$TMP_DIR/fifo_lora/sdxl-turbo" "$TMP_DIR/fifo_lora/sdxl-loras"
      mkfifo "$TMP_DIR/fifo_av/gemma_3_12B_it_fp8_scaled.safetensors"
      mkfifo "$TMP_DIR/fifo_av/ltx-2.3-22b-distilled-fp8.safetensors"
      mkfifo "$TMP_DIR/fifo_av/ltx-2.3-spatial-upscaler-x2-1.1.safetensors"
      mkfifo "$TMP_DIR/fifo_av/tokenizer.model"
      mkfifo "$TMP_DIR/fifo_lora/sdxl-turbo/sd_xl_turbo_1.0_fp16.safetensors"
      mkfifo "$TMP_DIR/fifo_lora/sdxl-turbo/clip_bpe.bin"
      mkfifo "$TMP_DIR/fifo_lora/sdxl-loras/watercolor_v1_sdxl.safetensors"
      mkfifo "$TMP_DIR/fifo_lora/sdxl-loras/cinematic_lighting_slider.safetensors"
      mkfifo "$TMP_DIR/fifo_lora/sdxl-loras/pixel_art_xl.safetensors"
      mkfifo "$TMP_DIR/fifo_lora/sdxl-loras/extremely_detailed_slider.safetensors"
      rc_fav=0
      timeout 5s "$OUT_ABS/omega-av-worker-gb10" --model-dir "$TMP_DIR/fifo_av" --mode cinema >/dev/null 2>&1 || rc_fav=$?
      if [ "$rc_fav" -ne 19 ]; then
        printf 'FAIL: omega-av-worker-gb10 fifo-as-asset expected rc=19, got rc=%s\n' "$rc_fav" >&2
        exit 1
      fi
      rc_fdit=0
      timeout 5s "$OUT_ABS/test_dit_smoke" "$TMP_DIR/fifo_av" >/dev/null 2>&1 || rc_fdit=$?
      if [ "$rc_fdit" -ne 2 ]; then
        printf 'FAIL: test_dit_smoke fifo-as-asset expected rc=2, got rc=%s\n' "$rc_fdit" >&2
        exit 1
      fi
      rc_fg3=0
      timeout 5s "$OUT_ABS/test_gemma3_parity" "$TMP_DIR/fifo_av" >/dev/null 2>&1 || rc_fg3=$?
      if [ "$rc_fg3" -ne 2 ]; then
        printf 'FAIL: test_gemma3_parity fifo-as-asset expected rc=2, got rc=%s\n' "$rc_fg3" >&2
        exit 1
      fi
      rc_flora=0
      timeout 5s "$OUT_ABS/test_gb10_lora" "$TMP_DIR/fifo_lora" >/dev/null 2>&1 || rc_flora=$?
      if [ "$rc_flora" -ne 3 ]; then
        printf 'FAIL: test_gb10_lora fifo-as-asset expected rc=3, got rc=%s\n' "$rc_flora" >&2
        exit 1
      fi
      printf 'PASS: omega-av-worker-gb10 CLI (12/12 rc=2) & S_ISREG pre-GPU preflights (missing 3/3 + dir 4/4 + fifo 4/4) verified\n'
    else
      printf '  [NOTE] Skipping a64linux --audit execution on %s host (cross-compiled binaries verified)\n' "$TARGET"
    fi

    printf -- '--- test_lora_unet_parity offline reference-dump controls ---\n'
    rc_nr=0
    "$OUT_ABS/test_lora_unet_parity" "$TMP_DIR/missing_models" "$TMP_DIR/no_gpu_refs" >/dev/null 2>&1 || rc_nr=$?
    if [ "$rc_nr" -ne 3 ]; then
      printf 'FAIL: test_lora_unet_parity missing ref dir expected rc=3 (NOT_RUN), got rc=%s\n' "$rc_nr" >&2
      exit 1
    fi
    mkdir -p "$TMP_DIR/empty_refs"
    rc_emp=0
    "$OUT_ABS/test_lora_unet_parity" "$TMP_DIR/missing_models" "$TMP_DIR/empty_refs" >/dev/null 2>&1 || rc_emp=$?
    if [ "$rc_emp" -ne 3 ]; then
      printf 'FAIL: test_lora_unet_parity empty ref dir expected rc=3 (NOT_RUN), got rc=%s\n' "$rc_emp" >&2
      exit 1
    fi
    rc_fdir=0
    "$OUT_ABS/test_lora_unet_parity" "$TMP_DIR/missing_models" "$DIFF/README.md" >/dev/null 2>&1 || rc_fdir=$?
    if [ "$rc_fdir" -ne 12 ]; then
      printf 'FAIL: test_lora_unet_parity regular-file GPU_REF_DIR expected rc=12 (FAIL), got rc=%s\n' "$rc_fdir" >&2
      exit 1
    fi
    rc_ndir=0
    "$OUT_ABS/test_lora_unet_parity" "$TMP_DIR/missing_models" "$DIFF/README.md/sub" >/dev/null 2>&1 || rc_ndir=$?
    if [ "$rc_ndir" -ne 12 ]; then
      printf 'FAIL: test_lora_unet_parity ENOTDIR GPU_REF_DIR expected rc=12 (FAIL), got rc=%s\n' "$rc_ndir" >&2
      exit 1
    fi
    ln -s "$TMP_DIR/does_not_exist_target" "$TMP_DIR/dangling_ref_dir"
    rc_lnk=0
    "$OUT_ABS/test_lora_unet_parity" "$TMP_DIR/missing_models" "$TMP_DIR/dangling_ref_dir" >/dev/null 2>&1 || rc_lnk=$?
    if [ "$rc_lnk" -ne 12 ]; then
      printf 'FAIL: test_lora_unet_parity dangling-symlink GPU_REF_DIR expected rc=12 (FAIL), got rc=%s\n' "$rc_lnk" >&2
      exit 1
    fi
    if [ "$(id -u)" -ne 0 ]; then
      mkdir -p "$TMP_DIR/eacces_refs"
      dd if=/dev/zero of="$TMP_DIR/eacces_refs/unet16_base_gb10.f32" bs=1 count=4096 2>/dev/null
      chmod 000 "$TMP_DIR/eacces_refs/unet16_base_gb10.f32"
      rc_acc=0
      "$OUT_ABS/test_lora_unet_parity" "$TMP_DIR/missing_models" "$TMP_DIR/eacces_refs" >/dev/null 2>&1 || rc_acc=$?
      chmod 600 "$TMP_DIR/eacces_refs/unet16_base_gb10.f32"
      if [ "$rc_acc" -ne 12 ]; then
        printf 'FAIL: test_lora_unet_parity unreadable ref file expected rc=12 (FAIL), got rc=%s\n' "$rc_acc" >&2
        exit 1
      fi
    fi
    mkdir -p "$TMP_DIR/corrupt_refs"
    printf 'short' > "$TMP_DIR/corrupt_refs/unet16_base_gb10.f32"
    rc_bad=0
    "$OUT_ABS/test_lora_unet_parity" "$TMP_DIR/missing_models" "$TMP_DIR/corrupt_refs" >/dev/null 2>&1 || rc_bad=$?
    if [ "$rc_bad" -ne 11 ]; then
      printf 'FAIL: test_lora_unet_parity corrupt ref dump expected rc=11 (FAIL), got rc=%s\n' "$rc_bad" >&2
      exit 1
    fi
    mkdir -p "$TMP_DIR/dir_ref_file/unet16_base_gb10.f32"
    rc_drf=0
    "$OUT_ABS/test_lora_unet_parity" "$TMP_DIR/missing_models" "$TMP_DIR/dir_ref_file" >/dev/null 2>&1 || rc_drf=$?
    if [ "$rc_drf" -ne 11 ]; then
      printf 'FAIL: test_lora_unet_parity directory ref dump expected rc=11 (FAIL), got rc=%s\n' "$rc_drf" >&2
      exit 1
    fi
    mkdir -p "$TMP_DIR/fifo_ref_file"
    mkfifo "$TMP_DIR/fifo_ref_file/unet16_base_gb10.f32"
    rc_frf=0
    timeout 5s "$OUT_ABS/test_lora_unet_parity" "$TMP_DIR/missing_models" "$TMP_DIR/fifo_ref_file" >/dev/null 2>&1 || rc_frf=$?
    if [ "$rc_frf" -ne 11 ]; then
      printf 'FAIL: test_lora_unet_parity FIFO-without-writer ref dump expected rc=11 (FAIL, nonblocking), got rc=%s\n' "$rc_frf" >&2
      exit 1
    fi
    mkdir -p "$TMP_DIR/partial_2of3_refs"
    dd if=/dev/zero of="$TMP_DIR/partial_2of3_refs/unet16_base_gb10.f32" bs=1 count=4096 2>/dev/null
    dd if=/dev/zero of="$TMP_DIR/partial_2of3_refs/unet16_water_gb10.f32" bs=1 count=4096 2>/dev/null
    rc_p23=0
    "$OUT_ABS/test_lora_unet_parity" "$TMP_DIR/missing_models" "$TMP_DIR/partial_2of3_refs" >/dev/null 2>&1 || rc_p23=$?
    if [ "$rc_p23" -ne 11 ]; then
      printf 'FAIL: test_lora_unet_parity partial 2/3 ref dumps expected rc=11 (FAIL), got rc=%s\n' "$rc_p23" >&2
      exit 1
    fi
    printf 'PASS: test_lora_unet_parity controls verified (absent=3, invalid-dir/access=12, corrupt/dir/fifo/partial=11)\n'

    printf -- '--- test_m3_e2e unit (11 checks: schedules, DPM++ 2M, Catmull-Rom, Scout, oMGa) ---\n'
    "$OUT_ABS/test_m3_e2e" unit

    printf -- '--- test_av_media (7 checks: WAV mastering, MP4-FLAC, video-only, oMGa) ---\n'
    "$OUT_ABS/test_av_media"

    printf -- '--- test_omav (12 checks: OMAV01 bitplane codec, bit edits, concat, upfps 60) ---\n'
    "$OUT_ABS/test_omav"

    if [ "$OFFLINE_ONLY" -eq 0 ]; then
      MODELS_DIR="${MODELS_DIR:-${HOME:-/nonexistent}/models}"
      GPU_REF_DIR="${GPU_REF_DIR:-/tmp/omdiff-gb10-lora}"
      SDXL="$MODELS_DIR/sdxl-turbo/sd_xl_turbo_1.0_fp16.safetensors"
      BPE="$MODELS_DIR/sdxl-turbo/clip_bpe.bin"
      RVIS="$MODELS_DIR/realvisxl-v5-lightning/RealVisXL_V5.0_Lightning_fp16.safetensors"
      LORA_WATER="$MODELS_DIR/sdxl-loras/watercolor_v1_sdxl.safetensors"
      LORA_CIN="$MODELS_DIR/sdxl-loras/cinematic_lighting_slider.safetensors"
      LORA_DET="$MODELS_DIR/sdxl-loras/extremely_detailed_slider.safetensors"
      LORA_PIX="$MODELS_DIR/sdxl-loras/pixel_art_xl.safetensors"
      LORA_DORA="$MODELS_DIR/sdxl-loras/lego_sdxl_dora.safetensors"
      LORA_IKEA="$MODELS_DIR/sdxl-loras/ikea_instructions_xl.safetensors"
      SPIECE="$MODELS_DIR/ltx-2.3-distilled-fp8/tokenizer.model"

      if [ -r "$SDXL" ]; then
        printf -- '--- test_m1 (7 checks incl. SDXL safetensors index) ---\n'
        "$OUT_ABS/test_m1" "$SDXL"
        printf -- '--- test_m2_vae (SDXL VAE 64x64 golden FNV-64 parity) ---\n'
        "$OUT_ABS/test_m2_vae" "$SDXL"
      else
        printf '  [SKIP] test_m1/test_m2_vae (SDXL weights not present under %s)\n' "$MODELS_DIR"
      fi

      if [ -r "$SDXL" ] && [ -r "$BPE" ]; then
        printf -- '--- test_m3_clip (Dual CLIP 586 tensors golden FNV-64 parity) ---\n'
        "$OUT_ABS/test_m3_clip" "$SDXL" "$BPE"
        printf -- '--- test_m3_unet (SDXL UNet 1,680 tensors golden FNV-64 + FreeU + PAG) ---\n'
        "$OUT_ABS/test_m3_unet" "$SDXL" "$BPE"
      else
        printf '  [SKIP] test_m3_clip/test_m3_unet (SDXL weights or clip_bpe.bin not present under %s)\n' "$MODELS_DIR"
      fi

      if [ -r "$SDXL" ] && [ -r "$RVIS" ] && [ -r "$LORA_WATER" ] && [ -r "$LORA_CIN" ] && [ -r "$LORA_DET" ] && [ -r "$LORA_PIX" ] && [ -r "$LORA_DORA" ] && [ -r "$LORA_IKEA" ]; then
        printf -- '--- test_lora (14 checks: HyperLoRA/DoRA/LoHa/LoKr/Tucker/SVD/oMGa) ---\n'
        "$OUT_ABS/test_lora" "$MODELS_DIR"
      else
        printf '  [SKIP] test_lora (required SDXL/RealVisXL/6 LoRA assets not all present under %s)\n' "$MODELS_DIR"
      fi

      if [ -r "$SDXL" ] && [ -r "$BPE" ] && [ -r "$LORA_WATER" ] && [ -r "$LORA_CIN" ]; then
        printf -- '--- test_lora_unet_parity (1,680-tensor CPU-vs-GB10 UNet HyperLoRA parity) ---\n'
        rc_par=0
        "$OUT_ABS/test_lora_unet_parity" "$MODELS_DIR" "$GPU_REF_DIR" || rc_par=$?
        if [ "$rc_par" -eq 0 ]; then
          :
        elif [ "$rc_par" -eq 3 ]; then
          printf '  [SKIP] test_lora_unet_parity (NOT_RUN: all 3 GB10 ref dumps absent under %s)\n' "$GPU_REF_DIR"
        else
          printf 'FAIL: test_lora_unet_parity failed with rc=%s (invalid/corrupt/incomplete GB10 ref dumps or parity/model error under %s)\n' "$rc_par" "$GPU_REF_DIR" >&2
          exit "$rc_par"
        fi
      else
        printf '  [SKIP] test_lora_unet_parity (NOT_RUN: required SDXL/BPE/LoRA models not present under %s)\n' "$MODELS_DIR"
      fi

      if [ -r "$SPIECE" ]; then
        printf -- '--- test_spiece (4 checks: Gemma-3 SentencePiece BPE bit-exact parity) ---\n'
        "$OUT_ABS/test_spiece" "$SPIECE"
      else
        printf '  [SKIP] test_spiece (Gemma-3 tokenizer.model not present under %s)\n' "$MODELS_DIR"
      fi
    fi
  )

  printf '=== HOST_VERIFIED PASS: Omega Diffusion Standalone Check ===\n'
fi

printf 'PASS: build-standalone.sh (%s) complete -> %s\n' "$MODE" "$OUT_DIR"
