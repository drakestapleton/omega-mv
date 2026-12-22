#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# gpu/nvidia/blackwell/infer/gate.sh: Offline gate for Pure-OM-2 NVIDIA Blackwell Ultra B300 (sm_103) Qwen3.8-27B-FP8 inference & serve.
set -eu
ROOT=$(CDPATH= cd -- "$(dirname "$0")/../../../.." && pwd)
OMC="${OMC:-$ROOT/seed/out/omc}"
INSP="${OMEGA_INSPECTOR:-$HOME/.local/bin/omega-inspector}"
NVDISASM="${NVDISASM:-/usr/local/cuda/bin/nvdisasm}"
TMP=$(mktemp -d /tmp/b300-infer-gate.XXXXXX)
trap 'rm -rf "$TMP"' EXIT

echo "[1/6] Verify gpu/nvidia/blackwell/gate.sh passes"
sh "$ROOT/gpu/nvidia/blackwell/gate.sh"

echo "[2/6] omega-inspector strict scan (all Blackwell infer & serve .om units)"
for f in \
  "$ROOT/gpu/nvidia/blackwell/context.om" \
  "$ROOT/gpu/nvidia/blackwell/qmd.om" \
  "$ROOT/gpu/nvidia/blackwell/infer/sm103_q38_k1.om" \
  "$ROOT/gpu/nvidia/blackwell/infer/sm103_q38_k2.om" \
  "$ROOT/gpu/nvidia/blackwell/infer/sm103_q38_k3.om" \
  "$ROOT/gpu/nvidia/blackwell/infer/sm103_q38_v2_k1.om" \
  "$ROOT/gpu/nvidia/blackwell/infer/sm103_q38_v2_k2.om" \
  "$ROOT/gpu/nvidia/blackwell/infer/sm103_q38_v2_k3.om" \
  "$ROOT/gpu/nvidia/blackwell/infer/sm103_q38_v2_k4.om" \
  "$ROOT/gpu/nvidia/blackwell/infer/sm103_q38_v3_chunk.om" \
  "$ROOT/gpu/nvidia/blackwell/infer/sm103_q38_table.om" \
  "$ROOT/gpu/nvidia/blackwell/infer/launch_b300.om" \
  "$ROOT/gpu/nvidia/hopper/serve/omega_serve_nv.om"; do
  "$INSP" scan --strict "$f"
done

echo "[3/6] Build static x86-64 ELFs (launch-b300-x86, omega-serve-nv, emit-plan-x86)"
{
  printf 'target x86linux\nom2\n'
  grep -h -vE '^(target x86linux|om2)$' \
    "$ROOT/gpu/nvidia/blackwell/context.om" \
    "$ROOT/gpu/nvidia/blackwell/qmd.om" \
    "$ROOT/gpu/nvidia/blackwell/infer/sm103_q38_k1.om" \
    "$ROOT/gpu/nvidia/blackwell/infer/sm103_q38_k2.om" \
    "$ROOT/gpu/nvidia/blackwell/infer/sm103_q38_k3.om" \
    "$ROOT/gpu/nvidia/blackwell/infer/sm103_q38_v2_k1.om" \
    "$ROOT/gpu/nvidia/blackwell/infer/sm103_q38_v2_k2.om" \
    "$ROOT/gpu/nvidia/blackwell/infer/sm103_q38_v2_k3.om" \
    "$ROOT/gpu/nvidia/blackwell/infer/sm103_q38_v2_k4.om" \
    "$ROOT/gpu/nvidia/blackwell/infer/sm103_q38_v3_chunk.om" \
    "$ROOT/gpu/nvidia/blackwell/infer/sm103_q38_table.om" \
    "$ROOT/gpu/nvidia/blackwell/infer/launch_b300.om"
} | "$OMC" > "$TMP/launch-b300-x86"
chmod 755 "$TMP/launch-b300-x86"

{
  printf 'target x86linux\nom2\n'
  grep -h -vE '^(target x86linux|om2)$' "$ROOT/gpu/nvidia/hopper/serve/omega_serve_nv.om"
} | "$OMC" > "$TMP/omega-serve-nv"
chmod 755 "$TMP/omega-serve-nv"

{
  printf 'target x86linux\n'
  cat "$ROOT/gpu/amd/plan-gen/emit_plan.om"
} | "$OMC" > "$TMP/emit-plan-x86"
chmod 755 "$TMP/emit-plan-x86"

for bin in launch-b300-x86 omega-serve-nv emit-plan-x86; do
  file "$TMP/$bin"
  if readelf -d "$TMP/$bin" 2>/dev/null | grep -q 'NEEDED'; then
    echo "FAIL: $bin has dynamic NEEDED entries" >&2
    exit 1
  fi
done

echo "[4/6] qemu-x86_64 --dry, corrupted-plan rc=64, and serve --dry-http-test"
qemu-x86_64 "$TMP/launch-b300-x86" --dry | grep -F "LAUNCH_B300_DRY=PASS kernels=47 bytes=265600"
printf 'BAD_PLAN_HDR' > "$TMP/bad.plan"
printf 'DUMMY' > "$TMP/dummy.shard"
set +e
qemu-x86_64 "$TMP/launch-b300-x86" plan "$TMP/bad.plan" "$TMP/dummy.shard"
brc=$?
set -e
test "$brc" -eq 64
dd if=/dev/zero of="$TMP/bad96.plan" bs=128 count=1 status=none
set +e
qemu-x86_64 "$TMP/launch-b300-x86" plan "$TMP/bad96.plan" "$TMP/dummy.shard"
zrc=$?
set -e
test "$zrc" -eq 64
qemu-x86_64 "$TMP/omega-serve-nv" --dry-http-test | grep -q "OMEGA_SERVE_NV_DRY_TEST PASS"

echo "[5/6] nvdisasm --binary SM103 check across all 47 dumped kernels"
mkdir -p "$TMP/sass"
qemu-x86_64 "$TMP/launch-b300-x86" --dump-sass "$TMP/sass" | grep -F "LAUNCH_B300_DUMP_SASS=PASS count=47"
cnt=0
for b in "$TMP/sass/"*.bin; do
  inv=$("$NVDISASM" --binary SM103 "$b" | grep -c "INVALID" || true)
  if [ "$inv" -ne 0 ]; then
    echo "FAIL: INVALID SM103 opcode in $b" >&2
    exit 1
  fi
  cnt=$((cnt + 1))
done
test "$cnt" -eq 47

echo "[6/6] Verify pinned cudapp.lock files untouched"
(cd "$ROOT" && git diff --exit-code seed/ng/cudapp.lock >/dev/null)
echo "BLACKWELL_INFER_GATE=PASS units=13 kernels=47 neg_controls=2"
