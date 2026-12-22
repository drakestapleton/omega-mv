#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# gpu/m10/gate.sh: Offline gate for M10 Blackwell Ultra B300 (sm_103) stack and burst packager.
set -eu
ROOT=$(CDPATH= cd -- "$(dirname "$0")/../.." && pwd)
TMP=$(mktemp -d /tmp/m10-gate.XXXXXX)
trap 'rm -rf "$TMP"' EXIT

echo "[1/3] Blackwell bring-up + 47-kernel SM103 infer offline gate"
sh "$ROOT/gpu/nvidia/blackwell/infer/gate.sh"

echo "[2/3] Shell syntax check on gpu/m10 scripts"
sh -n "$ROOT/gpu/m10/pack-m10.sh"
bash -n "$ROOT/gpu/m10/run-m10a.sh"
sh -n "$ROOT/gpu/m10/gate.sh"

echo "[3/3] Verify pack-m10.sh builds clean bundle"
sh "$ROOT/gpu/m10/pack-m10.sh" "$TMP" | grep -F "M10_PACK_B300=PASS"
(cd "$TMP/omega-m10-b300" && sha256sum -c --quiet SHA256SUMS)

echo "M10_OFFLINE_GATE=PASS"
