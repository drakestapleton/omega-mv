#!/bin/bash
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
set -euo pipefail
export LC_ALL=C
here=$(cd "$(dirname "$0")" && pwd)
bin=$(realpath "${1:?paired referee}")
slow=$(realpath "${2:?frozen discovery tools}")
fit=$(realpath "${3:?second fit directory}")
out=$(realpath -m "${4:?new directory}")
omc=$(realpath "${OMC:-$HOME/.local/bin/omc}")
mkdir "$out"
cd "$out"
check() { test "$(sha256sum "$1" | cut -d' ' -f1)" = "$2"; }
check "$omc" 7b9a72400e1e701bb2b5226b144a5683564aa9bf43d580caf181b13bcbe9eae7
check "$bin/fixed.sha256" 53753420364edff37e177392a18c3de5e9a77ae9457a38576d018ba662bc98b8
check "$slow/fixed.sha256" 144e6c47d1688ec152e25f97d480d9d6b3002add53ceea5931b589270bbfd00f
(cd "$bin";sha256sum --quiet -c fixed.sha256)
(cd "$slow";sha256sum --quiet -c fixed.sha256)
(cd "$fit";sha256sum --quiet -c fit.sha256)
cp "$fit/"{m0,c1,m1,m2}.ml .
check m0.ml 873bd6f1bac68bfec393f43d6f478eb0777027a329b7d4126a95c1e2e0c8dfb3
check c1.ml 0217eafc410768af692031bf03faadd76dacf8b581451550b861a71cffaa64b0
check m1.ml 93e8c69b4cbf3180d5b7e19f6ec16c4061afdaf84c1661c1ba07014a10b7cb20
check m2.ml 7b6d3b2856619dd38f8c49c039ab89179c2534a7b03d78c838df00b64873349c
cp "$slow/"{paired.sh,history.sh,invent} .
# Only the source of tasks is extended. Keep the original pairing, solver,
# checker, language, learned policies and admission rule intact.
{ sed '/^fn /,$d' "$bin/world.unit.om"
  sed '1d;/^fn /,$d' "$here/reserve.om"
  sed -n '/^fn /,$p' "$here/reserve.om"
  sed -n '/^fn /,$p' "$bin/world.unit.om" |
    sed -e '/^fn wUnique /a\  if or le start 32 xPrior start goal false\n    ret false\n  end' \
        -e 's/^    if ne argcnt 6$/    if ne argcnt 7/' \
        -e '/^    action = ulong 0$/i\    xInitialize\n    if hIs xAudit\n      xFresh\n      ret 0\n    end'
} >reserve.unit.om
{ sed '/^fn /,$d' "$here/../common.om"
  sed '1d;/^fn /,$d' "$here/expense.om"
  sed -n '/^fn /,$p' "$here/../common.om"
  sed -n '/^fn /,$p' "$here/expense.om"
} >expense.unit.om
for unit in expense reserve; do
  timeout 20 "$omc" <"$unit.unit.om" >"$unit"
  chmod +x "$unit"
  timeout 10 omega-inspector scan "$unit.unit.om" --strict --json >"$unit.scan"
done
cp "$here/"*.sh .
cp "$bin/fixed.sha256" referee.sha256
sha256sum "$here/"*.om "$here/"*.sh >source.sha256
sha256sum *.unit.om *.sh *.ml reserve expense invent referee.sha256 >fixed.sha256
sha256sum -c --quiet fixed.sha256
sha256sum fixed.sha256
