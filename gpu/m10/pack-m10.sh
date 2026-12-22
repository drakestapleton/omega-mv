#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# gpu/m10/pack-m10.sh: Pack Pure-OM-2 M10 Blackwell Ultra B300 (sm_103) bundle.
# Usage: sh gpu/m10/pack-m10.sh OUT_DIR
set -eu

if [ "$#" -ne 1 ]; then
  echo "usage: sh gpu/m10/pack-m10.sh OUT_DIR" >&2
  exit 2
fi

OUT_DIR=$1
HERE=$(CDPATH= cd -- "$(dirname "$0")" && pwd)
ROOT=$(CDPATH= cd -- "$HERE/../.." && pwd)
OMC="${OMC:-$ROOT/seed/out/omc}"

mkdir -p "$OUT_DIR"
BUNDLE="$OUT_DIR/omega-m10-b300"
rm -rf "$BUNDLE" "$OUT_DIR/omega-m10-b300.tar.gz"
mkdir -p "$BUNDLE/bin"

# 1. Build static b300-bringup-x86
{
  printf 'target x86linux\nom2\n'
  cat "$ROOT/gpu/nvidia/blackwell/context.om" \
      "$ROOT/gpu/nvidia/blackwell/qmd.om" \
      "$ROOT/gpu/nvidia/blackwell/sm103_enc.om" \
      "$ROOT/gpu/nvidia/blackwell/b300_bringup.om"
} | "$OMC" > "$BUNDLE/bin/b300-bringup-x86"
chmod 755 "$BUNDLE/bin/b300-bringup-x86"

# 2. Build static launch-b300-x86 (and alias as launch-nv-x86 for omega-serve-nv + run-m9.sh)
{
  printf 'target x86linux\nom2\n'
  grep -h -vE '^(target x86linux|om2)$' \
    "$ROOT/gpu/nvidia/blackwell/context.om" \
    "$ROOT/gpu/nvidia/blackwell/qmd.om" \
    "$ROOT/gpu/nvidia/blackwell/infer/sm103_q38_k1.om" \
    "$ROOT/gpu/nvidia/blackwell/infer/sm103_q38_k2.om" \
    "$ROOT/gpu/nvidia/blackwell/infer/sm103_q38_k3.om" \
    "$ROOT/gpu/nvidia/blackwell/infer/sm103_q38_v2_k1.om" \
    "$ROOT/gpu/nvidia/blackwell/infer/sm103_q38_v2_k2.om" \
    "$ROOT/gpu/nvidia/blackwell/infer/sm103_q38_v2_k3.om" \
    "$ROOT/gpu/nvidia/blackwell/infer/sm103_q38_v2_k4.om" \
    "$ROOT/gpu/nvidia/blackwell/infer/sm103_q38_v3_chunk.om" \
    "$ROOT/gpu/nvidia/blackwell/infer/sm103_q38_table.om" \
    "$ROOT/gpu/nvidia/blackwell/infer/launch_b300.om"
} | "$OMC" > "$BUNDLE/bin/launch-b300-x86"
chmod 755 "$BUNDLE/bin/launch-b300-x86"
cp "$BUNDLE/bin/launch-b300-x86" "$BUNDLE/bin/launch-nv-x86"
chmod 755 "$BUNDLE/bin/launch-nv-x86"

# 3. Build static omega-serve-nv and emit-plan-x86
{
  printf 'target x86linux\nom2\n'
  grep -h -vE '^(target x86linux|om2)$' "$ROOT/gpu/nvidia/hopper/serve/omega_serve_nv.om"
} | "$OMC" > "$BUNDLE/bin/omega-serve-nv"
chmod 755 "$BUNDLE/bin/omega-serve-nv"

{
  printf 'target x86linux\n'
  cat "$ROOT/gpu/amd/plan-gen/emit_plan.om"
} | "$OMC" > "$BUNDLE/bin/emit-plan-x86"
chmod 755 "$BUNDLE/bin/emit-plan-x86"

for bin in b300-bringup-x86 launch-b300-x86 launch-nv-x86 omega-serve-nv emit-plan-x86; do
  if readelf -d "$BUNDLE/bin/$bin" 2>/dev/null | grep -q 'NEEDED'; then
    echo "FAIL: $bin has dynamic NEEDED entries" >&2
    exit 1
  fi
done

cp "$HERE/run-m10a.sh" "$BUNDLE/run-m10a.sh"
cp "$ROOT/gpu/m9/run-m9.sh" "$BUNDLE/run-m10b.sh"
chmod 755 "$BUNDLE/run-m10a.sh" "$BUNDLE/run-m10b.sh"

(cd "$BUNDLE" && find . -type f ! -name SHA256SUMS | LC_ALL=C sort | sed 's|^\./||' | xargs sha256sum > SHA256SUMS)
tar -czf "$OUT_DIR/omega-m10-b300.tar.gz" -C "$OUT_DIR" omega-m10-b300
sha=$(sha256sum "$OUT_DIR/omega-m10-b300.tar.gz" | awk '{print $1}')
echo "M10_PACK_B300=PASS bundle=$OUT_DIR/omega-m10-b300.tar.gz sha256=$sha"
