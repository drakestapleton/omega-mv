#!/bin/bash
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# gpu/nvidia/hopper/session-h/run-session-h.sh: Live DO H100 Session H runner (or --dry under qemu-x86_64).
set -euo pipefail

HERE=$(CDPATH= cd -- "$(dirname "$0")" && pwd)
BIN="$HERE/bin/h100-bringup-x86"
OUT="$HERE/results-h"
mkdir -p "$OUT"

if [ "${1:-}" = "--dry" ]; then
  qemu-x86_64 "$BIN" --dry | tee "$OUT/dry.stdout"
  grep -F "H100_DRY_GATE=PASS" "$OUT/dry.stdout"
  echo "SESSION_H_DRY_GATE=PASS"
  exit 0
fi

SUMMARY="$OUT/summary.log"
: > "$SUMMARY"

{
  echo "=== uname ==="
  uname -a
  echo "=== lscpu ==="
  lscpu | grep -E 'Model name|Architecture|CPU\(s\)|Thread|Core|Socket' || true
  echo "=== nvidia-driver ==="
  cat /proc/driver/nvidia/version 2>/dev/null || true
  echo "=== lspci ==="
  lspci -nn | grep -i nvidia || true
  echo "=== nvidia-smi ==="
  nvidia-smi -q -d MEMORY,CLOCK,PCI,COMPUTE 2>/dev/null | head -n 90 || nvidia-smi || true
  echo "=== static-elf-check ==="
  file "$BIN" || true
  readelf -d "$BIN" 2>&1 || true
  echo "=== dev-nvidia ==="
  ls -la /dev/nvidia* || true
} > "$OUT/machine-facts.txt"

dmesg 2>/dev/null > "$OUT/dmesg-before.txt" || true
xid_before=$(grep -ci 'Xid' "$OUT/dmesg-before.txt" || true)

rc=0
"$BIN" --live "$@" > "$OUT/h100-bringup.stdout" 2> "$OUT/h100-bringup.stderr" || rc=$?

dmesg 2>/dev/null > "$OUT/dmesg-after.txt" || true
xid_after=$(grep -ci 'Xid' "$OUT/dmesg-after.txt" || true)
xid_delta=$((xid_after - xid_before))

{
  cat "$OUT/h100-bringup.stdout"
  echo "XID_BEFORE=$xid_before XID_AFTER=$xid_after XID_DELTA=$xid_delta"
  echo "BRINGUP_RC=$rc"
} | tee -a "$SUMMARY"

(cd "$OUT" && find . -maxdepth 1 -type f ! -name SHA256SUMS | sed 's|^\./||' | sort | xargs sha256sum > SHA256SUMS)
tar -czf /tmp/omega-results.tar.gz -C "$HERE" results-h

exit "$rc"
