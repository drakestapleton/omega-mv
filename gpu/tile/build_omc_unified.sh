#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
set -eu
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
OMC="${OMC:-$ROOT/seed/out/omc}"
OUT="${1:-$ROOT/build/omc-unified}"
mkdir -p "$(dirname "$OUT")"

TARGET_HDR=""
if [ "$(uname -s)" = "Darwin" ]; then
  TARGET_HDR="target a64macos"
  [ -x "$OMC" ] || OMC="$ROOT/seed/out/omc-macos"
fi
[ -x "$OMC" ] || { echo "build_omc_unified.sh: missing omc at $OMC" >&2; exit 2; }

FULL="$(mktemp /tmp/omc_unified_XXXXXX.om)"
trap 'rm -f "$FULL"' EXIT

{
  if [ -n "$TARGET_HDR" ]; then
    printf '%s\n' "$TARGET_HDR"
  fi
  printf 'om2\n'
  # 1. seed/omc/omc.om (exact realizer/build.sh rename set)
  grep -v '^om2$' "$ROOT/seed/omc/omc.om" | perl -pe \
    's/^fn main /fn rz_omc_main /; s/^fn a_rdin /fn omc_a_rdin_orig /; if (!/^(?:note|text) /) { s/\b(at|big|range|ops|om2|blen|tl|nb|nf|ts|e3)\b/omc_$1/g; }'
  # 2. Tile compiler units (rename short names colliding with omc.om symbols/globals/params)
  for u in $(cat "$ROOT/gpu/tile/compiler.units"); do
    perl -pe 'if (!/^(?:note|text) /) { s/\b(kw|cond|blo|rb|NEG|store|wd|cur|nn|nt|rt|mc|tok|line|xe|dead|alloc|back|emit|fail|sbase|xbase)\b/cu_$1/g; }' "$ROOT/$u"
  done
  # 3. Unified dispatcher main
  cat "$ROOT/gpu/tile/omc_unified_main.om"
} > "$FULL"

"$OMC" < "$FULL" > "$OUT.tmp"
chmod 755 "$OUT.tmp"
if [ "$(uname -s)" = "Darwin" ]; then
  codesign --force --sign - "$OUT.tmp" >/dev/null
fi
mv -f "$OUT.tmp" "$OUT"
ls -lh "$OUT"
