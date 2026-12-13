#!/bin/sh
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
# gpu/h2h/pack-h2h.sh: Pack Pure-OM-2 + H2H runner bundle for AMD MI325X or NVIDIA H200/H100.
# Usage: sh gpu/h2h/pack-h2h.sh amd|nv OUT_DIR
set -eu

if [ "$#" -ne 2 ]; then
  echo "usage: sh gpu/h2h/pack-h2h.sh amd|nv OUT_DIR" >&2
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
  SESSION_E_ALLOW_DIRTY="${H2H_ALLOW_DIRTY:-0}" sh "$ROOT/gpu/amd/session-e/pack.sh" "$work"
  BUNDLE="$OUT_DIR/omega-h2h-amd"
  rm -rf "$BUNDLE" "$OUT_DIR/omega-h2h-amd.tar.gz"
  mv "$work/amd-session-e-bundle" "$BUNDLE"
  cp "$HERE/run-h2h.sh" "$BUNDLE/run-h2h.sh"
  chmod 755 "$BUNDLE/run-h2h.sh"
  (cd "$BUNDLE" && find . -type f ! -name SHA256SUMS | LC_ALL=C sort | sed 's|^\./||' | xargs sha256sum > SHA256SUMS)
  tar -czf "$OUT_DIR/omega-h2h-amd.tar.gz" -C "$OUT_DIR" omega-h2h-amd
  sha=$(sha256sum "$OUT_DIR/omega-h2h-amd.tar.gz" | awk '{print $1}')
  echo "H2H_PACK_AMD=PASS bundle=$OUT_DIR/omega-h2h-amd.tar.gz sha256=$sha"
elif [ "$ARCH" = "nv" ]; then
  SESSION_H2_ALLOW_DIRTY="${H2H_ALLOW_DIRTY:-0}" sh "$ROOT/gpu/nvidia/hopper/session-h2/pack.sh" "$work"
  BUNDLE="$OUT_DIR/omega-h2h-nv"
  rm -rf "$BUNDLE" "$OUT_DIR/omega-h2h-nv.tar.gz"
  mv "$work/hopper-session-h2-bundle" "$BUNDLE"
  cp "$HERE/run-h2h.sh" "$BUNDLE/run-h2h.sh"
  chmod 755 "$BUNDLE/run-h2h.sh"
  (cd "$BUNDLE" && find . -type f ! -name SHA256SUMS | LC_ALL=C sort | sed 's|^\./||' | xargs sha256sum > SHA256SUMS)
  tar -czf "$OUT_DIR/omega-h2h-nv.tar.gz" -C "$OUT_DIR" omega-h2h-nv
  sha=$(sha256sum "$OUT_DIR/omega-h2h-nv.tar.gz" | awk '{print $1}')
  echo "H2H_PACK_NV=PASS bundle=$OUT_DIR/omega-h2h-nv.tar.gz sha256=$sha"
else
  echo "ERR: arch must be amd or nv" >&2
  exit 2
fi
