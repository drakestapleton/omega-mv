#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# gpu/nvidia/hopper/moe/gate.sh: Offline build + SASS disassembly + negative-control gate for Hopper SM90 MoE stack.
set -eu
ROOT=$(cd "$(dirname "$0")/../../../.." && pwd)
OMC="$ROOT/seed/out/omc"
INS="$HOME/.local/bin/omega-inspector"
NVDIS="/usr/local/cuda/bin/nvdisasm"
TMP=$(mktemp -d /tmp/hopper-moe-gate.XXXXXX)
trap 'rm -rf "$TMP"' EXIT

echo "=== 1. omega-inspector strict scan ==="
"$INS" scan --strict "$ROOT/gpu/nvidia/hopper/moe/launch_nv_moe.om"
"$INS" scan --strict "$ROOT/gpu/nvidia/hopper/moe/sm90_moe_table.om"

echo "=== 2. Compile x86linux + native launch_nv_moe ==="
cat <<'HDR' > "$TMP/x86.om"
target x86linux
om2
HDR
grep -h -vE '^(target x86linux|om2)$' \
  "$ROOT/gpu/nvidia/hopper/context.om" \
  "$ROOT/gpu/nvidia/hopper/qmd.om" \
  "$ROOT/gpu/nvidia/hopper/moe/sm90_moe_k1.om" \
  "$ROOT/gpu/nvidia/hopper/moe/sm90_moe_k2.om" \
  "$ROOT/gpu/nvidia/hopper/moe/sm90_moe_table.om" \
  "$ROOT/gpu/nvidia/hopper/moe/launch_nv_moe.om" >> "$TMP/x86.om"
"$OMC" < "$TMP/x86.om" > "$TMP/launch_nv_moe.x86"
chmod +x "$TMP/launch_nv_moe.x86"

cat <<'HDR' > "$TMP/nat.om"
om2
HDR
grep -h -vE '^(target x86linux|om2)$' \
  "$ROOT/gpu/nvidia/hopper/context.om" \
  "$ROOT/gpu/nvidia/hopper/qmd.om" \
  "$ROOT/gpu/nvidia/hopper/moe/sm90_moe_k1.om" \
  "$ROOT/gpu/nvidia/hopper/moe/sm90_moe_k2.om" \
  "$ROOT/gpu/nvidia/hopper/moe/sm90_moe_table.om" \
  "$ROOT/gpu/nvidia/hopper/moe/launch_nv_moe.om" >> "$TMP/nat.om"
"$OMC" < "$TMP/nat.om" > "$TMP/launch_nv_moe.nat"
chmod +x "$TMP/launch_nv_moe.nat"

echo "=== 3. Offline --dry and --dump-sass + nvdisasm SM90 ==="
DRY_OUT=$("$TMP/launch_nv_moe.nat" --dry)
echo "$DRY_OUT"
echo "$DRY_OUT" | grep -q "LAUNCH_NV_MOE_DRY=PASS kernels=20 bytes=123520"
mkdir -p "$TMP/sass"
DUMP_OUT=$("$TMP/launch_nv_moe.nat" --dump-sass "$TMP/sass")
echo "$DUMP_OUT"
echo "$DUMP_OUT" | grep -q "LAUNCH_NV_MOE_DUMP_SASS=PASS count=20"
cnt=0
for b in "$TMP/sass"/*.bin; do
  dis=$("$NVDIS" --binary SM90 "$b")
  if echo "$dis" | grep -q "INVALID"; then
    echo "FAIL: INVALID instruction in $b" >&2
    exit 1
  fi
  cnt=$((cnt + 1))
done
test "$cnt" -eq 20

echo "=== 4. Negative controls (corrupted OMPLAN04 -> rc=64) ==="
printf 'BADMAGIC00000000' > "$TMP/bad.plan"
set +e
"$TMP/launch_nv_moe.nat" plan "$TMP/bad.plan" /dev/null >/dev/null 2>&1
rc1=$?
"$TMP/launch_nv_moe.nat" --bogus >/dev/null 2>&1
rc2=$?
set -e
test "$rc1" -eq 64
test "$rc2" -eq 64

echo "HOPPER_MOE_GATE=PASS kernels=20 neg_controls=2"
