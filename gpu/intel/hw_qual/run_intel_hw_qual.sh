#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# gpu/intel/hw_qual/run_intel_hw_qual.sh: Thin POSIX launcher for pure-OM-2 Intel Hardware Qualification Package.
set -eu

PKG_DIR=$(CDPATH= cd -- "$(dirname "$0")" && pwd)
ROOT=$(CDPATH= cd -- "$PKG_DIR/../../.." && pwd)
BUILD_DIR="${BUILD_DIR:-$ROOT/build/intel_hw_qual}"
BIN="$BUILD_DIR/qual_runner"

UNAME_S=$(uname -s)
UNAME_M=$(uname -m)

if [ "$UNAME_S" = "Darwin" ]; then
    OMC="${OMC:-$HOME/.local/bin/omc}"
    WANT_SHA="31e72871859828e19493d7395b9c70ff52e6f318bf1a8739863536d1897e2a72"
    PLAT_SRC="$PKG_DIR/qual_macos.om"
else
    OMC="${OMC:-$ROOT/seed/out/omc}"
    WANT_SHA=$(awk '{print $1; exit}' "$ROOT/seed/out/omc.sha256")
    PLAT_SRC="$PKG_DIR/qual_linux.om"
fi

if [ ! -x "$OMC" ]; then
    echo "INTEL_HW_QUAL NOT_RUN: omc missing at $OMC" >&2
    exit 73
fi

if command -v sha256sum >/dev/null 2>&1; then
    GOT_SHA=$(sha256sum "$OMC" | awk '{print $1}')
else
    GOT_SHA=$(shasum -a 256 "$OMC" | awk '{print $1}')
fi

if [ "$GOT_SHA" != "$WANT_SHA" ]; then
    echo "INTEL_HW_QUAL REFUSED: omc sha256 $GOT_SHA != $WANT_SHA" >&2
    exit 61
fi

mkdir -p "$BUILD_DIR"

REBUILD=0
if [ ! -x "$BIN" ]; then
    REBUILD=1
else
    for src in "$ROOT/gpu/tile/sha256_dyn.om" \
               "$ROOT/gpu/tsnc/tsnc_codec.om" \
               "$ROOT/gpu/tsnc/tsnc_bc1.om" \
               "$ROOT/gpu/tsnc/tsnc_mlp.om" \
               "$PKG_DIR/qual_core.om" \
               "$PLAT_SRC" \
               "$PKG_DIR/qual_runner.om"; do
        if [ "$src" -nt "$BIN" ]; then
            REBUILD=1
        fi
    done
fi

if [ "$REBUILD" -eq 1 ]; then
    {
        if [ "$UNAME_S" = "Darwin" ]; then
            printf 'target a64macos\nom2\n'
        elif [ "$UNAME_M" = "x86_64" ]; then
            printf 'target x86linux\nom2\n'
        else
            cat "$ROOT/si/directives/om2.om"
        fi
        cat "$ROOT/gpu/tile/sha256_dyn.om" \
            "$ROOT/gpu/tsnc/tsnc_codec.om" \
            "$ROOT/gpu/tsnc/tsnc_bc1.om" \
            "$ROOT/gpu/tsnc/tsnc_mlp.om" \
            "$PKG_DIR/qual_core.om" \
            "$PLAT_SRC" \
            "$PKG_DIR/qual_runner.om"
    } | "$OMC" > "$BIN.tmp" 2> "$BUILD_DIR/omc.err" || {
        cat "$BUILD_DIR/omc.err" >&2
        rm -f "$BIN.tmp"
        exit 1
    }
    chmod +x "$BIN.tmp"
    mv -f "$BIN.tmp" "$BIN"
    if [ "$UNAME_S" = "Darwin" ] && command -v codesign >/dev/null 2>&1; then
        codesign -s - -f "$BIN" >/dev/null 2>&1 || true
    fi
fi

cd "$ROOT"
if [ "$#" -eq 0 ]; then
    exec "$BIN" --dry-run
else
    exec "$BIN" "$@"
fi
