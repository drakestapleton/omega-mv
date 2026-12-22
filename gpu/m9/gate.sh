#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# gpu/m9/gate.sh: Offline gate for Milestone 9 (resident serving + B=1..8 + 128K chunked prefill).
set -eu

ROOT=$(CDPATH= cd -- "$(dirname "$0")/../.." && pwd)
INSP="${OMEGA_INSPECTOR:-$HOME/.local/bin/omega-inspector}"
TMP=$(mktemp -d /tmp/m9-gate.XXXXXX)
trap 'rm -rf "$TMP"' EXIT

echo "[1/5] Verify AMD E4 HSACOs (39 kernels including 4 chunk kernels)"
sh "$ROOT/gpu/amd/gfx942/e4/build.sh"

echo "[2/5] Verify Hopper SM90 inference gate (47 kernels including 4 chunk kernels)"
sh "$ROOT/gpu/nvidia/hopper/infer/gate.sh"

echo "[3/5] omega-inspector strict scan on M9 .om units"
for f in \
  "$ROOT/gpu/amd/plan-gen/emit_plan.om" \
  "$ROOT/gpu/amd/kfd/launch-e2/plan.om" \
  "$ROOT/gpu/amd/kfd/launch-e2/main.om" \
  "$ROOT/gpu/amd/serve/omega_serve_amd.om" \
  "$ROOT/gpu/nvidia/hopper/serve/omega_serve_nv.om"; do
  "$INSP" scan --strict "$f"
done

echo "[4/5] Build both M9 cloud bundles (amd & nv)"
M9_ALLOW_DIRTY=1 sh "$ROOT/gpu/m9/pack-m9.sh" amd "$TMP"
M9_ALLOW_DIRTY=1 sh "$ROOT/gpu/m9/pack-m9.sh" nv "$TMP"

echo "[5/5] Run M9 dry-gate + corrupted OMPLAN03 negative control on both bundles"
bash "$TMP/omega-m9-amd/run-m9.sh" --arch amd --dry
bash "$TMP/omega-m9-nv/run-m9.sh" --arch nv --dry

echo "M9_OFFLINE_GATE=PASS arches=2"
