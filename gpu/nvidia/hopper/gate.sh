#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# gpu/nvidia/hopper/gate.sh: Offline gate for Pure-OM-2 NVIDIA H100 (sm_90) Zero-CUDA bring-up.
set -eu
ROOT=$(CDPATH= cd -- "$(dirname "$0")/../../.." && pwd)
OMC="${OMC:-$ROOT/seed/out/omc}"
INSP="${OMEGA_INSPECTOR:-$HOME/.local/bin/omega-inspector}"
NVDISASM="${NVDISASM:-/usr/local/cuda/bin/nvdisasm}"
TMP=$(mktemp -d /tmp/h100-gate.XXXXXX)
trap 'rm -rf "$TMP"' EXIT

echo "[1/5] omega-inspector strict scan (4 .om units)"
for f in context.om qmd.om sm90_enc.om h100_bringup.om; do
  "$INSP" scan --strict "$ROOT/gpu/nvidia/hopper/$f"
done

echo "[2/5] build static x86-64 ELF h100-bringup-x86 (zero libcuda.so)"
{
  printf 'target x86linux\nom2\n'
  cat "$ROOT/gpu/nvidia/hopper/context.om" \
      "$ROOT/gpu/nvidia/hopper/qmd.om" \
      "$ROOT/gpu/nvidia/hopper/sm90_enc.om" \
      "$ROOT/gpu/nvidia/hopper/h100_bringup.om"
} > "$TMP/h100_bringup_all.om"
"$OMC" < "$TMP/h100_bringup_all.om" > "$TMP/h100-bringup-x86"
chmod 755 "$TMP/h100-bringup-x86"

file "$TMP/h100-bringup-x86"
if readelf -d "$TMP/h100-bringup-x86" 2>/dev/null | grep -q 'NEEDED'; then
  echo "FAIL: binary has dynamic NEEDED entries" >&2
  exit 1
fi

echo "[3/5] qemu-x86_64 --dry gate (QMD validation + nonexistent /dev/nvidia unwind + SASS lens)"
qemu-x86_64 "$TMP/h100-bringup-x86" --dry | grep -F "H100_DRY_GATE=PASS"

echo "[4/5] nvdisasm --binary SM90 verification of all 3 emitted kernels"
mkdir -p "$TMP/sass"
qemu-x86_64 "$TMP/h100-bringup-x86" --dump-sass "$TMP/sass" | grep -F "H100_DUMP_SASS=PASS"
for k in vecadd hbm3_copy bf16_gemm; do
  "$NVDISASM" --binary SM90 "$TMP/sass/$k.sass" > "$TMP/sass/$k.dis"
  if grep -qE 'INVALID|\?' "$TMP/sass/$k.dis"; then
    echo "FAIL: invalid opcode in $k.sass" >&2
    exit 1
  fi
  if grep -qE 'c\[0x0\]\[0x(a|82|84|86|88|8c)\]' "$TMP/sass/$k.dis"; then
    echo "FAIL: misaligned/divided c[0x0] offset in $k.sass" >&2
    exit 1
  fi
  grep -q 'EXIT' "$TMP/sass/$k.dis"
done
for off in 0x28 0x208 0x210 0x218 0x220 0x228; do
  grep -qF "c[0x0][$off]" "$TMP/sass/vecadd.dis"
done
for off in 0x28 0x208 0x210 0x218 0x220 0xc; do
  grep -qF "c[0x0][$off]" "$TMP/sass/hbm3_copy.dis"
done
for off in 0x28 0x208 0x210 0x218 0x220 0x22c 0x230; do
  grep -qF "c[0x0][$off]" "$TMP/sass/bf16_gemm.dis"
done
grep -q 'LDG\.E\.128' "$TMP/sass/hbm3_copy.dis"
grep -q 'STG\.E\.128' "$TMP/sass/hbm3_copy.dis"
grep -q 'HMMA\.16816\.F32\.BF16' "$TMP/sass/bf16_gemm.dis"

echo "[5/5] verify pinned cudapp.lock files untouched"
git -C "$ROOT" diff --exit-code -- \
  seed/ng/cudapp.lock \
  gpu/nvidia/native/nvrm/context.om \
  gpu/nvidia/native/blackwell/launch.om \
  gpu/nvidia/om/encoder/bw_enc_sm121.om

echo "H100_OFFLINE_GATE=PASS units=4 kernels=3 neg_controls=6"
