#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
set -eu
ROOT=$(cd "$(dirname "$0")/../../.." && pwd)
OMC="${OMC:-$ROOT/seed/out/omc}"
OUT_DIR="${1:-$ROOT/build/omega-engine}"
mkdir -p "$OUT_DIR"

SRC="$ROOT/om/gpu/engine/qwen4_nvrm_unified.om"
OUT="$OUT_DIR/qwen4-35b-nvrm"
TMP="$OUT.tmp"

"$OMC" < "$SRC" > "$TMP"
chmod 755 "$TMP"
mv -f "$TMP" "$OUT"
echo "PASS built qwen4-35b-nvrm -> $OUT"
