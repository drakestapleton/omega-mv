#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# Unified Evidentia OMEV02 + Rumble OMRB01 gate built with omega-mv/seed/out/omc.
set -eu
DIR=$(CDPATH= cd -- "$(dirname "$0")" && pwd)
ROOT=$(CDPATH= cd -- "$DIR/../.." && pwd)
OMC="${OMC:-$ROOT/seed/out/omc}"
[ -x "$OMC" ] || OMC="$HOME/omega-mv/seed/out/omc"
[ -x "$OMC" ] || OMC="$HOME/.local/bin/omc"

cd "$DIR"
trap 'rm -rf "$DIR/build"' EXIT
make OMC="$OMC" native check-native rumble check-rumble
./build/evidentia_kernel_v2 --selftest
ok=0; tot=0
for sl in data/omev02_fixtures/id_prop.omev2 data/pilots/*.omev2 data/yang/*.omev2; do
  [ -f "$sl" ] || continue
  tot=$((tot + 1))
  ./build/evidentia_kernel_v2 --verify-v2 "$sl" >/dev/null
  ok=$((ok + 1))
done
echo "EVIDENTIA_UNIFIED_GATE_PASS omev02_replay=${ok}/${tot} rumble=PASS"
