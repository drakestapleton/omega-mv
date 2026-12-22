#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# gpu/spirv/omega-run.sh -- multi-platform native SPIR-V runner (AArch64 Linux, x86-64 Linux, Apple Silicon macOS).
# On AArch64 Linux, dispatches through pure seeded-Omega seed/build/gpucoord.om.
# On x86-64 Linux and Apple Silicon macOS, compiles and runs pure seeded-Omega emit/val/run/conform natively.
# Usage: sh gpu/spirv/omega-run.sh vadd|fsum16|gemm16|rmsnorm cl|vk
set -eu
ROOT=$(CDPATH= cd -- "$(dirname "$0")/../.." && pwd)
HOST="$(uname -s)-$(uname -m)"
cd "$ROOT"

if [ "$HOST" = "Linux-aarch64" ]; then
  OMC="${OMC:-$ROOT/seed/out/omc}"
  mkdir -p build
  BIN="$ROOT/build/om-gpucoord.$$"
  trap 'rm -f "$BIN"' EXIT
  cat seed/build/common.om seed/build/gpucoord.om | "$OMC" > "$BIN"
  chmod 755 "$BIN"
  rc=0
  OMC="$OMC" "$BIN" spirv-run "$@" || rc=$?
  exit "$rc"
fi

if [ "$#" -ne 2 ]; then
  echo "usage: omega-run.sh KERNEL ENV" >&2
  exit 2
fi
K="$1"
E="$2"

case "$HOST" in
  Darwin-arm64)
    OMC="${OMC:-$ROOT/seed/out/omc-macos}"
    TARGET_HDR="target a64macos"
    ;;
  Linux-x86_64)
    OMC="${OMC:-$ROOT/seed/out/omc-x86_64}"
    TARGET_HDR="target x86linux"
    ;;
  *)
    echo "NOT_RUN $K: unsupported host $HOST" >&2
    exit 2
    ;;
esac

if [ ! -x "$OMC" ]; then
  echo "NOT_RUN $K: cannot execute $OMC" >&2
  exit 2
fi

mkdir -p build
WORK="$ROOT/build/om-spv-run.$$"
mkdir -p "$WORK"
trap 'rm -rf "$WORK"' EXIT INT TERM

compile_tool() {
  src="$1"
  out="$2"
  { printf '%s\n' "$TARGET_HDR"; cat "$src"; } | "$OMC" > "$out"
  chmod 755 "$out"
}

compile_tool gpu/spirv/emit.om "$WORK/emit"
compile_tool gpu/spirv/val.om "$WORK/val"
compile_tool gpu/spirv/run.om "$WORK/run"
compile_tool gpu/spirv/conform.om "$WORK/conform"

case "$E" in
  vk) TENV="vulkan1.1" ;;
  cl) TENV="opencl2.2" ;;
  *) echo "FAIL $K unknown env $E" >&2; exit 1 ;;
esac

case "$K" in
  fsum16) NIN=1; NWORK=65536; NOUT=65536 ;;
  rmsnorm) NIN=2; NWORK=65536; NOUT=1048576 ;;
  *) NIN=2; NWORK=1048576; NOUT=1048576 ;;
esac

"$WORK/emit" "$K" "$E" > "$WORK/cur.spv"
"$WORK/val" --target-env "$TENV" "$WORK/cur.spv" >/dev/null
if [ "$NIN" -eq 1 ]; then
  "$WORK/conform" in "$K" "$WORK/in0.bin" >/dev/null
  "$WORK/run" "$WORK/cur.spv" "$NWORK" "$NOUT" "$WORK/out.bin" "$WORK/in0.bin" >/dev/null
else
  "$WORK/conform" in "$K" "$WORK/in0.bin" "$WORK/in1.bin" >/dev/null
  "$WORK/run" "$WORK/cur.spv" "$NWORK" "$NOUT" "$WORK/out.bin" "$WORK/in0.bin" "$WORK/in1.bin" >/dev/null
fi
"$WORK/conform" check "$K" "$WORK/out.bin" > "$WORK/cout.txt"
SHA=$(sed -n 's/.*sha256=\([0-9a-f]\{64\}\).*/\1/p' "$WORK/cout.txt" | head -n 1)
if [ -z "$SHA" ]; then
  cat "$WORK/cout.txt" >&2
  echo "FAIL $K omega-$E missing sha256" >&2
  exit 1
fi
echo "PASS $K omega-$E n=$NOUT wrong=0 sha256=$SHA"
