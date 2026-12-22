#!/bin/bash
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
set -euo pipefail
export LC_ALL=C
here=$(cd "$(dirname "$0")" && pwd)
base=$(realpath "${1:?registered tools directory}")
out=$(realpath -m "${2:?new tools directory}")
omc=$(realpath "${OMC:-$HOME/.local/bin/omc}")
mkdir "$out"
cd "$out"
check() { test "$(sha256sum "$1" | cut -d' ' -f1)" = "$2"; }
check "$base/fixed.sha256" 53753420364edff37e177392a18c3de5e9a77ae9457a38576d018ba662bc98b8
(cd "$base"; sha256sum -c --quiet fixed.sha256)
check "$omc" 7b9a72400e1e701bb2b5226b144a5683564aa9bf43d580caf181b13bcbe9eae7
check "$here/../common.om" ee9432871fc7a7be232d2304fbc679fa5cba0bd97768a6d76958490f3a785ecf
check "$base/world.unit.om" e8ee446ddf0f0b1b0490ca7c3ce359643d317447100eade338370aa7955936fd
{ sed '/^fn /,$d' "$here/../common.om"
  sed '1d;/^fn /,$d' "$here/invent.om"
  sed -n '/^fn /,$p' "$here/../common.om"
  sed -n '/^fn /,$p' "$here/invent.om"
} >invent.unit.om
# Build a distinct observation source outside the fixed evaluator. Transform
# the sampled symbol before forming y and before duplicate suppression.
{ sed '/^fn /,$d' "$base/world.unit.om"
  sed '1d;/^fn /,$d' "$here/worlds.om"
  sed -n '/^fn /,$p' "$here/worlds.om"
  sed -n '/^fn /,$p' "$base/world.unit.om" |
    sed -e 's/^      if lt and r 7 5$/      if lt and r 7 get wMask 0/' \
        -e '/^      prev = d$/a\      d = get wDigits d' \
        -e 's/^    if ne argcnt 6$/    if ne argcnt 7/' \
        -e '/^    wProduce /i\    wConfigure hArg 6'
} >worlds.unit.om
for u in invent worlds; do
  timeout 15 "$omc" <"$u.unit.om" >"$u"
  chmod +x "$u"
  timeout 10 omega-inspector scan "$u.unit.om" --strict --json >"$u.scan"
done
# Reuse verbatim file-handling functions, training schedule, replay checks,
# proof controls and accounting of the preregistered cycle.
sed -n -e '/^size() /p' -e '/^hash() /p' -e '/^measure() /,/^}$/p' \
  -e '/^manifest() /,/^}$/p' -e '/^raw() /,/^}$/p' \
  -e '/^transmit() /,/^}$/p' -e '/^deliver() /,/^}$/p' \
  -e '/^train_arm() /,/^}$/p' -e '/^evaluate_arm() /,/^}$/p' \
  -e '/^bill() /,/^}$/p' "$base/cycle.sh" >paired.sh
cp "$here/"*.sh .
sha256sum "$here/"*.om "$here/"*.sh "$base/fixed.sha256" >source.sha256
sha256sum *.unit.om *.sh invent worlds >fixed.sha256
sha256sum -c --quiet fixed.sha256
sha256sum fixed.sha256
