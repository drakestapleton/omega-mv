#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# tests/om3/gate_all_m0_m9.sh -- Master Regression Gate for Omega Four-Generation Program (M0..M9)
set -eu

REPO_ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
cd "$REPO_ROOT"

GATES="
tests/om3/gate_m0.sh
tests/om3/gate_m1.sh
tests/om3/gate_m2.sh
tests/om3/gate_m3.sh
tests/om3/gate_m4.sh
tests/om4/gate_m5.sh
tests/om4/gate_m6.sh
tests/om4/gate_m7.sh
tests/om3/gate_m8.sh
tests/om4/gate_m9.sh
"

PASSED=0
TOTAL=10

for g in $GATES; do
  echo "============================================================"
  echo "MASTER GATE [$((PASSED + 1))/$TOTAL]: $g"
  echo "============================================================"
  if [ ! -f "$g" ]; then
    echo "FAIL: missing gate script $g" >&2
    exit 1
  fi
  timeout --kill-after=10s 120s sh "$g"
  PASSED=$((PASSED + 1))
done

echo "============================================================"
echo "OM3_OM4_MASTER_GATE_PASS milestones=$PASSED/$TOTAL"
echo "============================================================"
