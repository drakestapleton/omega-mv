#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# Compile Pure Seeded OM-2 programs in bench/maze_race/ with the verified Rung-6 M6 compiler.
# Zero C, zero gcc, zero Python.
# Usage: sh build.sh [--out <bin>] [--target a64macos|a64linux|x86linux] [--src <path.om>] [--omc <path>]
set -eu

DIR="$(cd "$(dirname "$0")" && pwd)"
REPO_ROOT="$(cd "$DIR/../.." && pwd)"
OS="$(uname -s)"
ARCH="$(uname -m)"

TGT=""
OMC="${OMC:-}"
OUT="/tmp/maze-race-bench/omega_maze"
SRC_IN="$DIR/omega_maze.om"

while [ "$#" -gt 0 ]; do
  case "$1" in
    --out) OUT="$2"; shift 2 ;;
    --target) TGT="$2"; shift 2 ;;
    --src) SRC_IN="$2"; shift 2 ;;
    --omc) OMC="$2"; shift 2 ;;
    *) echo "unknown arg: $1" >&2; exit 2 ;;
  esac
done

if [ -z "$TGT" ]; then
  if [ "$OS" = "Darwin" ]; then
    TGT="a64macos"
  elif [ "$OS" = "Linux" ] && [ "$ARCH" = "aarch64" ]; then
    TGT="a64linux"
  elif [ "$OS" = "Linux" ] && [ "$ARCH" = "x86_64" ]; then
    TGT="x86linux"
  else
    echo "unsupported host $OS/$ARCH; pass --target explicitly" >&2
    exit 2
  fi
fi

if [ -z "$OMC" ]; then
  case "$TGT" in
    a64macos) OMC="$REPO_ROOT/seed/out/omc-macos" ;;
    a64linux) OMC="$REPO_ROOT/seed/out/omc" ;;
    x86linux) OMC="$REPO_ROOT/seed/out/omc-x86_64" ;;
    *) echo "unknown target: $TGT" >&2; exit 2 ;;
  esac
fi

mkdir -p "$(dirname "$OUT")"
TMP="$(mktemp -d "${TMPDIR:-/tmp}/omega_maze_build.XXXXXX")"
trap 'rm -rf "$TMP"' EXIT INT TERM

FULL="$TMP/full.om"
{
  echo "target $TGT"
  echo "om2"
  cat "$SRC_IN"
} > "$FULL"

OMC_DIAGNOSTICS=2 "$OMC" < "$FULL" > "$OUT.tmp"
chmod +x "$OUT.tmp"
if [ "$TGT" = "a64macos" ] && command -v codesign >/dev/null 2>&1; then
  codesign -s - -f "$OUT.tmp" >/dev/null 2>&1
fi
mv -f "$OUT.tmp" "$OUT"
echo "BUILT $OUT (target=$TGT src=$SRC_IN omc=$OMC)"
