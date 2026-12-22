#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# Pure Seeded-Omega build script for Meta Muse Glimmer 1.5 SM121 ViT-G/14 Vision Encoder.
# Zero C, zero CUDA, zero Python scaffolding.
set -eu
out=${1:?usage: sh om/gpu/glimmer/vision/build.sh OUTPUT_DIR}
ROOT=$(CDPATH= cd -- "$(dirname "$0")/../../../.." && pwd)
OMC="${OMC:-$ROOT/seed/out/omc}"
cd "$ROOT"
mkdir -p "$out"

# 1. Build standalone E4M3FN + E2M1 LUT generator
"$OMC" < om/gpu/glimmer/vision/lookup_vis.om > "$out/lookup_vis"
chmod 755 "$out/lookup_vis"

# 2. Build static zero-CUDA AArch64 ELF glimmer-vision binary
cat \
  si/directives/om2.om \
  gpu/tile/sha256_dyn.om \
  gpu/tile/sm121_addresses.om \
  gpu/nvidia/native/nvrm/context.om \
  gpu/nvidia/native/blackwell/vector.om \
  gpu/nvidia/native/blackwell/launch.om \
  gpu/nvidia/native/blackwell/batch.om \
  om/encoder/bw_enc_sm121.om \
  om/gpu/glimmer/vision/emit_vis.om \
  om/gpu/glimmer/vision/safetensors_vis.om \
  om/gpu/glimmer/vision/image_io.om \
  om/gpu/glimmer/vision/encode.om \
  om/gpu/glimmer/vision/vision_run.om \
  | "$OMC" > "$out/glimmer-vision"
chmod 755 "$out/glimmer-vision"

# 3. Verify static ELF (if ldd present on Linux) and run host-only SM121 static audit
if command -v ldd >/dev/null 2>&1; then
  ldd "$out/glimmer-vision" 2>&1 || true
fi
"$out/glimmer-vision" --audit
