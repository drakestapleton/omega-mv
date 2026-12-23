#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# gpu/h2h/gate.sh: Offline gate for Pure-OM-2 vs vLLM & SGLang H2H bundles (AMD + NVIDIA).
set -eu

HERE=$(CDPATH= cd -- "$(dirname "$0")" && pwd)
TMP=$(mktemp -d /tmp/h2h-gate.XXXXXX)
trap 'rm -rf "$TMP"' EXIT

echo "[1/4] Syntax check gpu/h2h/*.sh"
bash -n "$HERE/run-h2h.sh"
sh -n "$HERE/pack-h2h.sh"
sh -n "$HERE/gate.sh"
bash -n "$HERE/tests/test_bench_sse.sh"

echo "[2/4] Offline bench_sse & sse_validate regression suite"
bash "$HERE/tests/test_bench_sse.sh"

echo "[3/4] Pack & --dry verify AMD MI325X H2H bundle"
H2H_ALLOW_DIRTY=1 sh "$HERE/pack-h2h.sh" amd "$TMP/amd"
bash "$TMP/amd/omega-h2h-amd/run-h2h.sh" --arch amd --engines both --dry

echo "[4/4] Pack & --dry verify NVIDIA Hopper H2H bundle"
H2H_ALLOW_DIRTY=1 sh "$HERE/pack-h2h.sh" nv "$TMP/nv"
bash "$TMP/nv/omega-h2h-nv/run-h2h.sh" --arch nv --engines both --dry

echo "H2H_OFFLINE_GATE=PASS arches=2"
