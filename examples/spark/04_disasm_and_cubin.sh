#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# examples/spark/04_disasm_and_cubin.sh: Pure Seeded Omega SM121 SASS emit,
# built-in disassembler, and ELF64 cubin packing walkthrough using only omc.
#
# Host-only (works on Linux aarch64, Apple Silicon macOS arm64, or Linux x86-64;
# does not open any GPU device).
#
# Usage:
#   sh examples/spark/04_disasm_and_cubin.sh [path/to/omc]
set -eu

ROOT=$(CDPATH= cd -- "$(dirname "$0")/../.." && pwd)
OS=$(uname -s)
ARCH=$(uname -m)

OMC="${1:-}"
if [ -z "$OMC" ]; then
  if [ "$OS" = "Darwin" ] && [ -x "$ROOT/seed/out/omc-macos" ]; then
    OMC="$ROOT/seed/out/omc-macos"
  elif [ "$OS" = "Linux" ] && [ "$ARCH" = "x86_64" ] && [ -x "$ROOT/seed/out/omc-x86_64" ]; then
    OMC="$ROOT/seed/out/omc-x86_64"
  else
    OMC="$ROOT/seed/out/omc"
  fi
fi

case "$OMC" in
  /*) ;;
  *) OMC="$PWD/$OMC" ;;
esac

if [ ! -x "$OMC" ]; then
  echo "SPARK_EX04 FAIL missing executable compiler: $OMC" >&2
  exit 2
fi

TMP=$(mktemp -d "${TMPDIR:-/tmp}/spark-ex04.XXXXXX")
trap 'rm -rf "$TMP"' EXIT INT TERM

echo "=== [1/4] Emit raw 128-bit SM121 SASS (rope_f32) with omc --target sm121 ==="
"$OMC" --target sm121 --op rope_f32 --out "$TMP/rope_f32.sass" < /dev/null
SASS_BYTES=$(wc -c < "$TMP/rope_f32.sass" | tr -d ' ')
[ "$SASS_BYTES" -gt 0 ] || { echo "SPARK_EX04 FAIL empty SASS output" >&2; exit 1; }
[ $((SASS_BYTES % 16)) -eq 0 ] || { echo "SPARK_EX04 FAIL misaligned SASS size=$SASS_BYTES" >&2; exit 1; }
echo "  emitted $TMP/rope_f32.sass (${SASS_BYTES} bytes, $((SASS_BYTES / 16)) instructions)"

echo "=== [2/4] Disassemble SM121 SASS with omc --disasm sm121 ==="
"$OMC" --disasm sm121 < "$TMP/rope_f32.sass" > "$TMP/rope_f32.dis"
head -n 12 "$TMP/rope_f32.dis"
echo "  ..."
tail -n 4 "$TMP/rope_f32.dis"
if grep -q '?? 0x' "$TMP/rope_f32.dis"; then
  echo "SPARK_EX04 FAIL unknown opcode in rope_f32 disassembly" >&2
  exit 1
fi

echo "=== [3/4] Disassemble with 128-bit word pairs (omc --disasm sm121 --pairs) ==="
"$OMC" --disasm sm121 --pairs < "$TMP/rope_f32.sass" > "$TMP/rope_f32.pairs.dis"
head -n 8 "$TMP/rope_f32.pairs.dis"
if grep -q '?? 0x' "$TMP/rope_f32.pairs.dis"; then
  echo "SPARK_EX04 FAIL unknown opcode in --pairs disassembly" >&2
  exit 1
fi

echo "=== [4/4] Pack ELF64 EM_CUDA sm_121 cubin (omc --target sm121 --cubin) ==="
"$OMC" --target sm121 --op rope_f32 --cubin --fn spark_rope_f32 --out "$TMP/rope_f32.cubin" < /dev/null
CUBIN_BYTES=$(wc -c < "$TMP/rope_f32.cubin" | tr -d ' ')
[ "$CUBIN_BYTES" -ge 1024 ] || { echo "SPARK_EX04 FAIL cubin too small ($CUBIN_BYTES B)" >&2; exit 1; }

# Verify ELF64 magic (7f 45 4c 46 02 01 01 41), e_machine=190 (be 00), .text.spark_rope_f32, .note.nv.tkinfo
HDR_HEX=$(od -An -tx1 -N 20 "$TMP/rope_f32.cubin" | tr -s ' \n' ' ' | sed 's/^ //; s/ $//')
case "$HDR_HEX" in
  "7f 45 4c 46 02 01 01 41 08 00 00 00 00 00 00 00 02 00 be 00") ;;
  *)
    echo "SPARK_EX04 FAIL unexpected cubin ELF64 header: $HDR_HEX" >&2
    exit 1
    ;;
esac
LC_ALL=C grep -q -a -F '.text.spark_rope_f32' "$TMP/rope_f32.cubin" \
  || { echo "SPARK_EX04 FAIL missing .text.spark_rope_f32 section" >&2; exit 1; }
LC_ALL=C grep -q -a -F '.note.nv.tkinfo' "$TMP/rope_f32.cubin" \
  || { echo "SPARK_EX04 FAIL missing .note.nv.tkinfo section" >&2; exit 1; }

echo "  packed $TMP/rope_f32.cubin (${CUBIN_BYTES} bytes, ELF64 EM_CUDA=190 ELFOSABI_NV=0x41 .text.spark_rope_f32 .note.nv.tkinfo)"
echo "SPARK_EX04 PASS sass_bytes=${SASS_BYTES} cubin_bytes=${CUBIN_BYTES} omc=${OMC}"
