#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# gpu/m9/pack-m9.sh: Pack Pure-OM-2 M9 (resident + B=1..8 + 128K chunked prefill) bundle for AMD or NVIDIA Hopper.
# Usage: sh gpu/m9/pack-m9.sh amd|nv OUT_DIR
set -eu

if [ "$#" -ne 2 ]; then
  echo "usage: sh gpu/m9/pack-m9.sh amd|nv OUT_DIR" >&2
  exit 2
fi

ARCH=$1
OUT_DIR=$2
HERE=$(CDPATH= cd -- "$(dirname "$0")" && pwd)
ROOT=$(CDPATH= cd -- "$HERE/../.." && pwd)

mkdir -p "$OUT_DIR"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

if [ "$ARCH" = "amd" ]; then
  SESSION_E_ALLOW_DIRTY="${M9_ALLOW_DIRTY:-0}" sh "$ROOT/gpu/amd/session-e/pack.sh" "$work"
  BUNDLE="$OUT_DIR/omega-m9-amd"
  rm -rf "$BUNDLE" "$OUT_DIR/omega-m9-amd.tar.gz"
  mv "$work/amd-session-e-bundle" "$BUNDLE"
  cp "$HERE/run-m9.sh" "$BUNDLE/run-m9.sh"
  chmod 755 "$BUNDLE/run-m9.sh"
  (cd "$BUNDLE" && find . -type f ! -name SHA256SUMS | LC_ALL=C sort | sed 's|^\./||' | xargs sha256sum > SHA256SUMS)
  tar -czf "$OUT_DIR/omega-m9-amd.tar.gz" -C "$OUT_DIR" omega-m9-amd
  sha=$(sha256sum "$OUT_DIR/omega-m9-amd.tar.gz" | awk '{print $1}')
  echo "M9_PACK_AMD=PASS bundle=$OUT_DIR/omega-m9-amd.tar.gz sha256=$sha"
elif [ "$ARCH" = "nv" ]; then
  SESSION_H2_ALLOW_DIRTY="${M9_ALLOW_DIRTY:-0}" sh "$ROOT/gpu/nvidia/hopper/session-h2/pack.sh" "$work"
  BUNDLE="$OUT_DIR/omega-m9-nv"
  rm -rf "$BUNDLE" "$OUT_DIR/omega-m9-nv.tar.gz"
  mv "$work/hopper-session-h2-bundle" "$BUNDLE"
  cp "$HERE/run-m9.sh" "$BUNDLE/run-m9.sh"
  chmod 755 "$BUNDLE/run-m9.sh"
  (cd "$BUNDLE" && find . -type f ! -name SHA256SUMS | LC_ALL=C sort | sed 's|^\./||' | xargs sha256sum > SHA256SUMS)
  tar -czf "$OUT_DIR/omega-m9-nv.tar.gz" -C "$OUT_DIR" omega-m9-nv
  sha=$(sha256sum "$OUT_DIR/omega-m9-nv.tar.gz" | awk '{print $1}')
  echo "M9_PACK_NV=PASS bundle=$OUT_DIR/omega-m9-nv.tar.gz sha256=$sha"
else
  echo "ERR: arch must be amd or nv" >&2
  exit 2
fi
