#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# Compose and compile Pure Seeded OM-2 gpu/tile/rsi/tile_rsi_search on DGX Spark.
# Leaves immutable evidence-pinned gpu/tile/{hole_synth,word_replay,run_gb10,check_hole_gb10}.om untouched.
set -eu

REPO="${1:-/home/drakestapleton/omega-mv}"
OUT_OM="${2:-/home/drakestapleton/work/tile-rsi-live/tile_rsi_composed.om}"
OUT_BIN="${3:-/home/drakestapleton/work/tile-rsi-live/bin/tile_rsi_search}"
SELF_DIR="$(cd "$(dirname "$0")" && pwd)"
OMC="$REPO/seed/out/omc"

mkdir -p "$(dirname "$OUT_OM")" "$(dirname "$OUT_BIN")"

{
  cat "$REPO/si/directives/om2.om"
  for u in $(cat "$REPO/gpu/tile/compiler.units"); do
    cat "$REPO/$u"
  done
  cat "$REPO/gpu/tile/hole_synth.om"
  # Extract 5-way prologue check into a helper so current regalloc compiles word_replay.om cleanly.
  awk '
    /^fn wrDecodeSm121 / {
      print "fn tr_wr_is_prol opc ulong to bool"
      print "  if eq opc 0x919"
      print "    ret true"
      print "  end"
      print "  if eq opc 0xb82"
      print "    ret true"
      print "  end"
      print "  if eq opc 0x7ac"
      print "    ret true"
      print "  end"
      print "  if eq opc 0x20c"
      print "    ret true"
      print "  end"
      print "  ret eq opc 0x825"
      print "end"
    }
    /if or eq opc 0x919 or eq opc 0xb82 or eq opc 0x7ac or eq opc 0x20c eq opc 0x825/ {
      print "      if tr_wr_is_prol opc"
      next
    }
    { print }
  ' "$REPO/gpu/tile/word_replay.om"
  cat "$REPO/gpu/nvidia/native/nvrm/context.om"
  cat "$REPO/gpu/nvidia/native/blackwell/vector.om"
  cat "$REPO/gpu/nvidia/native/blackwell/launch.om"
  cat "$REPO/gpu/nvidia/native/blackwell/batch.om"
  sed '/^fn main /,$d' "$REPO/gpu/tile/run_gb10.om"
  sed '/^fn main /,$d' "$REPO/gpu/tile/check_hole_gb10.om"
  cat "$SELF_DIR/tile_rsi_search.om"
} > "$OUT_OM"

"$OMC" < "$OUT_OM" > "${OUT_BIN}.tmp" 2> "${OUT_BIN}.err" || {
  cat "${OUT_BIN}.err" >&2
  exit 1
}
rm -f "${OUT_BIN}.err"
chmod +x "${OUT_BIN}.tmp"
mv -f "${OUT_BIN}.tmp" "$OUT_BIN"
