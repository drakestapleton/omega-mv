#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# aienux/pi5/hailo/build-efi.sh: Build deterministic Pure Seeded Omega AArch64 UEFI
# BOOTAA64.EFI image with linear GOP framebuffer and Raspberry Pi 5 AI HAT+ Hailo/PCIe probe.
# Usage: sh aienux/pi5/hailo/build-efi.sh [output_efi_path]

set -eu

if [ "$#" -gt 1 ]; then
  echo "usage: sh aienux/pi5/hailo/build-efi.sh [output_efi_path]" >&2
  exit 2
fi

DIR="$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)"
ROOT="$(CDPATH= cd -- "$DIR/../../.." && pwd)"
OMC="${OMC:-$ROOT/seed/out/omc}"
EFIRT="$ROOT/seed/a64efi/efirt.om"
UNITS="$ROOT/aienux/units.tsv"

if [ ! -x "$OMC" ]; then
  echo "FAIL: missing executable compiler at $OMC" >&2
  exit 2
fi
if [ ! -f "$EFIRT" ] || [ ! -f "$UNITS" ]; then
  echo "FAIL: missing repo UEFI sources ($EFIRT or $UNITS)" >&2
  exit 2
fi

AUTO_OUT=0
if [ "$#" -eq 1 ]; then
  OUT="$1"
  if [ -z "$OUT" ]; then
    echo "FAIL: output path must be non-empty" >&2
    exit 2
  fi
  if [ -d "$OUT" ]; then
    echo "FAIL: output path is a directory: $OUT" >&2
    exit 2
  fi
  if [ -L "$OUT" ]; then
    echo "FAIL: refusing to overwrite symlink output path: $OUT" >&2
    exit 2
  fi
  OUT_DIR="$(dirname -- "$OUT")"
  if [ ! -d "$OUT_DIR" ]; then
    echo "FAIL: output parent directory does not exist: $OUT_DIR" >&2
    exit 2
  fi
else
  AUTO_OUT=1
fi

TMP="$(mktemp -d "${TMPDIR:-/tmp}/aienos-pi5-hailo-build.XXXXXX")"
OUT_STAGE=""
cleanup() {
  if [ -n "$OUT_STAGE" ] && [ -f "$OUT_STAGE" ]; then
    rm -f "$OUT_STAGE"
  fi
  rm -rf "$TMP"
}
trap cleanup EXIT INT TERM

# Verify required anchor lines exist so upstream drift fails closed.
grep -q '^fn efirt ' "$EFIRT" || { echo "FAIL: missing fn efirt anchor in $EFIRT" >&2; exit 2; }
grep -q '^efstart$' "$EFIRT" || { echo "FAIL: missing efstart anchor in $EFIRT" >&2; exit 2; }

ALLEN_UNITS="$(grep '^allen_fw ' "$UNITS" | cut -d' ' -f3-)"
if [ -z "$ALLEN_UNITS" ]; then
  echo "FAIL: allen_fw unit list missing in $UNITS" >&2
  exit 2
fi

SAW_SHOW=0
SAW_MAIN=0
{
  printf 'target a64efi\n'
  sed '/^fn efirt /,$d' "$EFIRT"
  cat "$DIR/gop.om"
  sed -n '/^fn efirt /,$p' "$EFIRT" | sed '/^efstart$/a\
if or eq op 0 eq op 3\
ret pigraphics arg addr n eq op 0\
end'
  cat "$DIR/hailo_parse.om"
  cat "$DIR/hailo_pci.om"
  for f in $ALLEN_UNITS; do
    if [ ! -f "$ROOT/$f" ]; then
      echo "FAIL: missing allen_fw unit $ROOT/$f" >&2
      exit 2
    fi
    case "$f" in
      aienux/allen/look-show.om)
        grep -q '^if stasked$' "$ROOT/$f" || { echo "FAIL: missing if stasked anchor in $f" >&2; exit 2; }
        SAW_SHOW=1
        cat "$DIR/hlbridge.om"
        sed '/^if stasked$/i\
if hlasked\
hmkey 13\
ret\
end' "$ROOT/$f"
        ;;
      aienux/allen/efi-main.om)
        grep -q '^put Es 7 1$' "$ROOT/$f" || { echo "FAIL: missing put Es 7 1 anchor in $f" >&2; exit 2; }
        SAW_MAIN=1
        sed '/^put Es 7 1$/a\
hlprobe\
hlsay' "$ROOT/$f"
        ;;
      *)
        cat "$ROOT/$f"
        ;;
    esac
  done
  if [ "$SAW_SHOW" -ne 1 ] || [ "$SAW_MAIN" -ne 1 ]; then
    echo "FAIL: missing look-show.om or efi-main.om in allen_fw list" >&2
    exit 2
  fi
} > "$TMP/aienos_pi5_hailo.om"

timeout --kill-after=10s 120s "$OMC" < "$TMP/aienos_pi5_hailo.om" > "$TMP/BOOTAA64.EFI"

if [ ! -s "$TMP/BOOTAA64.EFI" ]; then
  echo "FAIL: compiler produced empty EFI output" >&2
  exit 1
fi

# Verify PE/COFF MZ magic (0x4d 0x5a) before publishing output.
MZ_HEX="$(od -An -tx1 -N2 "$TMP/BOOTAA64.EFI" | tr -d ' \n')"
if [ "$MZ_HEX" != "4d5a" ]; then
  echo "FAIL: expected MZ header (4d5a), got $MZ_HEX" >&2
  exit 1
fi

if [ "$AUTO_OUT" -eq 1 ]; then
  DEST_DIR="$(mktemp -d "${TMPDIR:-/tmp}/aienos-pi5-hailo-efi.XXXXXX")"
  OUT="$DEST_DIR/BOOTAA64.EFI"
  cp "$TMP/BOOTAA64.EFI" "$OUT"
  printf '%s\n' "$OUT"
else
  OUT_STAGE="$OUT_DIR/.$(basename -- "$OUT").tmp.$$"
  cp "$TMP/BOOTAA64.EFI" "$OUT_STAGE"
  mv -f "$OUT_STAGE" "$OUT"
  OUT_STAGE=""
fi
