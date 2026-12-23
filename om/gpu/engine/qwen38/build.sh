#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
set -eu
ROOT=$(CDPATH= cd -- "$(dirname "$0")/../../../.." && pwd)
OMC="${OMC:-$ROOT/seed/out/omc}"
OUT_DIR="${1:-$ROOT/build/q38}"
mkdir -p "$OUT_DIR"
OMC="$OMC" sh "$ROOT/om/gpu/q38/build.sh" "$OUT_DIR"
