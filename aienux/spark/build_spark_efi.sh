#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# aienux/spark/build_spark_efi.sh -- thin compatibility shim over pure seeded-Omega seed/build/sparkefi.om.
# Standalone Pure Omega on the bare-metal SPARK.EFI delivery path (word-boundary namespacing + PE32+ verification
# all execute inside pure seeded Omega).
set -eu
ROOT=$(CDPATH= cd -- "$(dirname "$0")/../.." && pwd)
OMC="${OMC:-$ROOT/seed/out/omc}"
[ -x "$OMC" ] || { echo "FAIL: omc compiler not executable at $OMC (set OMC=/path/to/omc)" >&2; exit 1; }
cd "$ROOT"
mkdir -p build
BIN="$ROOT/build/om-sparkefi.$$"
trap 'rm -f "$BIN"' EXIT
cat seed/build/common.om seed/build/sparkefi.om | "$OMC" > "$BIN"
chmod 755 "$BIN"
rc=0
OMC="$OMC" "$BIN" "$@" || rc=$?
exit "$rc"
