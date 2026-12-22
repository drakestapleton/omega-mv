#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# Build pure seeded OM-2 Rung 1 pipeline harness (zero Python, zero C, zero gcc).
set -eu

ROOT=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
REPO=$(CDPATH= cd -- "$ROOT/../.." && pwd)
BUILD="${R1_BUILD_DIR:-$ROOT/build}"
OMC="${OMC:-$REPO/seed/out/omc}"
TARGET_HDR="${R1_TARGET:-}"

[ -x "$OMC" ] || { echo "build.sh: missing executable omc at $OMC" >&2; exit 2; }
[ -f "$REPO/om/sha256/sha256-om2.om" ] || { echo "build.sh: missing sha256-om2.om" >&2; exit 2; }

mkdir -p "$BUILD"
FULL="$BUILD/r1_pipeline.full.om"
OUT="$BUILD/r1_pipeline.tmp"

{
  if [ -n "$TARGET_HDR" ]; then
    printf '%s\n' "$TARGET_HDR"
  fi
  printf 'om2\n'
  sed -e 's/^export fn /fn /' "$REPO/om/sha256/sha256-om2.om" | grep -v '^om2$'
  cat "$ROOT/r1_pipeline.om"
} > "$FULL"

"$OMC" < "$FULL" > "$OUT" 2> "$BUILD/omc.err" || {
  cat "$BUILD/omc.err" >&2
  rm -f "$OUT"
  exit 1
}
chmod 755 "$OUT"
if [ "$(uname -s)" = "Darwin" ] && [ -n "$TARGET_HDR" ]; then
  codesign --force --sign - "$OUT" >/dev/null
fi
mv -f "$OUT" "$BUILD/r1_pipeline"
sha256sum "$BUILD/r1_pipeline" 2>/dev/null || shasum -a 256 "$BUILD/r1_pipeline"
