#!/bin/sh
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
# gpu/h2h/gate.sh: Offline gate for Pure-OM-2 vs vLLM & SGLang H2H bundles (AMD + NVIDIA).
set -eu

HERE=$(CDPATH= cd -- "$(dirname "$0")" && pwd)
TMP=$(mktemp -d /tmp/h2h-gate.XXXXXX)
trap 'rm -rf "$TMP"' EXIT

echo "[1/3] Syntax check gpu/h2h/*.sh"
bash -n "$HERE/run-h2h.sh"
sh -n "$HERE/pack-h2h.sh"
sh -n "$HERE/gate.sh"

echo "[2/3] Pack & --dry verify AMD MI325X H2H bundle"
H2H_ALLOW_DIRTY=1 sh "$HERE/pack-h2h.sh" amd "$TMP/amd"
bash "$TMP/amd/omega-h2h-amd/run-h2h.sh" --arch amd --engines both --dry

echo "[3/3] Pack & --dry verify NVIDIA Hopper H2H bundle"
H2H_ALLOW_DIRTY=1 sh "$HERE/pack-h2h.sh" nv "$TMP/nv"
bash "$TMP/nv/omega-h2h-nv/run-h2h.sh" --arch nv --engines both --dry

echo "H2H_OFFLINE_GATE=PASS arches=2"
