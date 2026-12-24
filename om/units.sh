#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# om/units.sh -- thin compatibility shim over the pure seeded-Omega regenerator (seed/build/units.om).
# Keeps OMC_PIN and NATIVE_PIN at top level for legacy pin-reading scripts (seed/effects/check.sh, om/tls/test/*).
# Regenerates or checks (--check) src/{omega_om_units.c,omega_native.h,omega_api_decl.h,omega_om_units.ident,omega_om_units_fs.c}.
set -eu
OMC_PIN=8f2411772d7bb7a6ccdc7b18dce64f9c65a1cfa8d20a9e6d1f0be2b7ba00ee4c
NATIVE_PIN=9788b27a92c8dd365de7052439653de62f89634189a34cb6b3f582cae65dda83
ROOT=$(CDPATH= cd -- "$(dirname "$0")/.." && pwd)
SB="$ROOT/seed/build"
[ -f "$SB/units.om" ] || SB="$(pwd)/seed/build"
OMC_BOOT="$ROOT/seed/out/omc"
[ -x "$OMC_BOOT" ] || OMC_BOOT="${OMEGA_OMC:-$(pwd)/seed/out/omc}"
[ -x "$OMC_BOOT" ] || { echo "NOT_RUN: set OMEGA_OMC and OMEGA_BRIDGE"; exit 3; }
cd "$ROOT"
mkdir -p build
BIN="$ROOT/build/om-units.$$"
trap 'rm -f "$BIN"' EXIT
cat "$SB/common.om" "$SB/units.om" | "$OMC_BOOT" > "$BIN"
chmod 755 "$BIN"
rc=0
OMEGA_OMC_PIN="$OMC_PIN" OMEGA_NATIVE_PIN="$NATIVE_PIN" OMEGA_UNITS_DEST="${OMEGA_UNITS_DEST:-$ROOT/src}" \
  "$BIN" "$@" || rc=$?
exit "$rc"
