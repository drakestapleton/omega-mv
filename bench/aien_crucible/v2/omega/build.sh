#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# Build AIEN Crucible v2.0 Pure Seeded Omega reference binary.
# Zero C, zero gcc, zero Python.
# Usage: sh build.sh [--out <bin>] [--target a64macos|a64linux|x86linux] [--mutant M01..M14] [--emit-single <path.om>]
set -eu

DIR="$(cd "$(dirname "$0")" && pwd)"
REPO_ROOT="$(cd "$DIR/../../../.." && pwd)"
OS_U="$(uname -s)"
ARCH_U="$(uname -m)"
case "${OS_U}_${ARCH_U}" in
  Darwin_arm64)  DEF_OMC="$REPO_ROOT/seed/out/omc-macos"; DEF_TGT="a64macos" ;;
  Linux_x86_64)  DEF_OMC="$REPO_ROOT/seed/out/omc-x86_64"; DEF_TGT="x86linux" ;;
  *)             DEF_OMC="$REPO_ROOT/seed/out/omc"; DEF_TGT="a64linux" ;;
esac
[ -x "$DEF_OMC" ] || DEF_OMC="$HOME/.local/bin/omc"
OMC="${OMC:-$DEF_OMC}"
OUT="$DIR/crucible_v2"
TGT="$DEF_TGT"
MUT="NONE"
EMIT_SINGLE=""

while [ "$#" -gt 0 ]; do
  case "$1" in
    --out) OUT="$2"; shift 2 ;;
    --target) TGT="$2"; shift 2 ;;
    --mutant) MUT="$2"; shift 2 ;;
    --emit-single) EMIT_SINGLE="$2"; shift 2 ;;
    --omc) OMC="$2"; shift 2 ;;
    *) echo "unknown arg: $1" >&2; exit 2 ;;
  esac
done

TMP="$(mktemp -d "${TMPDIR:-/tmp}/cruc_v2_om.XXXXXX")"
trap 'rm -rf "$TMP"' EXIT INT TERM

SRC="$TMP/crucible_v2_all.om"
{
  echo "target $TGT"
  echo "om2"
  for m in 01 02 03 04 05 06 07 08 09 10 11 12 13 14; do
    val=0
    if [ "$MUT" = "M$m" ]; then val=1; fi
    echo "const MUT_M$m ulong $val"
  done
  cat "$DIR/01_common.om"
  if [ "$TGT" = "a64macos" ]; then
    cat "$DIR/lib_darwin.om"
  else
    cat "$DIR/lib_linux.om"
  fi
  for f in 02_m01.om 03_m02.om 04_m03.om 05_m04.om 06_m05.om 07_m06.om 08_m07.om 09_m08.om 10_m09.om 11_m10.om 12_m11.om 13_m12.om 14_m13.om 15_m14.om 99_main.om; do
    cat "$DIR/$f"
  done
} > "$SRC"

if [ -n "$EMIT_SINGLE" ]; then
  cp "$SRC" "$EMIT_SINGLE"
fi

OMC_DIAGNOSTICS=2 "$OMC" < "$SRC" > "$OUT.tmp"
chmod +x "$OUT.tmp"
if [ "$TGT" = "a64macos" ] && command -v codesign >/dev/null 2>&1; then
  codesign -s - -f "$OUT.tmp" >/dev/null 2>&1
fi
mv -f "$OUT.tmp" "$OUT"
echo "BUILT $OUT (target=$TGT mutant=$MUT)"
