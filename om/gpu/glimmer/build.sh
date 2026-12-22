#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# Pure seeded-Omega build & static SM121 audit for Meta Muse Glimmer 1.5 (30B NVFP4).
# Zero C, zero CUDA, zero Python. Compiles directly via seed/out/omc.
set -eu
out=${1:?usage: sh om/gpu/glimmer/build.sh OUTPUT_DIR}
ROOT=$(CDPATH= cd -- "$(dirname "$0")/../../.." && pwd)
OMC="${OMC:-$ROOT/seed/out/omc}"
cd "$ROOT"
mkdir -p "$out" "$ROOT/build/glimmer-tmp"
TMP="$ROOT/build/glimmer-tmp"
trap 'rm -rf "$TMP"' EXIT

# 1. Build lookup table generator & emit decode.f32le (1088 B: 256 E4M3FN + 16 E2M1)
"$OMC" < om/gpu/glimmer/lookup.om > "$TMP/lookup"
chmod 755 "$TMP/lookup"
"$TMP/lookup" > "$out/decode.f32le"

# 2. Build static zero-CUDA AArch64 ELF glimmer-native (with embedded sm121_addresses.om auditor)
{
  printf 'om2\n'
  cat gpu/tile/sha256_dyn.om
  cat gpu/tile/sm121_addresses.om
  cat gpu/nvidia/native/nvrm/context.om
  cat gpu/nvidia/native/blackwell/vector.om
  cat gpu/nvidia/native/blackwell/launch.om
  cat gpu/nvidia/native/blackwell/batch.om
  cat om/encoder/bw_enc_sm121.om
  cat om/gpu/glimmer/emit.om
  cat om/gpu/glimmer/emit_fast.om
  cat om/gpu/glimmer/native_run.om
} > "$TMP/glimmer-native.om"
"$OMC" < "$TMP/glimmer-native.om" > "$out/glimmer-native"
chmod 755 "$out/glimmer-native"

# 3. Verify static ELF (zero dynamic libraries / zero libcuda.so.1) on Linux
if command -v ldd >/dev/null 2>&1; then
  if ldd "$out/glimmer-native" 2>&1 | grep -qv "not a dynamic executable\|statically linked"; then
    echo "FAIL: glimmer-native is not a static executable" >&2
    ldd "$out/glimmer-native" >&2
    exit 1
  fi
fi

# 4. Run CPU-only static SM121 SASS audit (sm121_addresses.om 0 hazards, <= R61, 6-cycle ALU floor)
"$out/glimmer-native" --audit

# 5. Pack .cubin images via pure seeded-Omega seed/kflow/kpack.om
"$OMC" < seed/kflow/kpack.om > "$TMP/kpack"
chmod 755 "$TMP/kpack"
while read -r kind name regs smem args; do
  [ -n "$kind" ] || continue
  "$out/glimmer-native" --emit-fast "$kind" > "$TMP/$name.bin"
  # shellcheck disable=SC2086
  "$TMP/kpack" 121-tk "$name" "$TMP/$name.bin" "$out/$name.cubin" "$regs" "$smem" $args
done < om/gpu/glimmer/kernels.list

# 6. Build static zero-CUDA AArch64 ELF glimmer-decode (52-layer real-weight text decoder)
{
  printf 'om2\n'
  cat gpu/tile/sha256_dyn.om
  cat gpu/tile/sm121_addresses.om
  cat gpu/nvidia/native/nvrm/context.om
  cat gpu/nvidia/native/blackwell/vector.om
  cat gpu/nvidia/native/blackwell/launch.om
  cat gpu/nvidia/native/blackwell/batch.om
  cat om/encoder/bw_enc_sm121.om
  cat om/gpu/glimmer/emit_fast.om
  cat om/gpu/glimmer/decoder/safetensors.om
  cat om/gpu/glimmer/decoder/tokenizer.om
  cat om/gpu/glimmer/decoder/decode.om
  cat om/gpu/glimmer/decoder/decode-cli.om
} > "$TMP/glimmer-decode.om"
"$OMC" < "$TMP/glimmer-decode.om" > "$out/glimmer-decode"
chmod 755 "$out/glimmer-decode"

if command -v ldd >/dev/null 2>&1; then
  if ldd "$out/glimmer-decode" 2>&1 | grep -qv "not a dynamic executable\|statically linked"; then
    echo "FAIL: glimmer-decode is not a static executable" >&2
    ldd "$out/glimmer-decode" >&2
    exit 1
  fi
fi

# 7. Build static zero-CUDA AArch64 ELF glimmer-vision (50-layer ViT-G/14 vision encoder)
"$OMC" < om/gpu/glimmer/vision/lookup_vis.om > "$out/lookup_vis"
chmod 755 "$out/lookup_vis"
{
  printf 'om2\n'
  cat gpu/tile/sha256_dyn.om
  cat gpu/tile/sm121_addresses.om
  cat gpu/nvidia/native/nvrm/context.om
  cat gpu/nvidia/native/blackwell/vector.om
  cat gpu/nvidia/native/blackwell/launch.om
  cat gpu/nvidia/native/blackwell/batch.om
  cat om/encoder/bw_enc_sm121.om
  cat om/gpu/glimmer/vision/emit_vis.om
  cat om/gpu/glimmer/vision/safetensors_vis.om
  cat om/gpu/glimmer/vision/image_io.om
  cat om/gpu/glimmer/vision/encode.om
  cat om/gpu/glimmer/vision/vision_run.om
} > "$TMP/glimmer-vision.om"
"$OMC" < "$TMP/glimmer-vision.om" > "$out/glimmer-vision"
chmod 755 "$out/glimmer-vision"

if command -v ldd >/dev/null 2>&1; then
  if ldd "$out/glimmer-vision" 2>&1 | grep -qv "not a dynamic executable\|statically linked"; then
    echo "FAIL: glimmer-vision is not a static executable" >&2
    ldd "$out/glimmer-vision" >&2
    exit 1
  fi
fi

# 8. Run CPU-only static SM121 SASS audit on glimmer-vision (12/12 kernels, <= R59, 6-cycle ALU floor)
"$out/glimmer-vision" --audit

echo "PASS glimmer build -> $out (glimmer-native, glimmer-decode, glimmer-vision, decode.f32le, lookup_vis, 9 SM121 .cubins)"
