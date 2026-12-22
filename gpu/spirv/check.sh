#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# gpu/spirv/check.sh -- multi-platform native SPIR-V gate (AArch64 Linux, x86-64 Linux, Apple Silicon macOS).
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
  OMC="$OMC" "$BIN" spirv-check || rc=$?
  exit "$rc"
fi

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
    echo "NOT_RUN spirv-check: unsupported host $HOST" >&2
    exit 2
    ;;
esac

if [ ! -x "$OMC" ]; then
  echo "NOT_RUN spirv-check: cannot execute $OMC" >&2
  exit 2
fi

mkdir -p build
WORK="$ROOT/build/om-spv-chk.$$"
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

FAIL=0
for K in vadd vmul vsub vmax fsum16 rmsnorm gemm16; do
  for E in cl vk; do
    case "$E" in
      vk) TENV="vulkan1.1" ;;
      cl) TENV="opencl2.2" ;;
    esac
    case "$K" in
      fsum16) NIN=1; NWORK=65536; NOUT=65536 ;;
      rmsnorm) NIN=2; NWORK=65536; NOUT=1048576 ;;
      *) NIN=2; NWORK=1048576; NOUT=1048576 ;;
    esac
    "$WORK/emit" "$K" "$E" > "$WORK/cur.spv" || { FAIL=1; continue; }
    "$WORK/val" --target-env "$TENV" "$WORK/cur.spv" >/dev/null || { FAIL=1; continue; }
    "$WORK/emit" "$K" "$E" mutant > "$WORK/cur.mut.spv" || { FAIL=1; continue; }
    if cmp -s "$WORK/cur.spv" "$WORK/cur.mut.spv"; then
      echo "FAIL $K $E mutant matched clean module" >&2
      FAIL=1
      continue
    fi
    if [ "$NIN" -eq 1 ]; then
      "$WORK/conform" in "$K" "$WORK/in0.bin" >/dev/null
      "$WORK/run" "$WORK/cur.spv" "$NWORK" "$NOUT" "$WORK/out.bin" "$WORK/in0.bin" >/dev/null
    else
      "$WORK/conform" in "$K" "$WORK/in0.bin" "$WORK/in1.bin" >/dev/null
      "$WORK/run" "$WORK/cur.spv" "$NWORK" "$NOUT" "$WORK/out.bin" "$WORK/in0.bin" "$WORK/in1.bin" >/dev/null
    fi
    "$WORK/conform" check "$K" "$WORK/out.bin" > "$WORK/cout.txt" || { FAIL=1; continue; }
    SHA=$(sed -n 's/.*sha256=\([0-9a-f]\{64\}\).*/\1/p' "$WORK/cout.txt" | head -n 1)
    echo "PASS $K omega-$E n=$NOUT wrong=0 sha256=$SHA"
    if [ "$K" = "gemm16" ] && [ "$E" = "vk" ]; then
      cp "$WORK/cur.mut.spv" "$WORK/gemm16.vk.mut.spv"
    fi
    if [ "$K" = "rmsnorm" ] && [ "$E" = "vk" ]; then
      cp "$WORK/cur.mut.spv" "$WORK/rmsnorm.vk.mut.spv"
    fi
  done
done

# Negative control 1: bad SPIR-V magic must be rejected by val.om
printf 'BAD!' > "$WORK/bad.spv"
if "$WORK/val" --target-env opencl2.2 "$WORK/bad.spv" >/dev/null 2>&1; then
  echo "FAIL negative control bad.spv accepted" >&2
  FAIL=1
else
  echo "PASS control bad-magic rejected"
fi

# Negative control 2: mutated gemm16 vk must fail conform check
"$WORK/conform" in gemm16 "$WORK/in0.bin" "$WORK/in1.bin" >/dev/null
"$WORK/run" "$WORK/gemm16.vk.mut.spv" 1048576 1048576 "$WORK/out.bin" "$WORK/in0.bin" "$WORK/in1.bin" >/dev/null
if "$WORK/conform" check gemm16 "$WORK/out.bin" >/dev/null 2>&1; then
  echo "FAIL negative control gemm16 mutant passed conform" >&2
  FAIL=1
else
  echo "PASS control gemm16-mutant rejected"
fi

# Negative control 3: mutated rmsnorm vk must fail conform check
"$WORK/conform" in rmsnorm "$WORK/in0.bin" "$WORK/in1.bin" >/dev/null
"$WORK/run" "$WORK/rmsnorm.vk.mut.spv" 65536 1048576 "$WORK/out.bin" "$WORK/in0.bin" "$WORK/in1.bin" >/dev/null
if "$WORK/conform" check rmsnorm "$WORK/out.bin" >/dev/null 2>&1; then
  echo "FAIL negative control rmsnorm mutant passed conform" >&2
  FAIL=1
else
  echo "PASS control rmsnorm-mutant rejected"
fi

if [ "$FAIL" -ne 0 ]; then
  echo "SPIRV-CHECK FAIL"
  exit 1
fi
echo "SPIRV-CHECK PASS"
