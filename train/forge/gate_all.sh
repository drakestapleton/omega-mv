#!/usr/bin/env sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# train/forge/gate_all.sh: Single-command M1-M6 regression runner for Omega Forge.
# Fails closed if any milestone gate script is missing or returns non-zero.
set -eu

ROOT="$(CDPATH= cd -- "$(dirname -- "$0")/../.." && pwd)"
cd "$ROOT"

PASS_COUNT=0
for m in 1 2 3 4 5 6; do
  GATE="train/forge/gate_m${m}.sh"
  if [ ! -f "$GATE" ]; then
    echo "[gate_all] FAIL: missing $GATE" >&2
    exit 1
  fi
  echo "[gate_all] running $GATE"
  sh "$GATE"
  PASS_COUNT=$((PASS_COUNT + 1))
done

if [ ! -f "train/forge/gate_geom.sh" ]; then
  echo "[gate_all] FAIL: missing train/forge/gate_geom.sh" >&2
  exit 1
fi
echo "[gate_all] running train/forge/gate_geom.sh"
sh train/forge/gate_geom.sh
PASS_COUNT=$((PASS_COUNT + 1))

echo "[gate_all] GATE_ALL PASS milestones=$PASS_COUNT (M1..M6+geom)"
