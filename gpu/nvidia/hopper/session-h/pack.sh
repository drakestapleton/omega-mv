#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# gpu/nvidia/hopper/session-h/pack.sh: Build self-contained zero-build-on-target H100 Session H bundle.
set -eu
ROOT=$(CDPATH= cd -- "$(dirname "$0")/../../../.." && pwd)
OMC="${OMC:-$ROOT/seed/out/omc}"
OUT_DIR=${1:?usage: sh gpu/nvidia/hopper/session-h/pack.sh OUTPUT_DIR}
work=$(mktemp -d /tmp/h100-pack.XXXXXX)
trap 'rm -rf "$work"' EXIT

BUNDLE="$OUT_DIR/bundle"
rm -rf "$BUNDLE"
mkdir -p "$BUNDLE/bin" "$OUT_DIR"

{
  printf 'target x86linux\nom2\n'
  cat "$ROOT/gpu/nvidia/hopper/context.om" \
      "$ROOT/gpu/nvidia/hopper/qmd.om" \
      "$ROOT/gpu/nvidia/hopper/sm90_enc.om" \
      "$ROOT/gpu/nvidia/hopper/h100_bringup.om"
} > "$work/h100_bringup_all.om"

"$OMC" < "$work/h100_bringup_all.om" > "$BUNDLE/bin/h100-bringup-x86"
chmod 755 "$BUNDLE/bin/h100-bringup-x86"

cp "$ROOT/gpu/nvidia/hopper/session-h/run-session-h.sh" "$BUNDLE/run-session-h.sh"
chmod 755 "$BUNDLE/run-session-h.sh"

(cd "$BUNDLE" && find bin run-session-h.sh -type f | sort | xargs sha256sum > SHA256SUMS)
tar -czf "$OUT_DIR/h100-session-h-bundle.tar.gz" -C "$BUNDLE" .

bsha=$(sha256sum "$OUT_DIR/h100-session-h-bundle.tar.gz" | awk '{print $1}')
echo "PACK_SESSION_H=PASS bundle=$OUT_DIR/h100-session-h-bundle.tar.gz sha256=$bsha"
