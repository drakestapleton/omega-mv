#!/bin/bash
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
set -euo pipefail
set -C
export LC_ALL=C
src=$(cd "$(dirname "$0")" && pwd)
bin=$(realpath "${1:?registered referee}")
suite=$(realpath "${2:?comparison tools}")
out=$(realpath -m "${3:?new deploy directory}")
omc=$(realpath "${OMC:-$HOME/.local/bin/omc}")
test "$(sha256sum "$omc" | cut -d' ' -f1)" = 7b9a72400e1e701bb2b5226b144a5683564aa9bf43d580caf181b13bcbe9eae7
(cd "$bin"; sha256sum --quiet -c fixed.sha256)
(cd "$suite"; sha256sum --quiet -c fixed.sha256)
cmp "$bin/fixed.sha256" "$suite/referee.sha256"
mkdir "$out"
cd "$out"
for unit in cohorts invoice; do
  { sed '/^fn /,$d' "$src/../common.om"
    sed '1d;/^fn /,$d' "$src/$unit.om"
    sed -n '/^fn /,$p' "$src/../common.om"
    sed -n '/^fn /,$p' "$src/$unit.om"
  } >"$unit.unit.om"
  timeout 20 "$omc" <"$unit.unit.om" >"$unit"
  chmod +x "$unit"
  timeout 10 omega-inspector scan "$unit.unit.om" --strict --json >"$unit.scan"
done
cp "$suite/"{paired.sh,reserve} "$src/"{serve.sh,PROFILE.md} .
cp "$bin/fixed.sha256" referee.sha256
cp "$suite/fixed.sha256" suite.sha256
sha256sum "$src/"*.om "$src/"*.sh "$src/../common.om" >source.sha256
sha256sum *.unit.om *.sh cohorts invoice reserve PROFILE.md referee.sha256 suite.sha256 >fixed.sha256
sha256sum --quiet -c fixed.sha256
sha256sum fixed.sha256
