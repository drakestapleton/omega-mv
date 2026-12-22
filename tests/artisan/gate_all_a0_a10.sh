#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# Omega Artisan Full A0..A10 End-to-End Master Gate (Pure POSIX sh, zero Python, zero Lean).
# Runs all 11 milestones (13 gates across omega-mv, omega-loom, omega-mind4d, and cortex)
# cleanly in order and reports exact milestone and sub-gate totals.

set -u

MV_ROOT=$(cd "$(dirname "$0")/../.." && pwd)
LOOM_ROOT="${OMEGA_LOOM_ROOT:-$HOME/workspace/omega-loom}"
MIND4D_ROOT="${OMEGA_MIND4D_ROOT:-$HOME/workspace/omega-mind4d}"
CORTEX_ROOT="${OMEGA_CORTEX_ROOT:-$HOME/workspace/cortex}"
LOGDIR=$(mktemp -d /tmp/artisan_master_gate.XXXXXX)
trap 'rm -rf "$LOGDIR"' EXIT

SUB_PASS=0
SUB_FAIL=0
MS_PASS=0
MS_FAIL=0

run_gate() {
  label=$1
  cmd_dir=$2
  script=$3
  log="$LOGDIR/$label.log"
  t0=$(date +%s)
  if (cd "$cmd_dir" && timeout 120s sh "$script") >"$log" 2>&1; then
    t1=$(date +%s)
    SUB_PASS=$((SUB_PASS + 1))
    printf 'PASS %-14s (%ds)\n' "$label" "$((t1 - t0))"
    return 0
  else
    rc=$?
    t1=$(date +%s)
    SUB_FAIL=$((SUB_FAIL + 1))
    printf 'FAIL %-14s rc=%d (%ds)\n' "$label" "$rc" "$((t1 - t0))" >&2
    tail -n 20 "$log" >&2
    return 1
  fi
}

run_ms() {
  ms=$1
  cmd_dir=$2
  script=$3
  if run_gate "$ms" "$cmd_dir" "$script"; then
    MS_PASS=$((MS_PASS + 1))
  else
    MS_FAIL=$((MS_FAIL + 1))
  fi
}

# A0..A8 (9 single-gate milestones)
run_ms "A0" "$MV_ROOT" "$MV_ROOT/tests/artisan/gate_a0.sh"
run_ms "A1" "$MV_ROOT" "$MV_ROOT/tests/artisan/gate_a1.sh"
run_ms "A2" "$MV_ROOT" "$MV_ROOT/tests/artisan/gate_a2.sh"
run_ms "A3" "$LOOM_ROOT" "$LOOM_ROOT/tests/gate_a3.sh"
run_ms "A4" "$LOOM_ROOT" "$LOOM_ROOT/tests/gate_a4.sh"
run_ms "A5" "$LOOM_ROOT" "$LOOM_ROOT/tests/gate_a5.sh"
run_ms "A6" "$MV_ROOT" "$MV_ROOT/tests/artisan/gate_a6.sh"
run_ms "A7" "$MV_ROOT" "$MV_ROOT/tests/artisan/gate_a7.sh"
run_ms "A8" "$MV_ROOT" "$MV_ROOT/tests/artisan/gate_a8.sh"

# A9 (dual-track: symbolic + neural)
a9_ok=1
run_gate "A9-symbolic" "$MV_ROOT" "$MV_ROOT/tests/artisan/gate_a9.sh" || a9_ok=0
run_gate "A9-neural"   "$LOOM_ROOT" "$LOOM_ROOT/tests/gate_a9.sh" || a9_ok=0
if [ "$a9_ok" -eq 1 ]; then
  MS_PASS=$((MS_PASS + 1))
else
  MS_FAIL=$((MS_FAIL + 1))
fi

# A10 (dual-surface: Mind4D + Cortex)
a10_ok=1
run_gate "A10-mind4d" "$MIND4D_ROOT" "$MIND4D_ROOT/tests/gate_a10_mind4d.sh" || a10_ok=0
run_gate "A10-cortex" "$CORTEX_ROOT" "$CORTEX_ROOT/tests/artisan-sync/run.sh" || a10_ok=0
if [ "$a10_ok" -eq 1 ]; then
  MS_PASS=$((MS_PASS + 1))
else
  MS_FAIL=$((MS_FAIL + 1))
fi

printf 'ARTISAN_MASTER_GATE_SUMMARY milestones=%d/11 subgates=%d/13 fail_milestones=%d fail_subgates=%d\n' \
  "$MS_PASS" "$SUB_PASS" "$MS_FAIL" "$SUB_FAIL"

if [ "$MS_FAIL" -ne 0 ] || [ "$SUB_FAIL" -ne 0 ] || [ "$MS_PASS" -ne 11 ] || [ "$SUB_PASS" -ne 13 ]; then
  printf 'ARTISAN_MASTER_GATE_FAIL milestones=%d/11\n' "$MS_PASS" >&2
  exit 1
fi

printf 'ARTISAN_MASTER_GATE_PASS milestones=11/11\n'
