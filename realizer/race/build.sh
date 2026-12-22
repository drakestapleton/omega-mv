#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# realizer/race/build.sh
# Builds pure seeded OM-2 Rung 2 split-class racing harness (zero Python/C/gcc).
set -eu

ROOT=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
REPO=$(CDPATH= cd -- "$ROOT/../.." && pwd)
BUILD="${RACE_BUILD_DIR:-$ROOT/build}"
OMC="${OMC:-$REPO/seed/out/omc}"
TARGET_HDR="${RACE_TARGET:-}"

[ -x "$OMC" ] || { echo "build.sh: missing executable omc at $OMC" >&2; exit 2; }

mkdir -p "$BUILD"
FULL="$BUILD/race_harness.full.om"
OUT="$BUILD/race_harness.tmp"

{
  if [ -n "$TARGET_HDR" ]; then
    printf '%s\n' "$TARGET_HDR"
  fi
  printf 'om2\n'
  sed -e 's/^export fn /fn /' -e 's/\bfinish\b/sha_finish/g' -e 's/\biv\b/sha_iv/g' \
    "$REPO/om/sha256/sha256-om2.om" | grep -v '^om2$'
  cat "$ROOT/race_matvec.om" \
      "$ROOT/race_cortex_scan.om" \
      "$ROOT/race_harness.om"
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
mv -f "$OUT" "$BUILD/race_harness"
sha256sum "$BUILD/race_harness" 2>/dev/null || shasum -a 256 "$BUILD/race_harness"
