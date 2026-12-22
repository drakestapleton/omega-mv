#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# Reproducible double-build of pure-OM-2 DigitalOcean GPU runner (build/omega-do-gpu)
# and test gate binary (build/do-gpu-gate) using pinned seed/out/omc + om/tls/build.sh.
set -eu

HERE=$(CDPATH= cd -- "$(dirname "$0")" && pwd)
ROOT=$(CDPATH= cd -- "$HERE/../.." && pwd)
OMC="$ROOT/seed/out/omc"
OUT="$ROOT/build"

if [ ! -f "$ROOT/seed/out/omc.sha256" ] || [ ! -x "$OMC" ]; then
  echo "ERR: missing pinned seed/out/omc or omc.sha256" >&2
  exit 69
fi

if ! (cd "$ROOT" && sha256sum -c --quiet seed/out/omc.sha256); then
  echo "ERR: seed/out/omc sha256 mismatch" >&2
  exit 69
fi

mkdir -p "$OUT"
SRC="$OUT/omega-do-gpu.combined.om"
BIN1="$OUT/omega-do-gpu"
BIN2="$OUT/omega-do-gpu.rep2"

cat "$ROOT/seed/json/json.om" "$HERE/rates.om" "$HERE/broker.om" "$HERE/budget.om" "$HERE/api.om" "$HERE/runner.om" > "$SRC"
rm -f "$BIN1" "$BIN2"

sh "$ROOT/om/tls/build.sh" "$OMC" "$SRC" "$BIN1"
sh "$ROOT/om/tls/build.sh" "$OMC" "$SRC" "$BIN2"

# Put declarations above functions in the final assembled sources. Keep
# each independent build's input available for source and hazard audits.
for bin in "$BIN1" "$BIN2"; do
  {
    printf 'om2\n'
    grep -E '^(const|text|global) ' "$bin.unit.om"
    grep -vE '^(om2$|(const|text|global) )' "$bin.unit.om"
  } > "$bin.ordered.om"
  mv "$bin.ordered.om" "$bin.unit.om"
  "$OMC" < "$bin.unit.om" > "$bin"
  chmod 755 "$bin"
  sh "$ROOT/om/tls/build.sh" -p "$OMC" "$bin"
done
cmp "$BIN1.unit.om" "$BIN2.unit.om"

H1=$(sha256sum "$BIN1" | awk '{print $1}')
H2=$(sha256sum "$BIN2" | awk '{print $1}')
rm -f "$BIN2" "$SRC" "$SRC.unit.om"

if [ "$H1" != "$H2" ]; then
  echo "ERR: reproducible double-build mismatch ($H1 vs $H2)" >&2
  exit 1
fi

LDD_OUT=$(ldd "$BIN1" 2>&1 || true)
case "$LDD_OUT" in
  *"not a dynamic executable"*) ;;
  *)
    echo "ERR: omega-do-gpu is not a static ELF: $LDD_OUT" >&2
    exit 1
    ;;
esac

if [ -f "$HERE/gate.om" ]; then
  "$OMC" < "$HERE/gate.om" > "$OUT/do-gpu-gate.tmp"
  chmod 755 "$OUT/do-gpu-gate.tmp"
  mv -f "$OUT/do-gpu-gate.tmp" "$OUT/do-gpu-gate"
fi

echo "DO_GPU_BUILD PASS sha256=$H1 static=1"
