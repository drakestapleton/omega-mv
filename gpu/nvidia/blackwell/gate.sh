#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# gpu/nvidia/blackwell/gate.sh: Offline gate for Pure-OM-2 NVIDIA Blackwell Ultra B300 (sm_103) Zero-CUDA bring-up.
set -eu
ROOT=$(CDPATH= cd -- "$(dirname "$0")/../../.." && pwd)
OMC="${OMC:-$ROOT/seed/out/omc}"
INSP="${OMEGA_INSPECTOR:-$HOME/.local/bin/omega-inspector}"
NVDISASM="${NVDISASM:-/usr/local/cuda/bin/nvdisasm}"
TMP=$(mktemp -d /tmp/b300-gate.XXXXXX)
trap 'rm -rf "$TMP"' EXIT

echo "[1/5] omega-inspector strict scan (4 .om units)"
for f in context.om qmd.om sm103_enc.om b300_bringup.om; do
  "$INSP" scan --strict "$ROOT/gpu/nvidia/blackwell/$f"
done

echo "[2/5] build static x86-64 ELF b300-bringup-x86 (zero libcuda.so)"
{
  printf 'target x86linux\nom2\n'
  cat "$ROOT/gpu/nvidia/blackwell/context.om" \
      "$ROOT/gpu/nvidia/blackwell/qmd.om" \
      "$ROOT/gpu/nvidia/blackwell/sm103_enc.om" \
      "$ROOT/gpu/nvidia/blackwell/b300_bringup.om"
} > "$TMP/b300_bringup_all.om"
"$OMC" < "$TMP/b300_bringup_all.om" > "$TMP/b300-bringup-x86"
chmod 755 "$TMP/b300-bringup-x86"

file "$TMP/b300-bringup-x86"
if readelf -d "$TMP/b300-bringup-x86" 2>/dev/null | grep -q 'NEEDED'; then
  echo "FAIL: binary has dynamic NEEDED entries" >&2
  exit 1
fi

echo "[3/5] qemu-x86_64 --dry gate (QMDV05_00 validation + nonexistent /dev/nvidia unwind + SASS lens)"
qemu-x86_64 "$TMP/b300-bringup-x86" --dry | grep -F "B300_DRY_GATE=PASS"

echo "[4/5] nvdisasm --binary SM103 verification of all 3 emitted kernels"
mkdir -p "$TMP/sass"
qemu-x86_64 "$TMP/b300-bringup-x86" --dump-sass "$TMP/sass" | grep -F "B300_DUMP_SASS=PASS"
for k in vecadd hbm3_copy bf16_gemm; do
  "$NVDISASM" --binary SM103 "$TMP/sass/$k.sass" > "$TMP/sass/$k.dis"
  if grep -qE 'INVALID|\?' "$TMP/sass/$k.dis"; then
    echo "FAIL: invalid opcode in $k.sass" >&2
    exit 1
  fi
  grep -q 'EXIT' "$TMP/sass/$k.dis"
  grep -qF 'c[0x0][0x380]' "$TMP/sass/$k.dis"
done
grep -q 'LDG\.E\.128' "$TMP/sass/hbm3_copy.dis"
grep -q 'STG\.E\.128' "$TMP/sass/hbm3_copy.dis"
grep -q 'HMMA\.16816\.F32\.BF16' "$TMP/sass/bf16_gemm.dis"

echo "[5/5] verify pinned cudapp.lock and Hopper files untouched"
git -C "$ROOT" diff --exit-code -- \
  seed/ng/cudapp.lock \
  gpu/nvidia/hopper \
  gpu/nvidia/native/nvrm/context.om \
  gpu/nvidia/native/blackwell/launch.om

echo "B300_OFFLINE_GATE=PASS units=4 kernels=3 neg_controls=6"
