#!/usr/bin/env bash
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# gpu/m10/run-m10a.sh: Burst 10A live Blackwell Ultra B300 (sm_103) bring-up + 47/47 ktest.
set -euo pipefail

HERE=$(CDPATH= cd -- "$(dirname "$0")" && pwd)
OUT="$HERE/results-m10a"
rm -rf "$OUT"
mkdir -p "$OUT"

echo "=== Burst 10A: B300 288GB Spot (sm_103) Zero-CUDA Bring-Up & 47/47 ktest ===" | tee "$OUT/summary.log"
(cd "$HERE" && sha256sum -c --quiet SHA256SUMS)
echo "STAGE_M10A_SHA256SUMS=PASS" | tee -a "$OUT/summary.log"

XID_BEFORE=0
if command -v dmesg >/dev/null 2>&1; then
  dmesg 2>/dev/null > "$OUT/dmesg-before.txt" || true
  XID_BEFORE=$(grep -c 'NVRM: Xid' "$OUT/dmesg-before.txt" || true)
fi

{
  echo "utc=$(date -u +%Y-%m-%dT%H:%M:%SZ)"
  echo "uname=$(uname -a)"
  nvidia-smi -q -d MEMORY,TEMPERATURE,POWER,CLOCK 2>/dev/null | head -n 70 || true
  nvidia-smi --query-gpu=name,pci.device_id,pci.sub_device_id,driver_version,memory.total,compute_cap --format=csv 2>/dev/null || true
  cat /proc/driver/nvidia/version 2>/dev/null || true
  for b in b300-bringup-x86 launch-b300-x86 omega-serve-nv emit-plan-x86; do
    echo "ldd $b: $(ldd "$HERE/bin/$b" 2>&1 || true)"
  done
} > "$OUT/env.txt" 2>&1

echo "--- [1/2] b300-bringup-x86 --live ---" | tee -a "$OUT/summary.log"
set +e
env -i "$HERE/bin/b300-bringup-x86" --live > "$OUT/bringup.stdout" 2> "$OUT/bringup.stderr"
brc=$?
set -e
cat "$OUT/bringup.stdout" | tee -a "$OUT/summary.log"
echo "BRINGUP_RC=$brc" | tee -a "$OUT/summary.log"

krc=99
if [ "$brc" -eq 0 ]; then
  echo "--- [2/2] launch-b300-x86 --kernel-test (47 kernels + KTEST_BW) ---" | tee -a "$OUT/summary.log"
  set +e
  env -i "$HERE/bin/launch-b300-x86" --kernel-test > "$OUT/ktest.stdout" 2> "$OUT/ktest.stderr"
  krc=$?
  set -e
  cat "$OUT/ktest.stdout" | tee -a "$OUT/summary.log"
  echo "KTEST_RC=$krc" | tee -a "$OUT/summary.log"
fi

XID_AFTER=$XID_BEFORE
if command -v dmesg >/dev/null 2>&1; then
  dmesg 2>/dev/null > "$OUT/dmesg-after.txt" || true
  XID_AFTER=$(grep -c 'NVRM: Xid' "$OUT/dmesg-after.txt" || true)
fi
XID_DELTA=$((XID_AFTER - XID_BEFORE))
echo "XID_BEFORE=$XID_BEFORE XID_AFTER=$XID_AFTER XID_DELTA=$XID_DELTA" | tee -a "$OUT/summary.log"

if [ "$brc" -eq 0 ] && [ "$krc" -eq 0 ] && [ "$XID_DELTA" -eq 0 ]; then
  echo "BURST_10A_SUMMARY=PASS" | tee -a "$OUT/summary.log"
  exit 0
fi
echo "BURST_10A_SUMMARY=FAIL brc=$brc krc=$krc xid_delta=$XID_DELTA" | tee -a "$OUT/summary.log"
exit 1
